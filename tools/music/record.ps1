# Composes the songs and the voice of the menus and puts them in client\sounds.
# Needs Python with numpy. With names, only those songs: record.ps1 menu match
param([Parameter(ValueFromRemainingArguments = $true)][string[]]$Songs)
. (Join-Path $PSScriptRoot '..\..\scripts\lib\common.ps1')

# Same start in every file: half a second before the point where a song goes round. The player
# comes back to it, see LOOP_FROM in client\scripts\audio\music.gd.
$LeadSamples = 24000
# These are not a circle. The first one already has the beginning of the round written again, with two seconds
# to spare, and the ones of the train play only once.
$OwnLead = @{ sz = -96000; trem = 0; trem_volta = 0 }
$Rate = 48000
if (-not $Songs) { $Songs = 'menu', 'lobby', 'match', 'dispute', 'casting', 'crisis', 'endgame', 'victory', 'sz', 'trem', 'trem_volta', 'keys', 'gifts' }
$work = Join-Path $RepoRoot 'target\music'
$sounds = Join-Path $ClientDir 'sounds'
$godot = Get-GodotExe
New-Item -ItemType Directory -Force $work, "$sounds\music", "$sounds\menu" | Out-Null

$jobs = foreach ($song in $Songs) {
    $process = Start-Process python @("`"$PSScriptRoot\build.py`"", "`"$work`"", $song) -PassThru -NoNewWindow
    $null = $process.Handle
    $process
}
foreach ($job in $jobs) { $job.WaitForExit(); if ($job.ExitCode -ne 0) { throw 'A composicao falhou.' } }

foreach ($song in $Songs) {
    if ($song -eq 'keys') { Copy-Item "$work\menu_keys\*.wav" "$sounds\menu" -Force; continue }
    if ($song -eq 'gifts') { Copy-Item "$work\gift*.wav" $sounds -Force; continue }
    # 44 bytes of header, then 4 bytes for each sample of two channels.
    $samples = ((Get-Item "$work\$song.wav").Length - 44) / 4 + $(if ($OwnLead.ContainsKey($song)) { $OwnLead[$song] } else { $LeadSamples })
    $seconds = [Math]::Ceiling($samples / $Rate) + 2
    $recording = Start-Process $godot @('--path', "`"$PSScriptRoot\recorder`"", '--write-movie', "`"$work\$song.ogv`"", '--fixed-fps', '10', '--', "`"$work\$song.wav`"", $seconds) -Wait -PassThru -NoNewWindow -RedirectStandardOutput "$work\$song.log" -RedirectStandardError "$work\$song.err"
    if ($recording.ExitCode -ne 0) { throw "A gravacao de $song falhou. Veja $work\$song.err" }
    Invoke-Checked 'python' @("$PSScriptRoot\ogg.py", "$work\$song.ogv", "$sounds\music\$song.ogg", "$samples")
}
