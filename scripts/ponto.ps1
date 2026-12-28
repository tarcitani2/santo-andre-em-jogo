# Meeting point of the phones (ponto/). Without options it publishes the one of the project, in the
# Cloudflare account of whoever runs it. Needs Node. See docs/networking/ponto-de-encontro.md
param(
    # Only checks its rules, with everything on this computer.
    [switch]$Prova
)
. (Join-Path $PSScriptRoot 'lib\common.ps1')

$Wrangler = 'wrangler@4.177.0'
$page = Join-Path $RepoRoot 'target\ponto\pagina'
if (-not (Get-Command npx -ErrorAction SilentlyContinue)) { throw 'Falta o Node, em https://nodejs.org' }

# The page goes slimmer, exactly as in the package of the game.
Remove-Item $page -Recurse -Force -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Force $page | Out-Null
Invoke-Checked 'python' @((Join-Path $RepoRoot 'tools\pack_web.py'), (Join-Path $RepoRoot 'web'), $page, '--folder')
Copy-Item (Join-Path $RepoRoot 'ponto\_headers') $page

$env:WRANGLER_SEND_METRICS = 'false'
Push-Location (Join-Path $RepoRoot 'ponto')
try {
    if (-not $Prova) {
        Invoke-Checked 'npx' @('--yes', $Wrangler, 'deploy')
        return
    }
    $port = 48787
    $log = Join-Path $RepoRoot 'target\ponto\prova.log'
    $server = Start-Process 'cmd' @('/c', "npx --yes $Wrangler dev --ip 127.0.0.1 --port $port > `"$log`" 2>&1") -PassThru -NoNewWindow
    try {
        $deadline = (Get-Date).AddSeconds(60)
        do {
            Start-Sleep -Milliseconds 500
            $ready = Test-NetConnection 127.0.0.1 -Port $port -InformationLevel Quiet -WarningAction SilentlyContinue
        } while (-not $ready -and (Get-Date) -lt $deadline)
        if (-not $ready) { throw "O ponto nao abriu. Veja $log" }
        Invoke-Checked 'node' @('prova.mjs', "ws://127.0.0.1:$port")
    }
    finally { & taskkill /PID $server.Id /T /F | Out-Null }
}
finally { Pop-Location }
