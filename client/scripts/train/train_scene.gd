class_name TrainScene
extends Control
## The show of the Christmas train over a match: takes the screen, follows its song beat by beat
## and gives everything back. The server stops the clock of the match for as long as it lasts, so
## nobody loses time and nobody can skip it: everybody sees it together.
##
## `TrainShow` is the train, `TrainTitles` what is written over it. `seek` goes to any moment.

signal done

const SONG := "res://sounds/music/trem.ogg"
const SONG_BACK := "res://sounds/music/trem_volta.ogg"
## Farther than this from the song, in seconds, the picture jumps to where it is.
const TOLERANCE := 0.07

var beat := 0.0
## Stands still, for whoever is taking pictures.
var is_frozen := false

var _show := TrainShow.new()
var _titles := TrainTitles.new()
var _view: TableView
## What leaves the screen meanwhile.
var _pieces: Array[CanvasItem] = []
var _voice: AudioStreamPlayer
var _landings: Array[float] = []


## `event` is the one that the server sent, for the train that comes or for the one that goes.
static func create(event: Dictionary, data: MatchData, view: TableView, pieces: Array[CanvasItem]) -> TrainScene:
	var scene := TrainScene.new()
	scene._view = view
	scene._pieces = pieces
	var show_ := scene._show
	show_.table = view.table
	show_.is_leaving = event["event"] == "gift_train_left"
	for space: int in event["left" if show_.is_leaving else "gifts"]:
		show_.gifts.append(space)
	if not show_.is_leaving:
		show_.golden = int(event["golden"])
	scene._titles.is_leaving = show_.is_leaving
	if show_.is_leaving and not (event["consoled"] as Array).is_empty():
		var names: Array[String] = []
		for id: int in event["consoled"]:
			names.append(data.player_name(id))
		var who := ", ".join(names) if names.size() <= 4 else "%d pessoas" % names.size()
		scene._titles.farewell = "Panetone e %s para %s" % [GameClient.short_money(event["amount"]), who]
	show_.station = TrainShow.find_station(view.table.circuit, data)
	return scene


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP


func _ready() -> void:
	_view.table.gifts.show_all(_show.gifts, _show.golden, _view.table.world_of)
	_view.table.add_child(_show)
	_landings = _show.landings()
	_landings.sort()
	add_child(_titles)
	_sing()
	_show_beat()


func _exit_tree() -> void:
	_show.queue_free()
	_view.decor.lit = 4
	for piece: CanvasItem in _pieces:
		if is_instance_valid(piece):
			piece.modulate.a = 1.0


func length() -> float:
	return TrainShow.BACK_LENGTH if _show.is_leaving else TrainShow.LENGTH


func _sing() -> void:
	Music.stop()
	if AudioServer.get_driver_name() == "Dummy":
		return
	_voice = AudioStreamPlayer.new()
	_voice.stream = load(SONG_BACK if _show.is_leaving else SONG) as AudioStream
	_voice.bus = Preferences.MUSIC_BUS
	add_child(_voice)
	_voice.play()


## Whether the interface gave the whole screen to it.
func is_alone() -> bool:
	return _pieces_seen() < 0.5


## Goes to a moment of the song, in beats, and takes the song along.
func seek(to: float) -> void:
	beat = to
	if _voice != null and not is_frozen:
		_voice.seek(to * SecretAct.BEAT)
	_show_beat()


func _process(delta: float) -> void:
	if is_frozen:
		return
	var before := beat
	beat += delta / SecretAct.BEAT
	if _voice != null and _voice.playing:
		var heard := _voice.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency()
		if absf(heard - beat * SecretAct.BEAT) > TOLERANCE and heard > 0.0:
			beat = heard / SecretAct.BEAT
	for landing: float in _landings:
		if landing > before and landing <= beat and not _show.is_leaving:
			Sounds.play(&"gift_land", randf_range(0.9, 1.15), 0.7)
	if beat >= length():
		set_process(false)
		done.emit()
		return
	_show_beat()


func _show_beat() -> void:
	_show.play(beat)
	_titles.play(beat)
	var seen := _pieces_seen()
	for piece: CanvasItem in _pieces:
		piece.modulate.a = seen
	if not _show.is_leaving:
		_view.decor.lit = 4 if beat >= TrainShow.FINALE else maxi(0, 4 - ceili(beat + 0.001)) if beat < 4.0 else 0


## The pieces of the interface give way while the board tells the story.
func _pieces_seen() -> float:
	if _show.is_leaving:
		return 1.0
	return maxf(1.0 - smoothstep(0.0, 1.0, beat), smoothstep(TrainShow.LENGTH - 0.9, TrainShow.LENGTH, beat))


## Nothing under the show hears a key.
func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.is_pressed():
		get_viewport().set_input_as_handled()
