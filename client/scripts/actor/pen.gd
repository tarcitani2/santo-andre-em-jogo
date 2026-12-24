class_name Pen
extends RefCounted
## Draws like a comic artist: a flat colour inside a thick line of ink.

var canvas: CanvasItem
var line := 8.0
## Applied to every point, so a piece can stretch while its line keeps the same weight.
var frame := Transform2D.IDENTITY


func _init(on: CanvasItem, weight: float) -> void:
	canvas = on
	line = weight


## Straight cuts.
func cut(points: Array[Vector2], fill: Color, weight := 1.0) -> void:
	_fill(PackedVector2Array(points), fill, weight)


## Soft closed shape through the points.
func blob(points: Array[Vector2], fill: Color, weight := 1.0) -> void:
	_fill(_smooth(points, true), fill, weight)


func oval(center: Vector2, half: Vector2, fill: Color, weight := 1.0, sides := 26) -> void:
	var points := PackedVector2Array()
	for index: int in sides:
		points.append(center + Vector2.from_angle(TAU * index / sides) * half)
	_fill(points, fill, weight)


## An open stroke with round ends.
func stroke(points: Array[Vector2], color: Color, weight := 1.0, soft := true) -> void:
	var path := frame * (_smooth(points, false) if soft and points.size() > 2 else PackedVector2Array(points))
	canvas.draw_polyline(path, color, line * weight, true)
	for tip: Vector2 in [path[0], path[-1]]:
		canvas.draw_circle(tip, line * weight * 0.5, color, true, -1.0, true)


func _fill(points: PackedVector2Array, fill: Color, weight: float) -> void:
	var shape := frame * points
	if weight > 0.0:
		for outer: PackedVector2Array in Geometry2D.offset_polygon(shape, line * weight * 0.5, Geometry2D.JOIN_ROUND):
			_solid(outer, Palette.INK)
		# The line grows both ways, so the colour starts a little inside.
		for inner: PackedVector2Array in Geometry2D.offset_polygon(shape, -line * weight * 0.5, Geometry2D.JOIN_ROUND):
			_solid(inner, fill)
	else:
		_solid(shape, fill)


func _solid(shape: PackedVector2Array, color: Color) -> void:
	if shape.size() < 3 or Geometry2D.triangulate_polygon(shape).is_empty():
		return
	canvas.draw_colored_polygon(shape, color)
	canvas.draw_polyline(shape + PackedVector2Array([shape[0]]), color, 1.2, true)


func _smooth(points: Array[Vector2], closed: bool) -> PackedVector2Array:
	var result := PackedVector2Array()
	var count := points.size()
	var spans := count if closed else count - 1
	for index: int in spans:
		var before := points[posmod(index - 1, count)] if closed or index > 0 else points[0]
		var from := points[index]
		var to := points[(index + 1) % count]
		var after := points[(index + 2) % count] if closed or index + 2 < count else to
		for step: int in 6:
			result.append(from.cubic_interpolate(to, before, after, step / 6.0))
	if not closed:
		result.append(points[-1])
	return result
