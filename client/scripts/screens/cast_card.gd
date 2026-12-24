class_name CastCard
extends Control
## One place on the poster of the room: the character, the name and whether it is ready.

signal change_pressed

const LETTERS: Font = preload("res://fonts/trilho_inclinado.tres")
const STRONG: Font = preload("res://fonts/sinalizacao_negrito.tres")
const FOOT := 62.0

var seat := 0

var _model := Model.new()
var _change := Button.new()
var _name := ""
var _state := ""
var _state_color := Palette.PAPER
var _is_open := true
var _was_ready := false


func _init() -> void:
	size_flags_horizontal = SIZE_EXPAND_FILL
	size_flags_vertical = SIZE_EXPAND_FILL
	mouse_filter = MOUSE_FILTER_IGNORE
	_model.set_anchors_preset(PRESET_FULL_RECT)
	_model.offset_left = 4
	_model.offset_top = 4
	_model.offset_right = -4
	_model.offset_bottom = -FOOT
	_model.fill = 0.92
	add_child(_model)
	_change.text = "Mudar"
	_change.theme_type_variation = &"ActionButton"
	_change.add_theme_font_size_override(&"font_size", 15)
	_change.set_anchors_preset(PRESET_TOP_RIGHT)
	_change.position = Vector2(-96, 12)
	_change.pressed.connect(change_pressed.emit)
	add_child(_change)


func show_member(data: MatchData, member: Dictionary, is_host: bool) -> void:
	var id: int = member["id"]
	_name = member["name"]
	_model.show()
	if not data.look(id).equals(_model.look):
		_model.look = data.look(id)
	_model.color = data.player_color(id)
	_model.modulate = Color.WHITE if member["connected"] else Color(0.5, 0.52, 0.62)
	_change.visible = id == data.me
	var is_ready: bool = member["ready"]
	if not member["connected"]:
		_state = "Reconectando"
		_state_color = Palette.STRIKE
	elif is_host:
		_state = "Anfitrião"
		_state_color = Palette.CLOCK
	else:
		_state = "Pronto" if is_ready else "Se arrumando"
		_state_color = Palette.SIGNED if is_ready else Palette.PAPER
	# A confirmation is worth a small celebration.
	if is_ready and not _was_ready and not is_host:
		_model.act(Acting.Feeling.JOY)
	_was_ready = is_ready
	queue_redraw()


## `is_open` is false for places that this room does not offer.
func show_empty(is_open: bool) -> void:
	_name = ""
	_is_open = is_open
	_was_ready = false
	_model.hide()
	_model.look = null
	_change.hide()
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2(7, 9), size), Color(Palette.INK, 0.6))
	if _name.is_empty():
		draw_rect(Rect2(Vector2.ZERO, size), Color(Palette.INK, 0.82 if _is_open else 0.5))
		if _is_open:
			for edge: Array in [[Vector2(10, 10), Vector2(size.x - 10, 10)], [Vector2(size.x - 10, 10), size - Vector2(10, 10)], [size - Vector2(10, 10), Vector2(10, size.y - 10)], [Vector2(10, size.y - 10), Vector2(10, 10)]]:
				draw_dashed_line(edge[0], edge[1], Palette.NEUTRAL, 2.5, 12.0)
			draw_string(LETTERS, Vector2(0, size.y * 0.5), "Vaga", HORIZONTAL_ALIGNMENT_CENTER, size.x, 34, Palette.NEUTRAL)
		return
	draw_rect(Rect2(Vector2.ZERO, size), Palette.INK)
	var letters := 32
	while letters > 16 and LETTERS.get_string_size(_name, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x > size.x - 26:
		letters -= 1
	draw_string(LETTERS, Vector2(13, size.y - 29), _name, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, Palette.PAPER)
	draw_string(STRONG, Vector2(13, size.y - 10), _state, HORIZONTAL_ALIGNMENT_LEFT, size.x - 20, 15, _state_color)
