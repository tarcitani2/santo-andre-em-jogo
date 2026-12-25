class_name SettingRow
extends HBoxContainer
## One choice: drawing and name on the left, the control on the right and a thin line under it.
## An explanation, if any, goes under the name.

const TALL := 45.0
const CONTROL := 300.0
const ICON := 28.0

var _icon := ""


static func create(title: String, icon_name: String, control: Control, help := "") -> SettingRow:
	var row := SettingRow.new()
	row._icon = icon_name
	row.custom_minimum_size.y = TALL if help.is_empty() else TALL + 14.0
	row.add_theme_constant_override(&"separation", 16)
	var space := Control.new()
	space.custom_minimum_size.x = ICON + 14.0
	space.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_child(space)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override(&"separation", 0)
	var label := Label.new()
	label.text = title.to_upper()
	label.add_theme_font_override(&"font", Kit.LETTERS)
	label.add_theme_font_size_override(&"font_size", 22)
	label.add_theme_color_override(&"font_color", Palette.INK)
	words.add_child(label)
	if not help.is_empty():
		var note := Label.new()
		note.text = help
		note.theme_type_variation = &"Small"
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		words.add_child(note)
	row.add_child(words)
	control.custom_minimum_size = Vector2(CONTROL, 34)
	control.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_child(control)
	return row


func _draw() -> void:
	Icons.draw_solid(self, _icon, Rect2(8, (size.y - ICON) / 2.0 - 1.0, ICON, ICON), Palette.INK, Palette.PAPER)
	draw_line(Vector2(0, size.y - 1), Vector2(size.x, size.y - 1), Color("b98d63", 0.55), 1.5)
