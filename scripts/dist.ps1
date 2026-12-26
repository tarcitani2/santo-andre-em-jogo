# Builds the optimized game, its license notices and the Windows installer in dist\.
. (Join-Path $PSScriptRoot 'lib\common.ps1')
Initialize-ToolEnvironment

$pins = Get-Toolchain
$version = [regex]::Match((Get-Content (Join-Path $RepoRoot 'Cargo.toml') -Raw), '(?m)^version = "([^"]+)"').Groups[1].Value
$dist = Join-Path $RepoRoot 'dist'
$game = Join-Path $dist 'game'
$makensis = Join-Path $ToolsDir "nsis-$($pins.nsis.version)\makensis.exe"
$godot = Get-GodotExe
if (-not (Test-Path $makensis)) { throw 'NSIS ausente. Rode: .\dev.cmd setup' }

function Invoke-Godot {
    param([string[]]$Arguments, [string]$Log)
    $process = Start-Process $godot $Arguments -Wait -PassThru -NoNewWindow `
        -RedirectStandardOutput "$dist\$Log.log" -RedirectStandardError "$dist\$Log.err"
    $errors = @(Get-Content "$dist\$Log.err" -Encoding UTF8 | Where-Object { $_ -match '^ERROR|SCRIPT ERROR' })
    if ($process.ExitCode -ne 0 -or $errors) { throw "Godot falhou. Veja dist\$Log.err. $($errors -join ' ')" }
}

function Write-Notices {
    param([string]$Path)
    $metadata = & cargo metadata --locked --format-version 1 --filter-platform x86_64-pc-windows-msvc | ConvertFrom-Json
    if ($LASTEXITCODE -ne 0) { throw 'cargo metadata falhou' }
    $text = New-Object System.Text.StringBuilder
    foreach ($package in $metadata.packages | Where-Object { $_.source } | Sort-Object name, version) {
        [void]$text.AppendLine("==== $($package.name) $($package.version) | $($package.license) | $($package.repository)")
        $folder = Split-Path $package.manifest_path
        foreach ($file in Get-ChildItem $folder -File | Where-Object { $_.Name -match '^(LICEN[SC]E|COPYING|NOTICE)' }) {
            [void]$text.AppendLine([IO.File]::ReadAllText($file.FullName))
        }
    }
    Invoke-Godot @('--headless', '--script', "`"$RepoRoot\tools\engine_licenses.gd`"") 'licenses'
    [void]$text.AppendLine([IO.File]::ReadAllText("$dist\licenses.log"))
    [IO.File]::WriteAllText($Path, $text.ToString())
}

# Other files, such as packs of art, may live in dist\ too: only what this script makes is removed.
foreach ($old in 'game', '*-instalador.exe', 'export.*', 'licenses.*', 'update.*', '*.pedacos', 'atualizacao.json') { Remove-Item (Join-Path $dist $old) -Recurse -Force -ErrorAction SilentlyContinue }
New-Item -ItemType Directory -Force $game, $ClientBin | Out-Null

Write-Step 'Compilando em modo release'
Invoke-Checked 'cargo' @('build', '--locked', '--release', '-p', 'sa-server', '-p', 'sa-godot-bridge', '-p', 'sa-updater')
Copy-Item (Join-Path $RepoRoot "target\release\$BridgeDllName"), (Join-Path $RepoRoot "target\release\$ServerExeName") $ClientBin -Force

Write-Step 'Exportando o jogo'
Import-GodotProject
Invoke-Godot @('--headless', '--path', "`"$ClientDir`"", '--export-release', 'Windows', "`"$game\SantoAndreEmJogo.exe`"") 'export'
Copy-Item (Join-Path $ClientBin $ServerExeName) $game
Copy-Item (Join-Path $RepoRoot 'target\release\santo-andre-atualizador.exe') $game
Copy-Item (Join-Path $RepoRoot 'LICENSE') (Join-Path $game 'LICENSE.txt')
Copy-Item (Join-Path $RepoRoot 'docs\networking\guia-do-anfitriao.md') (Join-Path $game 'GUIA-DE-REDE.txt')
Write-Notices (Join-Path $game 'LICENCAS-DE-TERCEIROS.txt')
foreach ($name in 'SantoAndreEmJogo.exe', 'SantoAndreEmJogo.pck', $BridgeDllName, $ServerExeName, 'santo-andre-atualizador.exe') {
    if (-not (Test-Path (Join-Path $game $name))) { throw "Faltou $name na exportacao" }
}

Write-Step 'Cortando os pedacos da atualizacao'
Invoke-Godot @('--headless', '--path', "`"$ClientDir`"", '--script', "`"$RepoRoot\tools\build_update.gd`"", '--', "`"$game`"", $version, "`"$dist`"") 'update'

Write-Step 'Gerando o instalador'
Invoke-Checked $makensis @('/V2', '/INPUTCHARSET', 'UTF8', "/DVERSION=$version", "/DSOURCE=$game", "/DOUTPUT=$dist\SantoAndreEmJogo-$version-instalador.exe", (Join-Path $RepoRoot 'installer\installer.nsi'))
Get-ChildItem $dist -File -Filter '*.exe' | ForEach-Object {
    Write-Host ("{0}  {1:N1} MB  SHA-256 {2}" -f $_.Name, ($_.Length / 1MB), (Get-FileHash $_.FullName).Hash)
}
Write-Host 'client\bin agora tem binarios release. Rode .\dev.cmd build para voltar ao debug.'
