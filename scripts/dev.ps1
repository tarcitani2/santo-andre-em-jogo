# Single entry point for people and agents: .\dev.cmd <command>
param(
    [Parameter(Position = 0)][string]$Command = 'help',
    [Parameter(Position = 1, ValueFromRemainingArguments)][string[]]$Rest = @()
)
. (Join-Path $PSScriptRoot 'lib\common.ps1')
Initialize-ToolEnvironment

$commands = [ordered]@{
    'setup'      = 'prepara Rust, Godot e NSIS em .tools (-SkipDistribution baixa so o essencial)'
    'doctor'     = 'mostra o que esta instalado e o que falta'
    'build'      = 'compila servidor e extensao (debug) e copia para client\bin'
    'client'     = 'abre o jogo'
    'editor'     = 'abre o editor Godot'
    'server'     = 'inicia um servidor avulso (aceita --port, --bind...)'
    'multi'      = 'abre varios clientes para teste manual (padrao 2)'
    'test'       = 'testes Rust: unidade, regras, sala, sockets e processo'
    'lint'       = 'formatacao, Clippy, GDScript e arquitetura'
    'docs'       = 'valida memoria e links (-Update refaz a tabela do indice)'
    'e2e'        = 'partida real com processos separados (-Clients 2|3, -Windowed)'
    'check'      = 'lint + docs + test + e2e: rode antes de concluir uma tarefa'
    'simulate'   = 'partidas sem interface: [partidas] [jogadores] [turnos]'
    'dist'       = 'exporta o jogo otimizado para dist\ e gera o instalador'
    'clean'      = 'remove artefatos de compilacao'
}

function Copy-Binaries {
    param([string]$Profile)
    New-Item -ItemType Directory -Force $ClientBin | Out-Null
    foreach ($name in $BridgeDllName, $ServerExeName) {
        $source = Join-Path $RepoRoot "target\$Profile\$name"
        try { Copy-Item $source $ClientBin -Force }
        catch { throw "Nao foi possivel atualizar client\bin\$name. Feche o jogo e o editor e tente de novo." }
    }
}

function Invoke-Build {
    Write-Step 'Compilando servidor e extensao'
    Invoke-Checked 'cargo' @('build', '--locked', '-p', 'sa-server', '-p', 'sa-godot-bridge')
    Copy-Binaries 'debug'
}

# The import step also registers global classes, so it must run before the first launch.
function Invoke-Import {
    Register-GodotExtension
    $log = Join-Path $RepoRoot 'target\godot-import.log'
    $errors = Join-Path $RepoRoot 'target\godot-import.err'
    $godot = Start-Process (Get-GodotExe) @('--headless', '--path', "`"$ClientDir`"", '--import') -Wait -PassThru `
        -NoNewWindow -RedirectStandardOutput $log -RedirectStandardError $errors
    $problems = @(Get-Content $log, $errors -Encoding UTF8 | Where-Object { $_ -match 'SCRIPT ERROR|^ERROR|Parse Error|Failed to load' })
    if ($problems) { $problems | ForEach-Object { Write-Host $_ }; throw 'O projeto Godot tem erros. Veja target\godot-import.err' }
    if ($godot.ExitCode -ne 0) { throw "Godot terminou com codigo $($godot.ExitCode)" }
}

function Invoke-Lint {
    Write-Step 'Formatacao e Clippy'
    Invoke-Checked 'cargo' @('fmt', '--all', '--check')
    Invoke-Checked 'cargo' @('clippy', '--locked', '--workspace', '--all-targets', '--', '-D', 'warnings')
    Write-Step 'Dependencias entre crates'
    & (Join-Path $PSScriptRoot 'check-architecture.ps1')
}

function Invoke-Test {
    Write-Step 'Testes Rust'
    Invoke-Checked 'cargo' (@('test', '--locked', '--workspace', '--quiet') + $Rest)
}

function Invoke-E2e {
    param([string[]]$Options = @())
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'e2e.ps1') @Options
    if ($LASTEXITCODE -ne 0) { throw 'A partida ponta a ponta falhou' }
}

