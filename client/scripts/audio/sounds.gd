class_name Sounds
extends Node
## Plays short effects from anywhere: Sounds.play(&"cash"). Files come from tools/build_sounds.gd.

const VOICES := 8
const EFFECTS: Dictionary[StringName, AudioStream] = {
	&"dice": preload("res://sounds/dice.wav"),
	&"step": preload("res://sounds/step.wav"),
	&"cash": preload("res://sounds/cash.wav"),
	&"poster": preload("res://sounds/poster.wav"),
	&"whistle": preload("res://sounds/whistle.wav"),
	&"tick": preload("res://sounds/tick.wav"),
	&"stamp": preload("res://sounds/stamp.wav"),
	&"refused": preload("res://sounds/refused.wav"),
	&"turn": preload("res://sounds/turn.wav"),
	&"bankrupt": preload("res://sounds/bankrupt.wav"),
	&"victory": preload("res://sounds/victory.wav"),
	&"hit": preload("res://sounds/hit.wav"),
	&"card": preload("res://sounds/card.wav"),
	&"cell": preload("res://sounds/cell.wav"),
	&"siren": preload("res://sounds/siren.wav"),
}

static var _instance: Sounds

var _voices: Array[AudioStreamPlayer] = []
var _next := 0


func _ready() -> void:
	# Without a sound card, or in automated runs, there is nobody to hear it.
	if AudioServer.get_driver_name() == "Dummy":
		return
	_instance = self
	for index: int in VOICES:
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		_voices.append(voice)


func _exit_tree() -> void:
	_instance = null


## Before closing the game. The engine only lets go of a sound after mixing once more.
static func silence() -> void:
	if _instance != null:
		for voice: AudioStreamPlayer in _instance._voices:
			voice.stop()


static func play(effect: StringName, pitch := 1.0, volume := 1.0) -> void:
	if _instance == null:
		return
	var voice := _instance._voices[_instance._next]
	_instance._next = (_instance._next + 1) % VOICES
	voice.stream = EFFECTS[effect]
	voice.pitch_scale = pitch
	voice.volume_linear = volume
	voice.play()
