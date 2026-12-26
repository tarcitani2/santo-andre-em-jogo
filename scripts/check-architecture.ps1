# Fails when a crate depends on something its layer must not know. See docs/architecture/overview.md.
. (Join-Path $PSScriptRoot 'lib\common.ps1')

# Everything not listed is forbidden. New dependencies are a decision, not an accident.
$allowed = @{
    'domain'       = @('serde')
    'economy'      = @('sa-domain')
    'contracts'    = @('sa-domain', 'serde')
    'gameplay'     = @('sa-contracts', 'sa-domain', 'sa-economy', 'serde', 'serde_json')
    'protocol'     = @('sa-contracts', 'sa-domain', 'sa-gameplay', 'serde', 'serde_json')
    'net-client'   = @('sa-protocol', 'serde_json')
    'updater'      = @()
    'server'       = @('getrandom', 'sa-domain', 'sa-gameplay', 'sa-protocol', 'serde', 'serde_json', 'tokio', 'tracing', 'tracing-subscriber')
    'godot-bridge' = @('getrandom', 'godot', 'sa-net-client', 'sa-protocol', 'serde', 'serde_json')
}

$problems = @()
foreach ($folder in Get-ChildItem (Join-Path $RepoRoot 'crates') -Directory) {
    if (-not $allowed.ContainsKey($folder.Name)) { $problems += "crates/$($folder.Name) nao tem regra em check-architecture.ps1"; continue }
    $section = ''
    foreach ($line in Get-Content (Join-Path $folder.FullName 'Cargo.toml')) {
        if ($line -match '^\[(.+)\]') { $section = $Matches[1]; continue }
        if ($section -match '(^|\.)dependencies$' -and $line -match '^([\w-]+)') {
            if ($allowed[$folder.Name] -notcontains $Matches[1]) { $problems += "crates/$($folder.Name) nao pode depender de $($Matches[1])" }
        }
    }
}
if ($problems) { throw ($problems -join "`n") }
Write-Host "Arquitetura ok: $($allowed.Count) crates."
