# Composes the songs and the voice of the menus and puts them in client\sounds.
# Needs Python with numpy. With names, only those songs: record.ps1 menu match natal
param([Parameter(ValueFromRemainingArguments = $true)][string[]]$Songs)
. (Join-Path $PSScriptRoot '..\..\scripts\lib\common.ps1')

# Same start in every file: half a second before the point where a song goes round. The player
# comes back to it, see LOOP_FROM in client\scripts\audio\music.gd.
$LeadSamples = 24000
# These are not a circle. The first one already has the beginning of the round written again, with two seconds
# to spare, and the ones of the train play only once.
$OwnLead = @{ sz = -96000; trem = 0; trem_volta = 0 }
$Rate = 48000
# The theme of the game for each holiday, see epocas.py. They live in a folder of their own and are lighter: there are many.
$Holidays = 'natal', 'ano_novo', 'carnaval', 'pascoa', 'aniversario_da_cidade', 'tiradentes', 'dia_do_trabalho', 'corpus_christi', 'festa_junina', 'independencia', 'padroeira', 'finados', 'republica', 'consciencia_negra'
$AtOnce = 5
if (-not $Songs) { $Songs = @('menu', 'lobby', 'match', 'dispute', 'casting', 'crisis', 'endgame', 'victory', 'sz', 'trem', 'trem_volta', 'keys', 'gifts') + $Holidays }
$work = Join-Path $RepoRoot 'target\music'
$sounds = Join-Path $ClientDir 'sounds'
$godot = Get-GodotExe
New-Item -ItemType Directory -Force $work, "$sounds\music\epocas", "$sounds\menu" | Out-Null

$jobs = foreach ($song in $Songs) {
    $process = Start-Process python @("`"$PSScriptRoot\build.py`"", "`"$work`"", $song) -PassThru -NoNewWindow
    $null = $process.Handle
    $process
}
foreach ($job in $jobs) { $job.WaitForExit(); if ($job.ExitCode -ne 0) { throw 'A composicao falhou.' } }

# 44 bytes of header, then 4 bytes for each sample of two channels.
function Get-Samples([string]$Song) {
    ((Get-Item "$work\$Song.wav").Length - 44) / 4 + $(if ($OwnLead.ContainsKey($Song)) { $OwnLead[$Song] } else { $LeadSamples })
}

if ($Songs -contains 'keys') { Copy-Item "$work\menu_keys\*.wav" "$sounds\menu" -Force }
if ($Songs -contains 'gifts') { Copy-Item "$work\gift*.wav" $sounds -Force }
$pending = @($Songs | Where-Object { $_ -notin 'keys', 'gifts' })
foreach ($isLight in $false, $true) {
    $group = @($pending | Where-Object { ($_ -in $Holidays) -eq $isLight })
    if (-not $group) { continue }
    # Out of the screen and without the focus, for whoever is using the computer.
    $override = Join-Path $PSScriptRoot 'recorder\override.cfg'
    $quality = $(if ($isLight) { '0.3' } else { '0.5' })
    [IO.File]::WriteAllText($override, "[display]`nwindow/size/no_focus=true`nwindow/size/initial_position_type=0`nwindow/size/initial_position=Vector2i(200, -9000)`n[editor]`nmovie_writer/ogv/audio_quality=$quality`n")
    try {
        for ($first = 0; $first -lt $group.Count; $first += $AtOnce) {
            $running = foreach ($song in $group[$first..([Math]::Min($first + $AtOnce, $group.Count) - 1)]) {
                $seconds = [Math]::Ceiling((Get-Samples $song) / $Rate) + 2
                $process = Start-Process $godot @('--path', "`"$PSScriptRoot\recorder`"", '--write-movie', "`"$work\$song.ogv`"", '--fixed-fps', '10', '--', "`"$work\$song.wav`"", $seconds) -PassThru -NoNewWindow -RedirectStandardOutput "$work\$song.log" -RedirectStandardError "$work\$song.err"
                $null = $process.Handle
                @{ Song = $song; Process = $process }
            }
            foreach ($one in $running) {
                $one.Process.WaitForExit()
                if ($one.Process.ExitCode -ne 0) { throw "A gravacao de $($one.Song) falhou. Veja $work\$($one.Song).err" }
            }
        }
    }
    finally { Remove-Item $override -ErrorAction SilentlyContinue }
    $folder = $(if ($isLight) { "$sounds\music\epocas" } else { "$sounds\music" })
    foreach ($song in $group) { Invoke-Checked 'python' @("$PSScriptRoot\ogg.py", "$work\$song.ogv", "$folder\$song.ogg", "$(Get-Samples $song)") }
}
