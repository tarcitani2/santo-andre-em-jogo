class_name Balloon
extends Control
## A short line said by someone on the board. It follows the person and then disappears.

const TEXT: Font = preload("res://fonts/sinalizacao_negrito.tres")
const SECONDS := 3.0
const PADDING := Vector2(14, 9)
const FONT_SIZE := 18

var speaker := MatchData.NOBODY

var _text := ""
var _left := SECONDS


static func create(player: int, text: String) -> Balloon:
	var balloon := Balloon.new()
	balloon.speaker = player
	balloon._text = text
	balloon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	balloon.size = TEXT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE) + PADDING * 2.0
	return balloon


func _process(delta: float) -> void:
	_left -= delta
	modulate.a = clampf(_left * 4.0, 0.0, 1.0)
	if _left <= 0.0:
		queue_free()


## `tip` is the place on the screen where the tail points.
func follow(tip: Vector2, area: Rect2) -> void:
	position = (tip - Vector2(size.x * 0.4, size.y + 14.0)).clamp(area.position, area.end - size)


func _draw() -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = Palette.ENAMEL
	box.set_corner_radius_all(14)
	box.shadow_color = Color(Palette.ASPHALT, 0.3)
	box.shadow_size = 4
	draw_style_box(box, Rect2(Vector2.ZERO, size))
	draw_colored_polygon(PackedVector2Array([
		Vector2(size.x * 0.4 - 10, size.y - 2), Vector2(size.x * 0.4 + 10, size.y - 2), Vector2(size.x * 0.4 - 2, size.y + 13)]), Palette.ENAMEL)
	draw_string(TEXT, Vector2(PADDING.x, PADDING.y + TEXT.get_ascent(FONT_SIZE)), _text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Palette.ASPHALT)
