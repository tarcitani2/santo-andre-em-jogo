# Shared helpers. Keep scripts in ASCII: PowerShell 5.1 reads files without BOM as ANSI.
Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = New-Object System.Text.UTF8Encoding $false

$script:RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$script:ToolsDir = Join-Path $RepoRoot '.tools'
$script:ClientDir = Join-Path $RepoRoot 'client'
$script:ClientBin = Join-Path $ClientDir 'bin'
$script:ServerExeName = 'santo-andre-server.exe'
$script:BridgeDllName = 'santo_andre_bridge.dll'

function Get-Toolchain {
    Get-Content (Join-Path $RepoRoot 'scripts\toolchain.json') -Raw | ConvertFrom-Json
}

# Prefers the Rust in .tools. Falls back to a global rustup.
function Initialize-ToolEnvironment {
    $localCargo = Join-Path $ToolsDir 'cargo'
    if (Test-Path (Join-Path $localCargo 'bin\cargo.exe')) {
        $env:CARGO_HOME = $localCargo
        $env:RUSTUP_HOME = Join-Path $ToolsDir 'rustup'
        $env:PATH = (Join-Path $localCargo 'bin') + ';' + $env:PATH
    }
}

function Get-GodotExe {
    if ($env:GODOT_EXE -and (Test-Path $env:GODOT_EXE)) { return $env:GODOT_EXE }
    $version = (Get-Toolchain).godot.version
    $exe = Join-Path $ToolsDir "godot\Godot_v${version}_win64_console.exe"
    if (-not (Test-Path $exe)) { throw "Godot $version nao encontrado. Rode: .\dev.cmd setup" }
    return $exe
}

# Godot 4.7.2 often crashes on exit when its very first scan is what discovers the extension
# (measured: 8 of 24 clean imports, against 0 of 44 with this file). See K06 in KNOWN_ISSUES.
function Register-GodotExtension {
    $list = Join-Path $ClientDir '.godot\extension_list.cfg'
    if (Test-Path $list) { return }
    New-Item -ItemType Directory -Force (Split-Path $list) | Out-Null
    [IO.File]::WriteAllText($list, "res://santo_andre.gdextension`n")
}

# The import step also registers global classes, so it must run before the first launch.
# New images and fonts only exist after one pass, and the theme needs them: the last pass counts.
function Import-GodotProject {
    Register-GodotExtension
    $target = Join-Path $RepoRoot 'target'
    New-Item -ItemType Directory -Force $target | Out-Null
    foreach ($pass in 1..2) {
        $godot = Start-Process (Get-GodotExe) @('--headless', '--path', "`"$ClientDir`"", '--import') -Wait -PassThru `
            -NoNewWindow -RedirectStandardOutput "$target\godot-import.log" -RedirectStandardError "$target\godot-import.err"
        $problems = @(Get-Content "$target\godot-import.log", "$target\godot-import.err" -Encoding UTF8 |
            Where-Object { $_ -match 'SCRIPT ERROR|^ERROR|Parse Error|Failed to load' })
        if (-not $problems -and $godot.ExitCode -eq 0) { return }
    }
    $problems | ForEach-Object { Write-Host $_ }
    throw "O projeto Godot tem erros (codigo $($godot.ExitCode)). Veja target\godot-import.err"
}

# Runs a program and stops if it fails. Never redirect stderr here: PS 5.1 turns it into errors.
function Invoke-Checked {
    param([Parameter(Mandatory)][string]$File, [string[]]$Arguments = @())
    & $File @Arguments
    if ($LASTEXITCODE -ne 0) { throw "Falhou (codigo $LASTEXITCODE): $File $($Arguments -join ' ')" }
}

function Write-Step { param([string]$Text) Write-Host "==> $Text" -ForegroundColor Cyan }
