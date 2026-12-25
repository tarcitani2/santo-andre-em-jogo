class_name TraitPlate
extends Control
## One word with a drawing, on a small tan plate.

const TALL := 32.0
const LETTERS := 16

var _word := ""
var _icon := ""


static func create(text: String, icon_name: String) -> TraitPlate:
	var chip := TraitPlate.new()
	chip._word = text.to_upper()
	chip._icon = icon_name
	chip.mouse_filter = MOUSE_FILTER_IGNORE
	chip.custom_minimum_size = Vector2(Kit.LETTERS.get_string_size(chip._word, HORIZONTAL_ALIGNMENT_LEFT, -1, LETTERS).x + 50.0, TALL)
	return chip


func _draw() -> void:
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color("e9c88d")
	plate.set_corner_radius_all(4)
	draw_style_box(plate, Rect2(Vector2.ZERO, size))
	Icons.draw_solid(self, _icon, Rect2(8, 5, 22, 22), Palette.INK, plate.bg_color)
	draw_string(Kit.LETTERS, Vector2(37, TALL / 2.0 + 6.0), _word, HORIZONTAL_ALIGNMENT_LEFT, -1, LETTERS, Palette.INK)
