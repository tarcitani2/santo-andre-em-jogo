class_name OrLine
extends Control
## "OU" between two ways of doing the same thing.


func _init() -> void:
	custom_minimum_size.y = 28.0
	mouse_filter = MOUSE_FILTER_IGNORE


func _draw() -> void:
	var middle := size / 2.0
	for way: float in [-1.0, 1.0]:
		draw_line(middle + Vector2(42 * way, 0), middle + Vector2((size.x / 2.0 - 34.0) * way, 0), Palette.INK, 2.5)
	var plate := Kit.slab(Rect2(middle - Vector2(32, 13), Vector2(64, 26)), 7.0)
	draw_colored_polygon(plate, Palette.DEBT)
	Kit.edge(self, plate, Palette.INK, 3.0)
	draw_string(Kit.LETTERS, Vector2(middle.x - 32, middle.y + 7), "OU", HORIZONTAL_ALIGNMENT_CENTER, 64, 19, Kit.CREAM)
