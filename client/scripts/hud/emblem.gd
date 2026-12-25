class_name Emblem
extends Control
## The picture of a space: its drawing on a thick tile, over lines of speed.

const TILT := -0.2
const SPIKES := 30

var _icon := ""
var _color := Palette.CLOCK
## How far up the tile goes, when something hangs over the lower edge.
var lift := 0.0


static func create(icon: String, color: Color, height: float) -> Emblem:
	var emblem := Emblem.new()
	emblem._icon = icon
	emblem._color = color
	emblem.custom_minimum_size = Vector2(0, height)
	emblem.mouse_filter = MOUSE_FILTER_IGNORE
	emblem.texture_repeat = TEXTURE_REPEAT_ENABLED
	return emblem


func _draw() -> void:
	var frame := Kit.box(Rect2(Vector2.ZERO, size))
	draw_colored_polygon(frame, _color)
	Kit.halftone(self, frame, Color.WHITE, PackedFloat32Array([0.0, 0.0, 0.3, 0.3]), 6.0)
	var middle := size / 2.0
	for spike: int in SPIKES:
		var angle := TAU * spike / SPIKES + 0.05 * sin(spike * 4.7)
		var near := size.y * (0.62 + 0.26 * absf(sin(spike * 2.3)))
		var thick := 0.026 + 0.028 * absf(sin(spike * 3.7))
		var shape := PackedVector2Array([middle + Vector2.from_angle(angle) * near, middle + Vector2.from_angle(angle + thick) * size.x, middle + Vector2.from_angle(angle - thick) * size.x])
		for part: PackedVector2Array in Geometry2D.intersect_polygons(frame, shape):
			draw_colored_polygon(part, _color.darkened(0.68))
	_draw_tile(middle)
	Kit.edge(self, Kit.inside(frame, 1.5), Palette.INK, 3.0)


func _draw_tile(middle: Vector2) -> void:
	var side := size.y * 0.66
	var tile := Rect2(-side * 0.56, -side * 0.5, side * 1.12, side)
	draw_set_transform(middle - Vector2(0, size.y * 0.02 + lift), TILT)
	var body := Kit.box(tile)
	var foot := Kit.moved(body, Vector2(-side * 0.05, side * 0.13))
	# The side of the tile: everything between its two faces.
	draw_colored_polygon(Geometry2D.convex_hull(body + foot).slice(0, -1), _color.darkened(0.5))
	Kit.edge(self, Geometry2D.convex_hull(body + foot).slice(0, -1), Palette.INK, 3.0)
	draw_colored_polygon(body, _color.lightened(0.4))
	Kit.edge(self, body, Palette.INK, 3.0)
	Icons.draw(self, _icon, Rect2(-side * 0.36, -side * 0.36, side * 0.72, side * 0.72), Palette.INK, 2.6, Kit.CREAM)
	draw_set_transform(Vector2.ZERO)
