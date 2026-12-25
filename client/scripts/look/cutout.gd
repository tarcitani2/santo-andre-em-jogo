class_name Cutout
extends RefCounted
## Places a picture of somebody in an area, standing on its lower edge.


## `cover` fills the area and lets the sides or the chest out of it, never the head. Otherwise
## all of it shows. `room` is what has to fit, when that is more than this one picture.
static func place(picture: Texture2D, area: Rect2, cover := false, room := Vector2.ZERO) -> Rect2:
	var side := picture.get_size()
	var share := area.size / (side if room == Vector2.ZERO else room)
	var zoom := maxf(share.x, share.y) if cover else minf(share.x, share.y)
	var top := area.position.y if cover else area.end.y - side.y * zoom
	return Rect2(Vector2(area.get_center().x - side.x * zoom / 2.0, top), side * zoom)


## Draws it leaning and growing from the point where it stands. `trim` cuts the lower right
## corner in a slant, in shares of the picture.
static func draw(on: CanvasItem, picture: Texture2D, area: Rect2, motion: Acting.Motion = null, tint := Color.WHITE, trim := Vector2.ZERO) -> void:
	var foot := Vector2(area.get_center().x, area.end.y)
	if motion != null:
		on.draw_set_transform(foot + motion.shift, motion.lean, Vector2.ONE * motion.grow)
	else:
		on.draw_set_transform(foot)
	if trim == Vector2.ZERO:
		on.draw_texture_rect(picture, Rect2(area.position - foot, area.size), false, tint)
	else:
		var corners: PackedVector2Array = [Vector2.ZERO, Vector2.RIGHT, Vector2(1.0, 1.0 - trim.y), Vector2(1.0 - trim.x, 1.0), Vector2.DOWN]
		on.draw_colored_polygon(Transform2D(0.0, area.size, 0.0, area.position - foot) * corners, tint, corners, picture)
	on.draw_set_transform(Vector2.ZERO)


## The same shards, cut by a frame of any shape.
static func burst_in(on: CanvasItem, frame: PackedVector2Array, area: Rect2, color: Color) -> void:
	on.draw_colored_polygon(frame, color)
	for shard: PackedVector2Array in _shards(area, 0.0):
		for part: PackedVector2Array in Geometry2D.intersect_polygons(shard, frame):
			on.draw_colored_polygon(part, color.darkened(0.24))


## Shards of a colour that open behind somebody, as torn paper.
static func burst(on: CanvasItem, area: Rect2, color: Color, turn := 0.0) -> void:
	on.draw_rect(area, color)
	for shard: PackedVector2Array in _shards(area, turn):
		on.draw_colored_polygon(shard, color.darkened(0.24))


static func _shards(area: Rect2, turn: float) -> Array[PackedVector2Array]:
	var shards: Array[PackedVector2Array] = []
	var middle := area.position + area.size * Vector2(0.5, 0.62)
	var reach := area.size.length()
	for ray: int in 9:
		var angle := TAU * ray / 9.0 + turn + 0.12 * sin(ray * 5.3)
		var wide := 0.12 + 0.09 * absf(sin(ray * 3.1))
		shards.append(PackedVector2Array([
			middle + Vector2.from_angle(angle) * reach * 0.1, middle + Vector2.from_angle(angle - wide) * reach,
			middle + Vector2.from_angle(angle + wide * 0.4) * reach]))
	return shards
