class_name Logo
extends Control
## The crest of the city in white, as large as fits here without losing the proportion. To change
## it, change the picture: art/crest.png, with a transparent ground.

const PICTURE: Texture2D = preload("res://art/crest.png")
const PLATE_MARGIN := 0.08

## The black the crest was drawn on, for where the ground is not dark already.
var has_plate := false


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	resized.connect(queue_redraw)


func _draw() -> void:
	var area := Rect2(Vector2.ZERO, size)
	if has_plate:
		var side := minf(size.x, size.y)
		area = Rect2((size - Vector2(side, side)) / 2.0, Vector2(side, side))
		draw_rect(area, Color.BLACK)
		draw_rect(area.grow(-2.0), Palette.PAPER, false, 4.0)
		area = area.grow(-side * PLATE_MARGIN)
	draw_texture_rect(PICTURE, fit(area), false)


static func fit(area: Rect2) -> Rect2:
	var side := PICTURE.get_size()
	side *= minf(area.size.x / side.x, area.size.y / side.y)
	return Rect2(area.get_center() - side / 2.0, side)