function Show-Doctor {
    $ok = $true
    $checks = [ordered]@{
        'Rust'                = { (& cargo --version) }
        'Clippy'              = { (& cargo clippy --version) }
        'Godot'               = { (& (Get-GodotExe) --version) }
        'Extensao compilada'  = { (Get-Item (Join-Path $ClientBin $BridgeDllName)).LastWriteTime }
        'Servidor compilado'  = { (Get-Item (Join-Path $ClientBin $ServerExeName)).LastWriteTime }
        'Modelos de exportar' = { (Get-Item (Join-Path $ToolsDir "godot\editor_data\export_templates\$((Get-Toolchain).godot.templates_dir)\windows_release_x86_64.exe")).Name }
        'NSIS'                = { (Get-Item (Join-Path $ToolsDir "nsis-$((Get-Toolchain).nsis.version)\makensis.exe")).Name }
    }
    foreach ($name in $checks.Keys) {
        try { Write-Host ("[ok]    {0,-20} {1}" -f $name, (& $checks[$name])) }
        catch { $ok = $false; Write-Host ("[falta] {0,-20} {1}" -f $name, $_.Exception.Message) -ForegroundColor Yellow }
    }
    if (-not $ok) { Write-Host 'Falta de ferramenta: .\dev.cmd setup | Falta de binario: .\dev.cmd build' }
}

Push-Location $RepoRoot
try {
    switch ($Command) {
        'setup' { & (Join-Path $PSScriptRoot 'setup.ps1') -SkipDistribution:($Rest -contains '-SkipDistribution') }
        'doctor' { Show-Doctor }
        'build' { Invoke-Build; Invoke-Import }
        'client' { Invoke-Build; Invoke-Import; Invoke-Checked (Get-GodotExe) @('--path', $ClientDir) }
        'editor' { Invoke-Build; Register-GodotExtension; Invoke-Checked (Get-GodotExe) @('--path', $ClientDir, '--editor') }
        'server' { Invoke-Checked 'cargo' (@('run', '--locked', '-p', 'sa-server', '--') + $Rest) }
        'multi' {
            Invoke-Build; Invoke-Import
            $count = if ($Rest) { [int]$Rest[0] } else { 2 }
            foreach ($index in 0..($count - 1)) {
                Start-Process (Get-GodotExe) @('--path', "`"$ClientDir`"", '--position', "$(40 + 80 * $index),$(40 + 50 * $index)")
            }
        }
        'test' { Invoke-Test }
        'lint' { Invoke-Lint; Invoke-Build; Invoke-Import }
        'docs' { & (Join-Path $PSScriptRoot 'check-docs.ps1') -Update:($Rest -contains '-Update') }
        'e2e' { Invoke-Build; Invoke-Import; Invoke-E2e $Rest }
        'check' {
            $Rest = @()
            & (Join-Path $PSScriptRoot 'check-docs.ps1')
            Invoke-Lint; Invoke-Test; Invoke-Build; Invoke-Import; Invoke-E2e
            Write-Host 'Tudo certo.' -ForegroundColor Green
        }
        'simulate' { Invoke-Checked 'cargo' (@('run', '--locked', '--release', '--quiet', '-p', 'sa-gameplay', '--example', 'simulate', '--') + $Rest) }
        'dist' { & (Join-Path $PSScriptRoot 'dist.ps1') }
        'clean' { Invoke-Checked 'cargo' @('clean') }
        default {
            Write-Host "Uso: .\dev.cmd <comando>`n"
            foreach ($name in $commands.Keys) { Write-Host ('  {0,-10} {1}' -f $name, $commands[$name]) }
            if ($Command -ne 'help') { throw "Comando desconhecido: $Command" }
        }
    }
}
catch { Write-Host "ERRO: $($_.Exception.Message)" -ForegroundColor Red; exit 1 }
finally { Pop-Location }
