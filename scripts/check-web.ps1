# Validates that web/data/*.json matches Godot sources and web/art + web/icons are complete.
. (Join-Path $PSScriptRoot 'lib\common.ps1')

$syncScript = Join-Path $RepoRoot 'tools\sync_web_catalog.py'
& python $syncScript --check
if ($LASTEXITCODE -ne 0) { throw 'Catalogo web desatualizado ou incompleto.' }

$castPath = Join-Path $RepoRoot 'web\data\cast.json'
$cast = Get-Content $castPath -Raw -Encoding UTF8 | ConvertFrom-Json
if ($cast.people.Count -ne 22) {
    throw "web/data/cast.json deveria ter 22 personagens, encontrou $($cast.people.Count)."
}

$missing = @()
$portraitCount = 0
foreach ($person in $cast.people) {
    foreach ($reaction in $cast.reactions) {
        $file = Join-Path $RepoRoot "web\art\cast\$($person.slug)\$reaction.webp"
        if (-not (Test-Path $file) -or (Get-Item $file).Length -eq 0) {
            $missing += "web/art/cast/$($person.slug)/$reaction.webp"
        } else {
            $portraitCount++
        }
    }
}

$requiredIcons = @('apple-touch-icon.png', 'icon-192.png', 'icon-512.png')
foreach ($icon in $requiredIcons) {
    $file = Join-Path $RepoRoot "web\icons\$icon"
    if (-not (Test-Path $file) -or (Get-Item $file).Length -eq 0) {
        $missing += "web/icons/$icon"
    }
}

if ($missing) {
    throw ("Arquivos web ausentes (rode .\dev.cmd web-sync):`n" + ($missing -join "`n"))
}

$artDir = Join-Path $RepoRoot 'web\art'
$artBytes = (Get-ChildItem $artDir -Recurse -File | Measure-Object Length -Sum).Sum
$maxBytes = 3 * 1024 * 1024
$artMb = [Math]::Round($artBytes / 1MB, 2)
if ($artBytes -gt $maxBytes) {
    throw "web/art/ ultrapassou 3 MB: $artMb MB"
}

$contractScript = Join-Path $RepoRoot 'tools\check_web_contract.py'
& python $contractScript
if ($LASTEXITCODE -ne 0) { throw 'Contrato da PWA web invalido.' }

Write-Host "Web ok: $($cast.people.Count) personagens, $portraitCount retratos ($artMb MB), $($requiredIcons.Count) icones e 4 catalogos."
