class_name Field
extends Control
## Something to fill in: a yellow folder tab with a drawing and a name, and the box under it. It
## dresses a LineEdit or an OptionButton, whichever is given.

const TAB := 34.0
const BOX := 46.0
const LETTERS := 20
## Of a LineEdit and of an OptionButton. What one does not know, it ignores.
const STATES: Array[StringName] = [&"normal", &"read_only", &"hover", &"pressed", &"hover_pressed", &"disabled"]

var _word := ""
var _icon := ""


static func create(title: String, icon_name: String, input: Control) -> Field:
	var field := Field.new()
	field._word = title.to_upper()
	field._icon = icon_name
	field.custom_minimum_size.y = TAB + BOX
	field.size_flags_horizontal = SIZE_EXPAND_FILL
	field.mouse_filter = MOUSE_FILTER_IGNORE
	field._dress(input)
	field.add_child(input)
	return field


func _dress(input: Control) -> void:
	input.set_anchors_preset(PRESET_FULL_RECT)
	input.offset_left = 12.0
	input.offset_top = TAB - 4.0
	input.offset_right = -4.0
	input.offset_bottom = -6.0
	dress(input, 20)


## The white box with round corners, for any input.
static func dress(input: Control, letters: int) -> void:
	for state: StringName in STATES:
		var box := _box(Palette.INK, 3, 0.0)
		if state == &"disabled":
			box.bg_color = Color("ddcfb4")
			box.border_color = Color(Palette.INK, 0.45)
			box.shadow_color = Color.TRANSPARENT
		input.add_theme_stylebox_override(state, box)
	input.add_theme_stylebox_override(&"focus", _box(Color("17b98d"), 5, 3.0))
	input.add_theme_font_size_override(&"font_size", letters)


static func _box(line: Color, width: int, reach: float) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Kit.CREAM
	# The focus is drawn over the box and must not hide what is written.
	box.draw_center = reach == 0.0
	box.border_color = line
	box.set_border_width_all(width)
	box.set_corner_radius_all(6)
	box.set_expand_margin_all(reach)
	box.skew = Vector2(0.06, 0)
	box.content_margin_left = 16.0
	box.content_margin_right = 12.0
	if reach == 0.0:
		box.shadow_color = Color(Palette.INK, 0.45)
		box.shadow_size = 1
		box.shadow_offset = Vector2(4, 5)
	return box


func _draw() -> void:
	var room := size.x - 60.0
	var letters := Kit.fit(Kit.LETTERS, _word, LETTERS, room - 58.0)
	var wide := minf(Kit.LETTERS.get_string_size(_word, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x + 74.0, size.x - 14.0)
	var tab := PackedVector2Array([
		Vector2(16, 3), Vector2(44, 3), Vector2(50, 0), Vector2(wide, 0), Vector2(wide + 7, 6), Vector2(wide - 2, TAB + 6), Vector2(0, TAB + 6), Vector2(1, TAB)])
	draw_colored_polygon(Kit.moved(tab, Vector2(4, 4)), Color(Palette.INK, 0.4))
	draw_colored_polygon(tab, Palette.CLOCK)
	Kit.edge(self, tab, Palette.INK, 3.0)
	Icons.draw_solid(self, _icon, Rect2(18, 4, 22, 22), Palette.INK, Palette.CLOCK)
	draw_string(Kit.LETTERS, Vector2(54, TAB * 0.5 + letters * 0.36), _word, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, Palette.INK)
