# No version goes out without its entry in client\scripts\text\changelog.gd: what changed and a note of who
# makes the game. `check` asks for the entry of the version in Cargo.toml; `dist`, with -Release, also asks
# for it to be the newest one, complete and with a note.
param([switch]$Release)
. (Join-Path $PSScriptRoot 'lib\common.ps1')

$path = Join-Path $ClientDir 'scripts\text\changelog.gd'
$version = [regex]::Match((Get-Content (Join-Path $RepoRoot 'Cargo.toml') -Raw), '(?m)^version = "([^"]+)"').Groups[1].Value
$text = [IO.File]::ReadAllText($path)
$starts = [regex]::Matches($text, '"version": "([^"]+)"')
$problems = @()
$seen = @()
for ($index = 0; $index -lt $starts.Count; $index++) {
    $name = $starts[$index].Groups[1].Value
    $end = $(if ($index + 1 -lt $starts.Count) { $starts[$index + 1].Index } else { $text.IndexOf('static func') })
    $entry = $text.Substring($starts[$index].Index, $end - $starts[$index].Index)
    if ($name -in $seen) { $problems += "a versao $name aparece duas vezes" }
    if ($seen.Count -and [version]$name -ge [version]$seen[-1]) { $problems += "a versao $name esta fora de ordem: a mais nova vem primeiro" }
    $seen += $name
    if ($entry -notmatch '"date": "\d{2}/\d{2}/\d{4}"') { $problems += "a versao $name nao tem data (dd/mm/aaaa)" }
    if ($entry -notmatch '"title": "[^"]{3,}"') { $problems += "a versao $name nao tem titulo" }
    if ($entry -notmatch '\[&"(new|rule|better|fixed)", "[^"]+", "[^"]+"\]') { $problems += "a versao $name nao diz o que mudou" }
    # The habit of the note starts with this version.
    if ([version]$name -ge [version]'0.6.0' -and $entry -notmatch '"note": "[^"]{20,}"') { $problems += "a versao $name nao tem o recado dos desenvolvedores" }
}
if ($version -notin $seen) { $problems += "falta a entrada da versao $version, que esta em Cargo.toml" }
if ($Release -and $seen.Count -and $seen[0] -ne $version) { $problems += "a primeira entrada e da versao $($seen[0]), mas a versao montada e a $version" }
if ($problems) { throw ("Changelog incompleto em client\scripts\text\changelog.gd:`n" + ($problems -join "`n")) }
Write-Host "Changelog ok: $($seen.Count) versoes, a mais nova e a $($seen[0])."
