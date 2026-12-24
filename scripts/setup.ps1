# Prepares everything inside .tools/. Does not touch PATH, the registry or existing installs.
param([switch]$SkipDistribution)
. (Join-Path $PSScriptRoot 'lib\common.ps1')

$pins = Get-Toolchain
$downloads = Join-Path $ToolsDir 'downloads'
$godotDir = Join-Path $ToolsDir 'godot'
$templatesDir = Join-Path $godotDir "editor_data\export_templates\$($pins.godot.templates_dir)"
$nsisDir = Join-Path $ToolsDir "nsis-$($pins.nsis.version)"
New-Item -ItemType Directory -Force $downloads, $godotDir | Out-Null

function Test-Sha256 {
    param([string]$Path, [string]$Expected)
    $actual = (Get-FileHash $Path -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($actual -ne $Expected.ToLowerInvariant()) {
        Remove-Item $Path -Force
        throw "SHA-256 diferente do esperado em $Path. Obtido $actual"
    }
}

function Get-VcTools {
    $vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
    if (-not (Test-Path $vswhere)) { return $null }
    foreach ($root in @(& $vswhere -all -products '*' -property installationPath)) {
        $link = Get-ChildItem (Join-Path $root 'VC\Tools\MSVC\*\bin\Hostx64\x64\link.exe') -ErrorAction SilentlyContinue
        if ($link) { return $link[-1].FullName }
    }
    return $null
}

# 1. Find what is missing and download it in parallel.
$jobs = @()
$cargoExe = Join-Path $ToolsDir 'cargo\bin\cargo.exe'
$needRust = -not (Test-Path $cargoExe) -and -not (Get-Command rustup -ErrorAction SilentlyContinue)
$rustupInit = Join-Path $downloads 'rustup-init.exe'
if ($needRust) {
    $jobs += @{ Url = $pins.rustup.url; File = $rustupInit; Sha = $null }
    $jobs += @{ Url = "$($pins.rustup.url).sha256"; File = "$rustupInit.sha256"; Sha = $null }
}
$editorZip = Join-Path $downloads 'godot-editor.zip'
$godotExe = Join-Path $godotDir "Godot_v$($pins.godot.version)_win64_console.exe"
if (-not (Test-Path $godotExe)) { $jobs += @{ Url = $pins.godot.editor_url; File = $editorZip; Sha = $pins.godot.editor_sha256 } }
$templatesZip = Join-Path $downloads 'godot-templates.zip'
$nsisZip = Join-Path $downloads 'nsis.zip'
$needTemplates = -not $SkipDistribution -and -not (Test-Path (Join-Path $templatesDir 'windows_release_x86_64.exe'))
$needNsis = -not $SkipDistribution -and -not (Test-Path (Join-Path $nsisDir 'makensis.exe'))
if ($needTemplates) { $jobs += @{ Url = $pins.godot.templates_url; File = $templatesZip; Sha = $pins.godot.templates_sha256 } }
if ($needNsis) { $jobs += @{ Url = $pins.nsis.url; File = $nsisZip; Sha = $pins.nsis.sha256 } }

if ($jobs.Count -gt 0) {
    Write-Step "Baixando $($jobs.Count) arquivo(s) de fontes oficiais"
    $curlArgs = @('-Z', '-fL', '--retry', '3', '--no-progress-meter')
    foreach ($job in $jobs) { $curlArgs += @('-o', $job.File, $job.Url) }
    Invoke-Checked "$env:SystemRoot\System32\curl.exe" $curlArgs
    foreach ($job in $jobs) { if ($job.Sha) { Test-Sha256 $job.File $job.Sha } }
}

# 2. Local Rust, at the version pinned in rust-toolchain.toml.
if ($needRust) {
    Write-Step 'Instalando Rust em .tools'
    Test-Sha256 $rustupInit ((Get-Content "$rustupInit.sha256" -Raw).Trim() -split '\s+')[0]
    $env:CARGO_HOME = Join-Path $ToolsDir 'cargo'
    $env:RUSTUP_HOME = Join-Path $ToolsDir 'rustup'
    Invoke-Checked $rustupInit @('-y', '--no-modify-path', '--profile', 'minimal', '--default-toolchain', 'none')
    Invoke-Checked (Join-Path $env:CARGO_HOME 'bin\rustup.exe') @('set', 'auto-self-update', 'disable')
}
Initialize-ToolEnvironment
Push-Location $RepoRoot
try { Invoke-Checked 'rustup' @('toolchain', 'install') } finally { Pop-Location }

# 3. Godot in self-contained mode: the ._sc_ file keeps editor data inside .tools.
Add-Type -AssemblyName System.IO.Compression.FileSystem
if (Test-Path $editorZip) {
    Write-Step 'Extraindo Godot'
    Expand-Archive $editorZip $godotDir -Force
    New-Item -ItemType File -Force (Join-Path $godotDir '._sc_') | Out-Null
}
if ($needTemplates) {
    Write-Step 'Extraindo apenas os modelos de exportacao Windows x64'
    New-Item -ItemType Directory -Force $templatesDir | Out-Null
    $zip = [IO.Compression.ZipFile]::OpenRead($templatesZip)
    try {
        foreach ($entry in $zip.Entries) {
            if ($entry.Name -like 'windows_*_x86_64*' -or $entry.Name -eq 'version.txt') {
                [IO.Compression.ZipFileExtensions]::ExtractToFile($entry, (Join-Path $templatesDir $entry.Name), $true)
            }
        }
    } finally { $zip.Dispose() }
}
if ($needNsis) {
    Write-Step 'Extraindo NSIS'
    Expand-Archive $nsisZip $ToolsDir -Force
}

# 4. Things this script cannot fix by itself.
if (-not (Get-VcTools)) {
    Write-Warning 'Linker MSVC ausente. Instale "Desenvolvimento para desktop com C++" no Visual Studio Build Tools.'
}
Remove-Item $downloads -Recurse -Force
Write-Step 'Ambiente pronto. Rode: .\dev.cmd doctor'
