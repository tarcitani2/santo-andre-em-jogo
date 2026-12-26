# Lets the developer mode walk alone through every situation, animation, dialog and screen.
# Fails on any script error or refused step.
param(
    # Opens a real window and saves one picture of each stop to target\tour.
    [switch]$Windowed,
    [string]$Size = '1280x720',
    [ValidateSet('', 'situacoes', 'animacoes', 'rixas', 'janelas', 'telas', 'elenco', 'segredo', 'trem', 'tarifa', 'epocas', 'inicio', 'uso', 'painel')][string]$Part = '',
    # Only the stops whose name has one of these, separated by commas.
    [string]$Only = ''
)
. (Join-Path $PSScriptRoot 'lib\common.ps1')

$TimeoutSeconds = 240
$folder = Join-Path $RepoRoot ("target\tour\{0}-{1}" -f (Get-Date -Format 'HHmmss'), $PID)
New-Item -ItemType Directory -Force $folder | Out-Null

$arguments = @('--path', "`"$ClientDir`"")
if ($Windowed) { $arguments += @('--disable-vsync', '--resolution', $Size) } else { $arguments += '--headless' }
$arguments += @('--', "`"--dev-tour=$folder`"", "--dev-tour-part=$Part")
if ($Only) { $arguments += "`"--dev-tour-only=$Only`"" }
$process = Start-Process (Get-GodotExe) $arguments -PassThru -NoNewWindow `
    -RedirectStandardOutput "$folder\tour.log" -RedirectStandardError "$folder\tour.err"
$null = $process.Handle  # Keeps the exit code available after the process ends.
$deadline = (Get-Date).AddSeconds($TimeoutSeconds)
# A game that does not even compile never gets to the end by itself.
while (-not ($ended = $process.WaitForExit(1000)) -and (Get-Date) -lt $deadline) {
    if (Select-String -Path "$folder\tour.err" -Pattern 'Parse Error' -Quiet) { break }
}
if (-not $ended) { $process.Kill(); $process.WaitForExit() }

$text = @(Get-Content "$folder\tour.log", "$folder\tour.err" -Encoding UTF8)
# See K18: only in the stand-in that draws when there is no screen.
$text = @((($text -join "`n") -replace 'ERROR: Parameter "t" is null\.\s+at: texture_2d_initialize \(\./servers/rendering/dummy/[^\n]*', '') -split "`n")
$failures = @($text | Where-Object { $_ -match 'SCRIPT ERROR|^ERROR|panicked|TOUR FAIL' } | Select-Object -First 5)
$done = $text | Where-Object { $_ -like 'TOUR OK*' }
if (-not $ended) { $failures += 'nao chegou ao fim' }
elseif ($process.ExitCode -ne 0 -or -not $done) { $failures += "terminou com codigo $($process.ExitCode)" }

Write-Host "Registros: $folder"
if ($failures) { $failures | ForEach-Object { Write-Host "FALHA: $_" -ForegroundColor Red }; exit 1 }
Write-Host "Passeio OK: $(($done -split ' ')[2]) paradas do modo desenvolvedor sem erro." -ForegroundColor Green
