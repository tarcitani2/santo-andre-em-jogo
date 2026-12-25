class_name Tag
extends Control
## One or two words on a small slab of colour: what kind of thing this is.

const TALL := 22.0
const LETTERS := 14

var _word := ""
var _color := Palette.INK


static func create(text: String, color := Palette.INK) -> Tag:
	var tag := Tag.new()
	tag._word = text.to_upper()
	tag._color = color
	tag.custom_minimum_size = Vector2(Kit.wide(Kit.UPRIGHT, tag._word, LETTERS) + 24.0, TALL)
	tag.size_flags_horizontal = SIZE_SHRINK_BEGIN
	tag.size_flags_vertical = SIZE_SHRINK_CENTER
	tag.mouse_filter = MOUSE_FILTER_IGNORE
	return tag


func _draw() -> void:
	draw_colored_polygon(Kit.slab(Rect2(Vector2.ZERO, Vector2(size.x, TALL)), 6.0), _color)
	draw_string(Kit.UPRIGHT, Vector2(0, 16), _word, HORIZONTAL_ALIGNMENT_CENTER, size.x, LETTERS, Kit.CREAM if _color.get_luminance() < 0.35 else Palette.INK)
