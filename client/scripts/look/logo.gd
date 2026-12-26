class_name Logo
extends Control
## The crest of the city in white, as large as fits here without losing the proportion. To change
## it, change the picture: art/crest.png, with a transparent ground.

const PICTURE: Texture2D = preload("res://art/crest.png")
const PLATE_MARGIN := 0.08
## The arrangement of the holiday goes behind, and this is where the crest is in it.
const DRESS := "brasao"
const DRESS_SIZE := Vector2(480, 252)
const DRESS_AT := Vector2(240, 123)
const DRESS_TALL := 222.0
## One side of the crest, in shares of the picture, from the top to the foot: the black ground of it.
const SIDE: Array[Vector2] = [
	Vector2(0.26, 0.012), Vector2(0.27, 0.05), Vector2(0.01, 0.09), Vector2(0.1, 0.2), Vector2(0.12, 0.28), Vector2(0.09, 0.32), Vector2(0.11, 0.36),
	Vector2(0.11, 0.87), Vector2(0.18, 0.935), Vector2(0.43, 0.946), Vector2(0.5, 0.99)]

## The black the crest was drawn on, for where the ground is not dark already.
var has_plate := false
## Wears the holiday of the day.
@export var is_dressed := false


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_to_group(Season.GROUP)
	resized.connect(queue_redraw)


func _draw() -> void:
	var area := Rect2(Vector2.ZERO, size)
	if has_plate:
		var side := minf(size.x, size.y)
		area = Rect2((size - Vector2(side, side)) / 2.0, Vector2(side, side))
		draw_rect(area, Color.BLACK)
		draw_rect(area.grow(-2.0), Palette.PAPER, false, 4.0)
		area = area.grow(-side * PLATE_MARGIN)
	if is_dressed:
		_dress(fit(area))
	draw_texture_rect(PICTURE, fit(area), false)


## The day changed.
func dress() -> void:
	queue_redraw()


func _dress(crest: Rect2) -> void:
	var picture := Season.piece(DRESS)
	if picture == null:
		return
	var share := crest.size.y / DRESS_TALL
	draw_texture_rect(picture, Rect2(crest.get_center() - DRESS_AT * share, DRESS_SIZE * share), false)
	var ground := PackedVector2Array()
	for point: Vector2 in SIDE:
		ground.append(crest.position + point * crest.size)
	for index: int in range(SIDE.size() - 2, -1, -1):
		ground.append(crest.position + Vector2(1.0 - SIDE[index].x, SIDE[index].y) * crest.size)
	draw_colored_polygon(ground, Palette.INK)
	draw_polyline(ground + PackedVector2Array([ground[0], ground[1]]), Palette.INK, 9.0 * share, true)


static func fit(area: Rect2) -> Rect2:
	var side := PICTURE.get_size()
	side *= minf(area.size.x / side.x, area.size.y / side.y)
	return Rect2(area.get_center() - side / 2.0, side)
