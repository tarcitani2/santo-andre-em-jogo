class_name VerbKey
extends Button
## A line of the first menu: large letters on a slab of ink that grows towards the city.

const LETTERS: Font = preload("res://fonts/trilho_inclinado.tres")
const HEIGHT := 50.0

var word := ""
## Stays lit while what it opened is on the screen.
var is_open := false

var _reach := 0.0


static func create(text_: String, action: Callable) -> VerbKey:
	var key := VerbKey.new()
	key.word = text_
	key.theme_type_variation = &"BareButton"
	key.custom_minimum_size = Vector2(330, HEIGHT)
	key.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	key.pressed.connect(action)
	return key


func _process(delta: float) -> void:
	var goal := 1.0 if is_hovered() or has_focus() or is_open else 0.0
	if not is_equal_approx(_reach, goal):
		_reach = goal if Preferences.calm else move_toward(_reach, goal, delta * 9.0)
		queue_redraw()


func _draw() -> void:
	var letters := 32
	var width := LETTERS.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x
	var end := 30.0 + width + 30.0 + 26.0 * _reach
	var tall := size.y - 7.0
	var slab := PackedVector2Array([Vector2(0, 0), Vector2(end + 14, 0), Vector2(end, tall), Vector2(0, tall)])
	draw_colored_polygon(Transform2D(0.0, Vector2(0, 5)) * slab, Color(Palette.INK, 0.55))
	draw_colored_polygon(slab, Palette.INK.lerp(Palette.CLOCK, _reach))
	draw_string(LETTERS, Vector2(30.0 + 14.0 * _reach, tall * 0.5 + letters * 0.35), word, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, Palette.PAPER.lerp(Palette.INK, _reach))
