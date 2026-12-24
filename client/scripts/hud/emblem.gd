class_name Emblem
extends Control
## A large pictogram over the burst of the cards.

var _icon := ""
var _color := Palette.CLOCK


static func create(icon: String, color: Color, height: float) -> Emblem:
	var emblem := Emblem.new()
	emblem._icon = icon
	emblem._color = color
	emblem.custom_minimum_size = Vector2(0, height)
	emblem.mouse_filter = MOUSE_FILTER_IGNORE
	return emblem


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Palette.INK)
	var frame := PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)])
	var middle := size / 2.0
	for ray: int in 20:
		var angle := TAU * ray / 20.0 + 0.08
		for part: PackedVector2Array in Geometry2D.intersect_polygons(frame, PackedVector2Array([middle, middle + Vector2.from_angle(angle) * size.x, middle + Vector2.from_angle(angle + 0.16) * size.x])):
			draw_colored_polygon(part, _color)
	var side := size.y * 0.76
	draw_set_transform(middle, -0.1)
	draw_rect(Rect2(-side / 2.0 + 5, -side / 2.0 + 6, side, side), Palette.INK)
	draw_rect(Rect2(-side / 2.0, -side / 2.0, side, side), Palette.PAPER)
	draw_rect(Rect2(-side / 2.0, -side / 2.0, side, side), Palette.INK, false, 3.5)
	Icons.draw(self, _icon, Rect2(-side * 0.37, -side * 0.37, side * 0.74, side * 0.74), Palette.INK, 2.7, _color.lightened(0.2))
	draw_set_transform(Vector2.ZERO)
