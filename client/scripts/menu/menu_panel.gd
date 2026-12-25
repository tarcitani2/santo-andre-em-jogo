class_name MenuPanel
extends Control
## The black slab where the menu is written, torn on the right with a red edge. Shapes are in
## units of a window 720 tall and stretch with it.

const EDGE: Array[Vector2] = [Vector2(611, 0), Vector2(549, 156), Vector2(570, 164), Vector2(452, 489), Vector2(468, 502), Vector2(391, 720)]


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


## Where the slab ends at this height.
static func edge_at(y: float) -> float:
	for index: int in EDGE.size() - 1:
		if y <= EDGE[index + 1].y:
			return lerpf(EDGE[index].x, EDGE[index + 1].x, inverse_lerp(EDGE[index].y, EDGE[index + 1].y, y))
	return EDGE[-1].x


func _draw() -> void:
	var stretch := size.y / 720.0
	var edge := PackedVector2Array()
	for point: Vector2 in EDGE:
		edge.append(Vector2(point.x, point.y * stretch))
	var slab := PackedVector2Array([Vector2.ZERO]) + edge + PackedVector2Array([Vector2(0, size.y)])
	draw_colored_polygon(Transform2D(0.0, Vector2(12, 0)) * slab, Color(Palette.INK, 0.35))
	draw_colored_polygon(slab, Palette.INK)
	draw_polyline(PackedVector2Array([edge[0] + Vector2(4, -10)]) + edge + PackedVector2Array([edge[-1] + Vector2(-4, 10)]), Palette.STRIKE, 6.0, true)
