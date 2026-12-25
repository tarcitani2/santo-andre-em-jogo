class_name IconDot
extends Control
## A small drawing in front of a line of text.

const SIDE := 24.0

var _icon := ""


static func create(icon_name: String) -> IconDot:
	var dot := IconDot.new()
	dot._icon = icon_name
	dot.custom_minimum_size = Vector2(SIDE, SIDE)
	dot.size_flags_vertical = SIZE_SHRINK_CENTER
	dot.mouse_filter = MOUSE_FILTER_IGNORE
	return dot


func _draw() -> void:
	Icons.draw_solid(self, _icon, Rect2(Vector2.ZERO, Vector2(SIDE, SIDE)), Palette.INK, Kit.CREAM)
