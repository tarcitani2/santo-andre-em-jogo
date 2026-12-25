class_name TickRow
extends Button
## Something to put in a deal or leave out: colour, box, name and what it is worth. Gold means it
## is in. `button_pressed` tells, as in any key that stays down.

const TALL := 34.0
const LETTERS := 17

var _word := ""
var _value := ""
var _color := Color.TRANSPARENT


static func create(text_: String, value: String, color := Color.TRANSPARENT) -> TickRow:
	var row := TickRow.new()
	row._word = text_
	row._value = value
	row._color = color
	row.toggle_mode = true
	row.theme_type_variation = &"BareButton"
	row.add_theme_stylebox_override(&"focus", StyleBoxEmpty.new())
	row.custom_minimum_size.y = TALL
	row.size_flags_horizontal = SIZE_EXPAND_FILL
	row.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	MenuSounds.mark(row, &"choose")
	for change: Signal in [row.mouse_entered, row.mouse_exited, row.focus_entered, row.focus_exited]:
		change.connect(row.queue_redraw)
	row.toggled.connect(row.queue_redraw.unbind(1))
	return row


func _draw() -> void:
	var is_in := button_pressed
	var plate := Rect2(1, 1, size.x - 2.0, size.y - 4.0)
	if is_in or is_hovered():
		draw_rect(plate, Kit.GOLD_LIGHT if is_in else Color(Palette.CLOCK, 0.28))
	draw_line(Vector2(0, size.y - 1.0), Vector2(size.x, size.y - 1.0), Color(Palette.INK, 0.2), 1.0)
	if has_focus(true):
		draw_rect(plate, Palette.SIGNED, false, 3.0)
	var ink := Color(Palette.INK, 0.5 if disabled and not is_in else 1.0)
	draw_rect(Rect2(1, 1, 8, plate.size.y), _color)
	var box := Kit.slab(Rect2(16, plate.get_center().y - 10.0, 22, 20), 4.0)
	draw_colored_polygon(box, Color.WHITE if not disabled else Color("ddcfb4"))
	Kit.edge(self, box, ink, 2.5)
	if is_in:
		var middle := Vector2(27, plate.get_center().y)
		draw_polyline(PackedVector2Array([middle + Vector2(-8, -1), middle + Vector2(-2, 6), middle + Vector2(12, -12)]), Palette.INK, 5.0, true)
	var worth := Kit.wide(Kit.STRONG, _value, LETTERS - 2)
	var base := plate.get_center().y + 6.0
	var room := size.x - worth - 66.0
	draw_string(Kit.STRONG, Vector2(48, base), _word, HORIZONTAL_ALIGNMENT_LEFT, room, Kit.fit(Kit.STRONG, _word, LETTERS, room), ink)
	draw_string(Kit.STRONG, Vector2(size.x - worth - 8.0, base), _value, HORIZONTAL_ALIGNMENT_LEFT, -1, LETTERS - 2, ink)
