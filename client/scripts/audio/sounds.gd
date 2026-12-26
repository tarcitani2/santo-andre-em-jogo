class_name Sounds
extends Node
## Plays short effects from anywhere: Sounds.play(&"cash"). Files come from tools/build_sounds.gd.

const VOICES := 8
const EFFECTS: Dictionary[StringName, AudioStream] = {
	&"dice": preload("res://sounds/dice.wav"),
	&"step": preload("res://sounds/step.wav"),
	&"cash": preload("res://sounds/cash.wav"),
	&"money_in": preload("res://sounds/money_in.wav"),
	&"money_out": preload("res://sounds/money_out.wav"),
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
	&"gift": preload("res://sounds/gift.wav"),
	&"gift_land": preload("res://sounds/gift_land.wav"),
}

static var _instance: Sounds

var _voices: Array[AudioStreamPlayer] = []
var _next := 0


## Before the screens enter, so that no button is missed.
func _enter_tree() -> void:
	for bus: StringName in [Preferences.MENU_BUS, Preferences.EFFECTS_BUS, Preferences.MUSIC_BUS]:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
			if bus == Preferences.MUSIC_BUS:
				AudioServer.add_bus_effect(AudioServer.bus_count - 1, _courtesy())
	Preferences.apply_sound()
	get_tree().node_added.connect(MenuSounds.listen)


func _ready() -> void:
	# Without a sound card, or in automated runs, there is nobody to hear it.
	if AudioServer.get_driver_name() == "Dummy":
		return
	_instance = self
	add_child(Music.new())
	for index: int in VOICES:
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		_voices.append(voice)


## The music steps back while an effect of the match is heard.
func _courtesy() -> AudioEffectCompressor:
	var effect := AudioEffectCompressor.new()
	effect.sidechain = Preferences.EFFECTS_BUS
	effect.threshold = -26.0
	effect.ratio = 4.0
	effect.attack_us = 8_000.0
	effect.release_ms = 420.0
	return effect


func _exit_tree() -> void:
	get_tree().node_added.disconnect(MenuSounds.listen)
	_instance = null


## Before closing the game. The engine only lets go of a sound after mixing once more.
static func silence() -> void:
	Music.silence()
	if _instance != null:
		for voice: AudioStreamPlayer in _instance._voices:
			voice.stop()


static func play(effect: StringName, pitch := 1.0, volume := 1.0) -> void:
	play_stream(EFFECTS[effect], pitch, volume)


static func play_stream(stream: AudioStream, pitch := 1.0, volume := 1.0, bus := Preferences.EFFECTS_BUS) -> void:
	if _instance == null:
		return
	var voice := _instance._voices[_instance._next]
	_instance._next = (_instance._next + 1) % VOICES
	voice.stream = stream
	voice.bus = bus
	voice.pitch_scale = pitch
	voice.volume_linear = volume
	voice.play()
