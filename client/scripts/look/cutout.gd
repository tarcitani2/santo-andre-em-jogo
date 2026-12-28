class_name Cutout
extends RefCounted
## Places a picture of somebody in an area, standing on its lower edge.

## In a small frame there is the whole face, some air around it and the beginning of the chest. The air
## over the hair, how much of the width the head takes when there is room to come closer, how much
## closer that may be, and the most that a head with a lot of hair or a hat may take.
const HEADROOM := 0.08
const HEAD_WIDE := 0.7
const CLOSER := 1.12
const HEAD_MOST := 0.88
## The clothes also go on a little under the picture, for when it leans.
const FOOT := 1.2
## Area, in pixels, of a piece that is not worth drawing.
const SLIVER := 0.1

static var _names: Dictionary[String, String] = {}


## `cover` fills the area and lets the sides or the chest out of it, never the head. Otherwise
## all of it shows. `room` is what has to fit, when that is more than this one picture.
static func place(picture: Texture2D, area: Rect2, cover := false, room := Vector2.ZERO) -> Rect2:
	var side := picture.get_size()
	var share := area.size / (side if room == Vector2.ZERO else room)
	var zoom := maxf(share.x, share.y) if cover else minf(share.x, share.y)
	var top := area.position.y if cover else area.end.y - side.y * zoom
	return Rect2(Vector2(area.get_center().x - side.x * zoom / 2.0, top), side * zoom)


## The head in the middle and the picture down to the foot of the area, with about the same size in every
## face. The sides of the picture may end inside the area: `draw_head` goes on with the shoulders there.
static func place_head(picture: Texture2D, area: Rect2) -> Rect2:
	var side := picture.get_size()
	var head: Vector2 = Heads.PLACES.get(_name_of(picture), Vector2(0.5, 0.8))
	var whole := area.size.y * (1.0 - HEADROOM) / side.y
	var wide := area.size.x / (side.x * head.y)
	var zoom := minf(clampf(wide * HEAD_WIDE, whole, whole * CLOSER), wide * HEAD_MOST)
	var box := side * zoom
	var top := area.position.y + maxf(area.size.y * HEADROOM, area.size.y - box.y)
	return Rect2(Vector2(area.get_center().x - box.x * head.x, top), box)


## As Heads calls it. Faces ask for it at every frame, so each answer is kept.
static func _name_of(picture: Texture2D) -> String:
	var path := picture.resource_path
	if not _names.has(path):
		_names[path] = "%s/%s" % [path.get_base_dir().get_file(), path.get_file().get_basename()]
	return _names[path]


## A head inside a frame of any shape, which is what cuts it, so both may lean. When the picture ends
## before the frame, its shoulders go on to the side of it. Whoever calls it has to keep the texture from
## repeating: beyond the picture there is its last column.
static func draw_head(on: CanvasItem, picture: Texture2D, frame: PackedVector2Array, area: Rect2, motion: Acting.Motion = null) -> void:
	var head := place_head(picture, area)
	var foot := Vector2(area.get_center().x, area.end.y)
	var move := Transform2D(0.0, foot)
	if motion != null:
		move = Transform2D(motion.lean, Vector2.ONE * motion.grow, 0.0, foot + motion.shift)
	# From shares of the picture to the frame.
	var there := move * Transform2D(0.0, head.size, 0.0, head.position - foot)
	var back := there.affine_inverse()
	var arms: Vector2 = Heads.SHOULDERS.get(_name_of(picture), Vector2.ONE)
	for part: Rect2 in [Rect2(0.0, 0.0, 1.0, FOOT), Rect2(-1.0, arms.x, 1.0, FOOT - arms.x), Rect2(1.0, arms.y, 1.0, FOOT - arms.y)]:
		# Without a shoulder there, or with the picture beyond the frame, there is nothing to go on with.
		if part.size.y <= FOOT - 0.99 or (part.position.x < 0.0 and head.position.x <= area.position.x - 4.0) or (part.position.x > 0.0 and head.end.x >= area.end.x + 4.0):
			continue
		for piece: PackedVector2Array in Geometry2D.intersect_polygons(there * Kit.box(part), frame):
			if not _is_sliver(piece):
				on.draw_colored_polygon(piece, Color.WHITE, back * piece, picture)


## A cut may leave a piece so thin that nobody sees it and the engine cannot fill it.
static func _is_sliver(piece: PackedVector2Array) -> bool:
	var twice := 0.0
	for index: int in piece.size():
		twice += piece[index].cross(piece[(index + 1) % piece.size()])
	return absf(twice) < SLIVER * 2.0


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
