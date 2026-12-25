class_name Kit
extends RefCounted
## Shapes shared by the pieces in this folder. Every frame, key and label is a pile of flat
## polygons, one inside the other, with an ink line between them.

const LETTERS: Font = preload("res://fonts/trilho_inclinado.tres")
const UPRIGHT: Font = preload("res://fonts/trilho.ttf")
const STRONG: Font = preload("res://fonts/sinalizacao_negrito.tres")
const TEXT: Font = preload("res://fonts/sinalizacao.tres")
const CREAM := Color("fff6e4")
const GOLD_LIGHT := Color("ffd35c")
const GOLD_DARK := Color("c98512")
const DOT_TILE := 22

static var _dots: Texture2D


## A slab leaning to the right by `slant`.
static func slab(area: Rect2, slant: float) -> PackedVector2Array:
	return PackedVector2Array([
		area.position + Vector2(slant, 0), area.position + Vector2(area.size.x, 0),
		area.end - Vector2(slant, 0), area.position + Vector2(0, area.size.y)])


static func box(area: Rect2) -> PackedVector2Array:
	return slab(area, 0.0)


## A piece of card: a hard shadow, the colour and a line of ink around it.
static func plate(on: CanvasItem, shape: PackedVector2Array, ground: Color, line := 3.0, shadow := Vector2(5, 6)) -> void:
	on.draw_colored_polygon(moved(shape, shadow), Palette.INK)
	on.draw_colored_polygon(shape, ground)
	edge(on, shape, Palette.INK, line)


static func moved(shape: PackedVector2Array, by: Vector2) -> PackedVector2Array:
	return Transform2D(0.0, by) * shape


## The shape shrunk by `inset` on every side.
static func inside(shape: PackedVector2Array, inset: float) -> PackedVector2Array:
	if inset <= 0.0:
		return shape
	var smaller := Geometry2D.offset_polygon(shape, -inset, Geometry2D.JOIN_MITER)
	return smaller[0] if not smaller.is_empty() else shape


## Paints the shape once for each layer, `[colour, inset]`, from the outside in.
static func layers(on: CanvasItem, shape: PackedVector2Array, pile: Array) -> void:
	for layer: Array in pile:
		on.draw_colored_polygon(inside(shape, layer[1]), layer[0])


static func edge(on: CanvasItem, shape: PackedVector2Array, color: Color, width: float) -> void:
	on.draw_polyline(shape + PackedVector2Array([shape[0], shape[1]]), color, width, true)


## Three strokes that say "look here", opening toward `angle`.
static func sparks(on: CanvasItem, at: Vector2, angle: float, long := 34.0) -> void:
	for stroke: int in 3:
		var way := Vector2.from_angle(angle + (stroke - 1) * 0.52)
		var side := way.orthogonal() * long * 0.16
		var near := at + way * long * 0.45
		var far := at + way * long * (1.45 if stroke == 1 else 1.25)
		var shape := PackedVector2Array([near, far + side, far - side])
		on.draw_colored_polygon(shape, Palette.CLOCK)
		edge(on, shape, Palette.INK, 3.0)


## Halftone to repeat over a shape: white dots on nothing, in two rows out of step.
static func dots() -> Texture2D:
	if _dots == null:
		var tile := Image.create_empty(DOT_TILE, DOT_TILE, false, Image.FORMAT_RGBA8)
		for y: int in DOT_TILE:
			for x: int in DOT_TILE:
				var near := INF
				for middle: Vector2 in [Vector2(0.25, 0.25), Vector2(0.75, 0.75)]:
					near = minf(near, (Vector2(x + 0.5, y + 0.5) - middle * DOT_TILE).length())
				tile.set_pixel(x, y, Color(1, 1, 1, clampf(4.6 - near, 0.0, 1.0)))
		_dots = ImageTexture.create_from_image(tile)
	return _dots


## Covers a shape with dots, as strong at each corner as `strength` says.
static func halftone(on: CanvasItem, shape: PackedVector2Array, color: Color, strength: PackedFloat32Array, pitch := 11.0) -> void:
	var places := PackedVector2Array()
	var tints := PackedColorArray()
	for index: int in shape.size():
		places.append(shape[index] / (pitch * 2.0))
		tints.append(Color(color, strength[index]))
	on.draw_polygon(shape, tints, places, dots())


## Room that a line of text takes.
static func wide(font: Font, text: String, letters: int) -> float:
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x


## The largest letters, up to `letters`, that fit in `room`.
static func fit(font: Font, text: String, letters: int, room: float) -> int:
	while letters > 10 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x > room:
		letters -= 1
	return letters
