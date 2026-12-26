class_name Music
extends Node
## The songs. One plays at a time and gives way slowly to the next. The song of the match has a
## second layer, written over the same bars, that comes in while somebody disputes a street.
## Everything comes from tools/music.

const MENU := &"menu"
const LOBBY := &"lobby"
const MATCH := &"match"
const CASTING := &"casting"
const CRISIS := &"crisis"
const ENDGAME := &"endgame"
const VICTORY := &"victory"
const SONGS: Dictionary[StringName, AudioStreamOggVorbis] = {
	MENU: preload("res://sounds/music/menu.ogg"),
	LOBBY: preload("res://sounds/music/lobby.ogg"),
	MATCH: preload("res://sounds/music/match.ogg"),
	CASTING: preload("res://sounds/music/casting.ogg"),
	CRISIS: preload("res://sounds/music/crisis.ogg"),
	ENDGAME: preload("res://sounds/music/endgame.ogg"),
	VICTORY: preload("res://sounds/music/victory.ogg"),
}
const DISPUTE: AudioStreamOggVorbis = preload("res://sounds/music/dispute.ogg")
## Bars and beats per minute, as in tools/music/songs.py. They tell how long one turn is.
const SHAPES: Dictionary[StringName, Vector2] = {
	MENU: Vector2(32, 104),
	LOBBY: Vector2(16, 84),
	MATCH: Vector2(32, 96),
	CASTING: Vector2(16, 100),
	CRISIS: Vector2(16, 88),
	ENDGAME: Vector2(32, 114),
	VICTORY: Vector2(16, 118),
}
const BEATS := 4
const FADE_SECONDS := 1.4
const SILENT_DB := -60.0
const TENSION_SECONDS := 0.7
const CALM_SECONDS := 2.5
const TENSION_LAYER := 1

static var _instance: Music

var _name := &""
var _player: AudioStreamPlayer
var _layers := AudioStreamSynchronized.new()
var _is_tense := false
var _tension_db := SILENT_DB
var _swell: Tween
var _rise: Tween


func _enter_tree() -> void:
	_instance = self
	_layers.stream_count = 2
	_layers.set_sync_stream(0, turning(SONGS[MATCH], SHAPES[MATCH]))
	_layers.set_sync_stream(TENSION_LAYER, turning(DISPUTE, SHAPES[MATCH]))
	_set_tension(SILENT_DB)


func _exit_tree() -> void:
	_instance = null


## Goes to a song. The one that is already playing goes on.
static func play(song: StringName) -> void:
	if _instance != null and _instance._name != song:
		_instance._change(song)


static func stop() -> void:
	play(&"")


## Stops in the middle of a note, for whatever breaks into the scene.
static func cut() -> void:
	if _instance != null:
		_instance._name = &""
		_instance._player = null
		for player: Node in _instance.get_children():
			player.queue_free()


## Before closing the game, without waiting for any fade.
static func silence() -> void:
	if _instance != null:
		for player: Node in _instance.get_children():
			(player as AudioStreamPlayer).stop()


## Somebody pays more, or a card is about to hit: the clock is running.
static func set_tense(is_tense: bool) -> void:
	if _instance == null or _instance._is_tense == is_tense:
		return
	_instance._is_tense = is_tense
	if _instance._swell != null:
		_instance._swell.kill()
	_instance._swell = _instance.create_tween()
	_instance._swell.tween_method(_instance._set_tension, _instance._tension_db, 0.0 if is_tense else SILENT_DB, TENSION_SECONDS if is_tense else CALM_SECONDS)


## Makes a song go round. The file has a bit more than one turn, so it comes back to the point
## that is exactly one turn before the end and nobody hears the seam.
static func turning(song: AudioStreamOggVorbis, shape: Vector2) -> AudioStreamOggVorbis:
	song.loop = true
	song.loop_offset = song.get_length() - shape.x * BEATS * 60.0 / shape.y
	return song


func _change(song: StringName) -> void:
	_name = song
	if _player != null:
		var leaving := _player
		_rise.kill()
		var fall := leaving.create_tween()
		fall.tween_property(leaving, ^"volume_linear", 0.0, FADE_SECONDS)
		fall.tween_callback(leaving.queue_free)
		_player = null
	if song.is_empty():
		return
	_player = AudioStreamPlayer.new()
	_player.stream = _layers if song == MATCH else turning(SONGS[song], SHAPES[song])
	_player.bus = Preferences.MUSIC_BUS
	_player.volume_linear = 0.0
	add_child(_player)
	_player.play()
	_rise = _player.create_tween()
	_rise.tween_property(_player, ^"volume_linear", 1.0, FADE_SECONDS)


func _set_tension(db: float) -> void:
	_tension_db = db
	_layers.set_sync_stream_volume(TENSION_LAYER, db)
