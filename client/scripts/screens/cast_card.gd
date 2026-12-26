class_name CastCard
extends Control
## One place in the waiting room: the character, the name on a slab and, on the strip at the foot,
## whether that person is ready.

signal change_pressed
## The host wants this place back.
signal kick_pressed(player: int)

const STRIP := 34.0
const SLAB := 38.0
## How much of the slab goes over the picture.
const OVER := 3.0
const LINE := 4.0
const KEY_TALL := 40.0

var seat := 0

var _model := Model.new()
## Drawn over the character.
var _front := Control.new()
var _change := SolidKey.create("Mudar", "mask", func() -> void: change_pressed.emit())
var _kick := SolidKey.create("Tirar", "exit", func() -> void: kick_pressed.emit(_player), SolidKey.Tone.PAPER)
var _player := MatchData.NOBODY
var _name := ""
var _state := ""
var _icon := ""
var _color := Kit.CREAM
var _is_open := true
var _was_ready := false


func _init() -> void:
	size_flags_horizontal = SIZE_EXPAND_FILL
	size_flags_vertical = SIZE_EXPAND_FILL
	mouse_filter = MOUSE_FILTER_IGNORE
	_model.set_anchors_preset(PRESET_FULL_RECT)
	_model.offset_left = LINE
	_model.offset_top = LINE
	_model.offset_right = -LINE
	_model.offset_bottom = -(STRIP + SLAB - OVER)
	# Leaves room for the key above the head.
	_model.fill = 0.84
	_model.stands = true
	add_child(_model)
	_front.set_anchors_preset(PRESET_FULL_RECT)
	_front.mouse_filter = MOUSE_FILTER_IGNORE
	_front.draw.connect(_draw_front)
	add_child(_front)
	for key: SolidKey in [_change, _kick]:
		key.set_anchors_preset(PRESET_TOP_WIDE)
		key.offset_left = 10
		key.offset_right = -10
		key.offset_top = 9
		key.offset_bottom = 9 + KEY_TALL
		key.custom_minimum_size.y = KEY_TALL
		key.hide()
		add_child(key)
	MenuSounds.mark(_change, MenuSounds.SILENT)


func show_member(data: MatchData, member: Dictionary, is_host: bool) -> void:
	var id: int = member["id"]
	_name = String(member["name"]).to_upper()
	_model.show()
	_front.show()
	if data.character(id) != _model.character:
		_model.character = data.character(id)
	_model.modulate = Color.WHITE if member["connected"] else Color(0.5, 0.52, 0.62)
	_player = id
	_change.visible = id == data.me
	_kick.visible = data.is_host() and id != data.me
	var is_ready: bool = member["ready"]
	if not member["connected"]:
		_say("Reconectando", "network", Palette.STRIKE)
	elif is_host:
		_say("Anfitrião", "crown", Palette.CLOCK)
	elif is_ready:
		_say("Pronto", "check", Palette.SIGNED)
	else:
		_say("Se arrumando", "history", Color("d5c4a2"))
	# A confirmation is worth a small celebration.
	if is_ready and not _was_ready and not is_host:
		_model.act(Acting.Feeling.JOY)
	_was_ready = is_ready
	queue_redraw()
	_front.queue_redraw()


## `is_open` is false for places that this room does not offer.
func show_empty(is_open: bool) -> void:
	_name = ""
	_is_open = is_open
	_was_ready = false
	_model.hide()
	_front.hide()
	_model.character = -1
	_change.hide()
	_kick.hide()
	queue_redraw()


func _say(state: String, icon: String, color: Color) -> void:
	_state = state.to_upper()
	_icon = icon
	_color = color


func _draw() -> void:
	if not _name.is_empty():
		draw_rect(Rect2(Vector2(6, 8), size), Color(Palette.INK, 0.5))
		draw_rect(Rect2(Vector2.ZERO, size), Palette.INK)
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color(Palette.INK, 0.62 if _is_open else 0.4))
	if not _is_open:
		return
	var edge := Rect2(Vector2(10, 10), size - Vector2(20, 20))
	var corners := Kit.box(edge)
	for side: int in 4:
		draw_dashed_line(corners[side], corners[(side + 1) % 4], Palette.NEUTRAL, 3.0, 12.0)
	Icons.draw_solid(self, "person", Rect2(size / 2.0 - Vector2(32, 62), Vector2(64, 64)), Palette.NEUTRAL, Palette.INK)
	draw_string(Kit.LETTERS, Vector2(0, size.y / 2.0 + 42.0), "VAGA", HORIZONTAL_ALIGNMENT_CENTER, size.x, 32, Kit.CREAM)


func _draw_front() -> void:
	var strip := Rect2(LINE, size.y - STRIP, size.x - LINE * 2.0, STRIP - LINE)
	_front.draw_rect(strip, _color)
	var ink := Kit.CREAM if _color.get_luminance() < 0.3 else Palette.INK
	var letters := Kit.fit(Kit.UPRIGHT, _state, 19, strip.size.x - 48.0)
	var left := (size.x - Kit.wide(Kit.UPRIGHT, _state, letters) - 26.0) / 2.0
	Icons.draw_solid(_front, _icon, Rect2(left, strip.get_center().y - 10.0, 20, 20), ink, _color)
	_front.draw_string(Kit.UPRIGHT, Vector2(left + 27.0, strip.get_center().y + letters * 0.36), _state, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, ink)
	var slab := Rect2(9, size.y - STRIP - SLAB, size.x - 22.0, SLAB - 7.0)
	Kit.plate(_front, Kit.slab(slab, 8.0), Kit.CREAM, 3.0, Vector2(3, 4))
	letters = Kit.fit(Kit.LETTERS, _name, 25, slab.size.x - 30.0)
	_front.draw_string(Kit.LETTERS, Vector2(slab.position.x, slab.get_center().y + letters * 0.36), _name, HORIZONTAL_ALIGNMENT_CENTER, slab.size.x, letters, Palette.INK)
