class_name LabelPlate
extends Control
## A few words on a small cream slab.

var _word := ""


static func create(text: String, side: Vector2) -> LabelPlate:
	var plate := LabelPlate.new()
	plate._word = text.to_upper()
	plate.size = side
	plate.mouse_filter = MOUSE_FILTER_IGNORE
	return plate


func _draw() -> void:
	var slab := Kit.slab(Rect2(Vector2.ZERO, size), 10.0)
	draw_colored_polygon(Kit.moved(slab, Vector2(4, 5)), Palette.INK)
	draw_colored_polygon(slab, Kit.CREAM)
	Kit.edge(self, slab, Palette.INK, 3.0)
	draw_string(Kit.LETTERS, Vector2(0, size.y / 2.0 + 8.0), _word, HORIZONTAL_ALIGNMENT_CENTER, size.x, 22, Palette.INK)
