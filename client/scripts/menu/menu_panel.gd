class_name MenuPanel
extends Control
## The black slab where the menu is written, torn on the right with a red edge. Shapes are in
## units of a window 720 tall and stretch with it.

const BAND := 24.0
const EDGE: Array[Vector2] = [Vector2(611, 0), Vector2(549, 156), Vector2(570, 164), Vector2(452, 489), Vector2(468, 502), Vector2(391, 720)]


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_to_group(Season.GROUP)


## The day changed.
func dress() -> void:
	queue_redraw()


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
	_dress_edge(edge)


## The band of the holiday runs along the torn edge, and so do the lights of Christmas.
func _dress_edge(edge: PackedVector2Array) -> void:
	var band := Season.piece("faixa")
	var lights := Season.lights()
	for index: int in range(edge.size() - 1, 0, -1):
		var from := edge[index]
		var way := edge[index - 1] - from
		if way.length() < 40.0:
			continue
		if not lights.is_empty():
			for is_behind: bool in [true, false]:
				FestiveLights.draw(self, from, edge[index - 1], lights, is_behind, index)
		if band != null:
			_lay(band, from, way)


func _lay(band: Texture2D, from: Vector2, way: Vector2) -> void:
	var step := band.get_width() * BAND / band.get_height()
	draw_set_transform(from, way.angle())
	var x := -4.0
	while x < way.length() + 4.0:
		var part := minf(1.0, (way.length() + 4.0 - x) / step)
		draw_texture_rect_region(band, Rect2(x, -4.0, step * part, BAND), Rect2(Vector2.ZERO, band.get_size() * Vector2(part, 1.0)))
		x += step
	draw_set_transform(Vector2.ZERO)
