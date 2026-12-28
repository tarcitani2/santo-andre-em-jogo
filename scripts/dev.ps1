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
    'dev'        = 'abre o jogo no modo desenvolvedor, com uma mesa pronta e o painel (F1)'
    'editor'     = 'abre o editor Godot'
    'server'     = 'inicia um servidor avulso (aceita --port, --bind...)'
    'multi'      = 'abre varios clientes para teste manual (padrao 2)'
    'test'       = 'testes Rust: unidade, regras, sala, sockets e processo'
    'lint'       = 'formatacao, Clippy, GDScript e arquitetura'
    'docs'       = 'valida memoria e links (-Update refaz a tabela do indice)'
    'e2e'        = 'partida real com processos separados (-Clients 2|3, -Windowed)'
    'tour'       = 'passeia sozinho por tudo do modo desenvolvedor (-Windowed salva fotos, -Part janelas)'
    'check'      = 'lint + docs + test + e2e + tour: rode antes de concluir uma tarefa'
    'simulate'   = 'partidas sem interface: [partidas] [jogadores] [turnos]'
    'art'        = 'redesenha letra, icone e sons a partir de tools\'
    'web-sync'   = 'sincroniza catalogos (JSON) e arte leve da interface web'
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

function Invoke-Tour {
    param([string[]]$Options = @())
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'tour.ps1') @Options
    if ($LASTEXITCODE -ne 0) { throw 'O passeio pelo modo desenvolvedor falhou' }
}

function Invoke-WebSync {
    Write-Step 'Sincronizando catalogos e arte web'
    Invoke-Checked 'python' @((Join-Path $RepoRoot 'tools\sync_web_catalog.py'))
    $godot = Get-GodotExe
    $artScript = Join-Path $RepoRoot 'tools\sync_web_art.gd'
    $target = Join-Path $RepoRoot 'target'
    New-Item -ItemType Directory -Force $target | Out-Null
    $process = Start-Process $godot @('--headless', '--path', "`"$ClientDir`"", '--script', "`"$artScript`"") -Wait -PassThru `
        -NoNewWindow -RedirectStandardOutput "$target\web-art.log" -RedirectStandardError "$target\web-art.err"
    Get-Content "$target\web-art.log" -Encoding UTF8 | ForEach-Object { Write-Host $_ }
    $errors = @(Get-Content "$target\web-art.err" -Encoding UTF8 | Where-Object { $_ -match '^ERROR|SCRIPT ERROR|Parse Error' })
    if ($process.ExitCode -ne 0 -or $errors) {
        $errors | ForEach-Object { Write-Host $_ -ForegroundColor Red }
        throw "Falha ao gerar arte web (codigo $($process.ExitCode)). Veja target\web-art.err"
    }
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
        'build' { Invoke-Build; Import-GodotProject }
        'client' { Invoke-Build; Import-GodotProject; Invoke-Checked (Get-GodotExe) @('--path', $ClientDir) }
        'dev' { Invoke-Build; Import-GodotProject; Invoke-Checked (Get-GodotExe) @('--path', $ClientDir, '--', '--dev') }
        'editor' { Invoke-Build; Register-GodotExtension; Invoke-Checked (Get-GodotExe) @('--path', $ClientDir, '--editor') }
        'server' { Invoke-Checked 'cargo' (@('run', '--locked', '-p', 'sa-server', '--') + $Rest) }
        'multi' {
            Invoke-Build; Import-GodotProject
            $count = if ($Rest) { [int]$Rest[0] } else { 2 }
            foreach ($index in 0..($count - 1)) {
                Start-Process (Get-GodotExe) @('--path', "`"$ClientDir`"", '--position', "$(40 + 80 * $index),$(40 + 50 * $index)")
            }
        }
        'test' { Invoke-Test }
        'lint' { Invoke-Lint; Invoke-Build; Import-GodotProject }
        'docs' { & (Join-Path $PSScriptRoot 'check-docs.ps1') -Update:($Rest -contains '-Update') }
        'e2e' { Invoke-Build; Import-GodotProject; Invoke-E2e $Rest }
        'tour' { Invoke-Build; Import-GodotProject; Invoke-Tour $Rest }
        'check' {
            $Rest = @()
            & (Join-Path $PSScriptRoot 'check-docs.ps1')
            & (Join-Path $PSScriptRoot 'check-changelog.ps1')
            & (Join-Path $PSScriptRoot 'check-web.ps1')
            Invoke-Lint; Invoke-Test; Invoke-Build; Import-GodotProject; Invoke-E2e; Invoke-Tour
            Write-Host 'Tudo certo.' -ForegroundColor Green
        }
        'simulate' { Invoke-Checked 'cargo' (@('run', '--locked', '--release', '--quiet', '-p', 'sa-gameplay', '--example', 'simulate', '--') + $Rest) }
        'art' {
            foreach ($tool in 'build_font', 'build_icon', 'build_sounds') {
                Invoke-Checked (Get-GodotExe) @('--headless', '--path', $ClientDir, '--script', (Join-Path $RepoRoot "tools\$tool.gd"))
            }
        }
        'web-sync' { Invoke-WebSync }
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
