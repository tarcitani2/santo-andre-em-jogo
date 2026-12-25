class_name PlaceTag
extends Button
## The name of the place on the wall, on a black strip with a yellow line. A click goes to the
## next place.

const LETTERS: Font = preload("res://fonts/trilho_inclinado.tres")
const TALL := 54.0
const SIZE := 30

var _word := ""


func _init() -> void:
	theme_type_variation = &"BareButton"
	focus_mode = FOCUS_NONE
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	tooltip_text = "Ver outro lugar da cidade"


func write(text: String) -> void:
	_word = text.to_upper()
	var wide := LETTERS.get_string_size(_word, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE).x + 50.0
	# Grows to the left, always at the same distance of the corner.
	offset_left = offset_right - wide
	queue_redraw()


func _draw() -> void:
	var strip := PackedVector2Array([Vector2(14, 0), Vector2(size.x, 0), Vector2(size.x - 14, TALL), Vector2(0, TALL)])
	draw_colored_polygon(Transform2D(0.0, Vector2(4, 5)) * strip, Color(Palette.INK, 0.45))
	draw_colored_polygon(strip, Palette.INK)
	draw_line(Vector2(6, TALL - 7), Vector2(size.x - 16, TALL - 7), Palette.CLOCK, 3.0)
	draw_string(LETTERS, Vector2(25, 34), _word, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, Palette.CLOCK if is_hovered() else Palette.PAPER)
