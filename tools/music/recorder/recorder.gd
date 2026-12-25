extends Node
## Plays a WAV round and round for the seconds asked: `-- <file.wav> <seconds>`.

const FRAMES := 10.0


func _ready() -> void:
	var asked := OS.get_cmdline_user_args()
	var song := AudioStreamWAV.load_from_file(asked[0])
	song.loop_mode = AudioStreamWAV.LOOP_FORWARD
	song.loop_end = song.data.size() / 4
	var player := AudioStreamPlayer.new()
	player.stream = song
	add_child(player)
	player.play()
	# Frames, because a movie is written faster than the clock.
	for frame: int in int(asked[1].to_float() * FRAMES):
		await get_tree().process_frame
	get_tree().quit()
