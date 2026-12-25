class_name NoteBox
extends Control
## The most important number of a sheet, on a tan plate with a drawing.

const TALL := 58.0
const GROUND := Color("ecd3a0")

var _label := ""
var _value := ""
var _icon := ""


static func create(label: String, value: String, icon_name: String) -> NoteBox:
	var note := NoteBox.new()
	note._label = label.to_upper()
	note._value = value.to_upper()
	note._icon = icon_name
	note.custom_minimum_size.y = TALL
	note.mouse_filter = MOUSE_FILTER_IGNORE
	return note


func _draw() -> void:
	var plate := StyleBoxFlat.new()
	plate.bg_color = GROUND
	plate.set_corner_radius_all(5)
	draw_style_box(plate, Rect2(Vector2.ZERO, size))
	Icons.draw(self, _icon, Rect2(12, TALL / 2.0 - 18.0, 36, 36), Palette.INK, 2.6, Palette.SIGNED)
	var room := size.x - 70.0
	draw_string(Kit.UPRIGHT, Vector2(60, 23), _label, HORIZONTAL_ALIGNMENT_LEFT, room, 16, Palette.DEBT)
	draw_string(Kit.UPRIGHT, Vector2(60, 47), _value, HORIZONTAL_ALIGNMENT_LEFT, -1, Kit.fit(Kit.UPRIGHT, _value, 22, room), Palette.INK)
