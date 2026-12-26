# Runs one match with independent game processes on this machine and compares what they saw.
# This does NOT replace the test on two computers and two networks.
param(
    [ValidateSet(2, 3)][int]$Clients = 3,
    # Opens real windows and saves screenshots to target\e2e.
    [switch]$Windowed,
    # Goes on until the Christmas train comes. Only in its season.
    [switch]$Train,
    # Tests an exported game instead of the project.
    [string]$GameExe = ''
)
. (Join-Path $PSScriptRoot 'lib\common.ps1')

$TimeoutSeconds = if ($Train) { 300 } else { 110 }
$folder = Join-Path $RepoRoot ("target\e2e\{0}clients-{1}-{2}" -f $Clients, (Get-Date -Format 'HHmmss'), $PID)
New-Item -ItemType Directory -Force $folder | Out-Null

# One more arrives when the match is already going on.
$roles = @(@('host', 'buyer', 'rival')[0..($Clients - 1)]) + 'late'
$engineArgs = @()
if ($GameExe) { $exe = (Resolve-Path $GameExe).Path } else { $exe = Get-GodotExe; $engineArgs += @('--path', "`"$ClientDir`"") }
if (-not $Windowed) { $engineArgs += '--headless' }

$players = @()
$column = 0
foreach ($role in $roles) {
    $arguments = $engineArgs
    if ($Windowed) { $arguments += @('--disable-vsync', '--resolution', '1280x720', '--position', "$(40 + 60 * $column),$(40 + 40 * $column)") }
    $arguments += @('--', "--e2e=$role", "`"--e2e-dir=$folder`"", "--e2e-clients=$Clients")
    if ($Train) { $arguments += '--e2e-train' }
    $process = Start-Process $exe $arguments -PassThru `
        -RedirectStandardOutput "$folder\$role.log" -RedirectStandardError "$folder\$role.err"
    $null = $process.Handle  # Keeps the exit code available after the process ends.
    $players += [pscustomobject]@{ Role = $role; Process = $process }
    $column++
}

$deadline = (Get-Date).AddSeconds($TimeoutSeconds)
foreach ($player in $players) {
    $left = [Math]::Max(1, [int]($deadline - (Get-Date)).TotalMilliseconds)
    if (-not $player.Process.WaitForExit($left)) { $player.Process.Kill(); Write-Host "$($player.Role): tempo esgotado" }
}

$failures = @()
$public = @()
$cash = @()
foreach ($player in $players) {
    $lines = @(Get-Content "$folder\$($player.Role).log" -Encoding UTF8 | Where-Object { $_ -like 'E2E *' })
    $lines | Where-Object { $_ -notlike '* PUBLIC *' } | ForEach-Object { Write-Host "  $_" }
    if ($player.Process.ExitCode -ne 0 -or -not ($lines -match ' OK$')) { $failures += "$($player.Role) terminou com codigo $($player.Process.ExitCode)" }
    $public += @($lines | Where-Object { $_ -like '* PUBLIC *' } | ForEach-Object { ($_ -split ' PUBLIC ', 2)[1] })
    # Real windows started together race for Godot's shared shader cache. The engine just recompiles.
    $text = (Get-Content "$folder\$($player.Role).err", "$folder\$($player.Role).log" -Encoding UTF8) -join "`n"
    $text = $text -replace 'ERROR: [^\n]*\n\s+at: [^\n]*shader_gles3\.cpp[^\n]*', ''
    # Without a screen the engine draws with a stand-in, which now and then loses a picture that another
    # thread is loading (K18). The real game never runs that code.
    $text = $text -replace 'ERROR: Parameter "t" is null\.\s+at: texture_2d_initialize \(\./servers/rendering/dummy/[^\n]*', ''
    $errors = @($text -split "`n" | Where-Object { $_ -match 'SCRIPT ERROR|^ERROR|panicked' })
    if ($errors) { $failures += "$($player.Role) registrou erros: $($errors[0])" }
}
if ($public.Count -ne $roles.Count -or @($public | Sort-Object -Unique).Count -ne 1) { $failures += 'os clientes terminaram com estados publicos diferentes' }

$hostId = ($players | Where-Object { $_.Role -eq 'host' }).Process.Id
$orphans = @(Get-CimInstance Win32_Process -Filter "Name='$ServerExeName'" | Where-Object { $_.ParentProcessId -eq $hostId })
if ($orphans) { $failures += 'o servidor continuou aberto depois do anfitriao' }

Write-Host "Registros: $folder"
if ($failures) { $failures | ForEach-Object { Write-Host "FALHA: $_" -ForegroundColor Red }; exit 1 }
Write-Host "E2E OK: $($roles.Count) processos do jogo + 1 servidor, na mesma maquina." -ForegroundColor Green
