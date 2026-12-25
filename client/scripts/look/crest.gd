class_name Crest
extends Control
## The crest of the city in white, in the middle of the screen. `level` fills it from the foot up,
## like a glass, over a faint copy of itself.

const PICTURE: Texture2D = preload("res://art/crest.png")
## Share of the height of the screen.
const TALL := 0.42
const FAINT := 0.16

var level := 1.0:
	set(value):
		level = value
		queue_redraw()
## 0 is not there and 1 is in place. It may go a little past 1 while it lands.
var presence := 1.0:
	set(value):
		presence = value
		queue_redraw()
## Moves it up, to leave room for words under it.
var lift := 0.0:
	set(value):
		lift = value
		queue_redraw()


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	resized.connect(queue_redraw)


func _draw() -> void:
	if presence <= 0.01:
		return
	var whole := PICTURE.get_size()
	var side := whole * size.y * TALL / whole.y * lerpf(0.55, 1.0, presence)
	var area := Rect2((size - side) / 2.0 - Vector2(0, lift), side)
	var opacity := clampf(presence, 0.0, 1.0)
	if level < 1.0:
		draw_texture_rect(PICTURE, area, false, Color(1, 1, 1, FAINT * opacity))
	var full := clampf(level, 0.0, 1.0)
	draw_texture_rect_region(PICTURE, Rect2(area.position + Vector2(0, side.y * (1.0 - full)), Vector2(side.x, side.y * full)),
		Rect2(0, whole.y * (1.0 - full), whole.x, whole.y * full), Color(1, 1, 1, opacity))
