class_name Logo
extends Control
## The name of the game, as large as fits here without losing the proportion. To change it, change
## the picture: art/logo.png, with a transparent ground.

const PICTURE: Texture2D = preload("res://art/logo.png")


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	resized.connect(queue_redraw)


func _draw() -> void:
	draw_texture_rect(PICTURE, fit(Rect2(Vector2.ZERO, size)), false)


static func fit(area: Rect2) -> Rect2:
	var side := PICTURE.get_size()
	side *= minf(area.size.x / side.x, area.size.y / side.y)
	return Rect2(area.get_center() - side / 2.0, side)
