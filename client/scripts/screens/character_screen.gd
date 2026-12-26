class_name CharacterScreen
extends Control
## Choosing who I play: the stage on the left and the sheet with the cast on the right. Pointing at
## somebody brings that person to the stage, and leaving brings back mine. A click makes it mine.

signal done

## Width this was laid out for. In wider windows the sheet stays on the right and the stage grows.
const LAID_OUT := 1280.0
## Crossing the row with the mouse does not call everybody to the stage.
const CALL_SECONDS := 0.07

var _stage := CastStage.new()
var _sheet := CastSheet.new()
var _back: SolidKey
var _called := -1
var _call_in := 0.0
var _from_room := false


func _ready() -> void:
	add_child(_stage)
	_sheet.set_anchors_preset(PRESET_RIGHT_WIDE)
	_sheet.offset_left = -LAID_OUT
	add_child(_sheet)
	_back = SolidKey.create("Voltar ao menu", "back", _finish)
	MenuSounds.mark(_back, &"back")
	_back.custom_minimum_size = Vector2(252, 60)
	_back.set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT)
	_back.position = Vector2(26, size.y - 80.0)
	add_child(_back)
	_sheet.picked.connect(_choose)
	_sheet.looked_at.connect(_call_to_stage)
	_sheet.looked_away.connect(func() -> void: _call_to_stage(Preferences.character))
	resized.connect(_lay_out)
	_lay_out()
	hide()


## `taken` are the characters of the others in the room, if there is one.
func open(taken: Array[int], from_room := false) -> void:
	_from_room = from_room
	_back.word = "Voltar para a sala" if from_room else "Voltar ao menu"
	_called = -1
	_stage.clear()
	_sheet.deal(Preferences.character, taken)
	show()
	_bring(Preferences.character)
	Music.play(Music.CASTING)
	MenuSounds.play(&"character")


## Shows somebody without choosing.
func visit(character: int) -> void:
	_called = -1
	_sheet.turn_to(character)
	_bring(character)


func _lay_out() -> void:
	# A little under the red wall, which covers the rest.
	_stage.size = Vector2(size.x - LAID_OUT + CastSheet.EDGE_TOP, size.y)
	# In the pictures there is no left shoe under the key, so it follows the person.
	_back.position = Vector2(26.0 + maxf(0.0, (_stage.size.x - CastSheet.EDGE_TOP) / 2.0), size.y - 80.0)


func _process(delta: float) -> void:
	if visible and _called >= 0:
		_call_in -= delta
		if _call_in <= 0.0:
			_bring(_called)
			_called = -1


func _call_to_stage(character: int) -> void:
	_called = character
	_call_in = CALL_SECONDS


func _bring(character: int) -> void:
	_stage.present(character)
	_sheet.describe(character)


func _choose(character: int) -> void:
	Preferences.character = character
	_called = -1
	_bring(character)
	_sheet.mark(character)
	_stage.celebrate()
	Sounds.play(&"stamp", 1.05, 0.5)


func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		MenuSounds.play(&"back")
		_finish()


func _finish() -> void:
	Preferences.save()
	hide()
	Music.play(Music.LOBBY if _from_room else Music.MENU)
	done.emit()
