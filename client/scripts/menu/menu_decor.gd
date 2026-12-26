class_name MenuDecor
extends Control
## The city of the first screen on a holiday: something in the air, something hanging from above, the
## things of the day in the corner and its greeting. All of it over the picture and behind the slab
## and the windows. The crest, the keys and the torn edge dress themselves.

const STICKER := preload("res://shaders/sticker.gdshader")
const LETTERS: Font = preload("res://fonts/trilho_inclinado.tres")
## Middle of each thing from the lower right corner, how tall and how turned; the last is in front.
const PLACES: Dictionary[String, Array] = {
	"a": [Vector2(-300, -96), 150.0, -0.1],
	"b": [Vector2(-62, -84), 128.0, 0.1],
	"canto": [Vector2(-186, -132), 232.0, 0.0],
}
const GREETING_TOP := 84.0
const GREETING_TALL := 40.0
const GREETING_SIZE := 23
const YEAR_AT := Vector2(672, 72)
const YEAR_TALL := 106.0
const YEAR_GAP := 68.0

## A notice at the foot of the screen needs the place of the things.
var gives_way := false:
	set(value):
		gives_way = value
		_things.visible = not value

var _sky := SeasonSky.new()
var _hanging: Array[SeasonPieces] = [SeasonPieces.new(true, false), SeasonPieces.new(false, false)]
var _things := Control.new()
var _greeting := Control.new()


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_FULL_RECT)
	add_child(_sky)
	for layer: SeasonPieces in _hanging:
		add_child(layer)
	_things.mouse_filter = MOUSE_FILTER_IGNORE
	_things.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_things.set_anchors_preset(PRESET_FULL_RECT)
	var paint := ShaderMaterial.new()
	paint.shader = STICKER
	_things.material = paint
	_things.draw.connect(_draw_things)
	add_child(_things)
	_greeting.mouse_filter = MOUSE_FILTER_IGNORE
	_greeting.set_anchors_preset(PRESET_FULL_RECT)
	_greeting.draw.connect(_draw_greeting)
	add_child(_greeting)
	add_to_group(Season.GROUP)
	resized.connect(dress)


## The day or the size changed.
func dress() -> void:
	_greeting.queue_redraw()
	_sky.queue_redraw()
	_things.queue_redraw()
	for layer: SeasonPieces in _hanging:
		layer.queue_redraw()


func _draw_greeting() -> void:
	var text: String = SeasonText.GREETINGS.get(Season.shown(), "")
	if text.is_empty():
		return
	text = text.to_upper()
	var wide := LETTERS.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, GREETING_SIZE).x + 40.0
	var at := Vector2(size.x - 18.0 - wide, GREETING_TOP)
	var strip := Transform2D(0.0, at) * PackedVector2Array([Vector2(10, 0), Vector2(wide, 0), Vector2(wide - 10, GREETING_TALL), Vector2(0, GREETING_TALL)])
	_greeting.draw_colored_polygon(Transform2D(0.0, Vector2(4, 5)) * strip, Color(Palette.INK, 0.45))
	_greeting.draw_colored_polygon(strip, Palette.CLOCK)
	_greeting.draw_string(LETTERS, at + Vector2(20, 28), text, HORIZONTAL_ALIGNMENT_LEFT, -1, GREETING_SIZE, Palette.INK)


func _draw_things() -> void:
	(_things.material as ShaderMaterial).set_shader_parameter(&"radius", 4.5 * get_viewport().get_stretch_transform().get_scale().x)
	for name: String in PLACES:
		_put(Season.piece(name), size + (PLACES[name][0] as Vector2), PLACES[name][1], PLACES[name][2])
	if Season.shown() == Season.NEW_YEAR:
		var numbers := str(Season.new_year(Time.get_date_dict_from_system()))
		for index: int in numbers.length():
			_put(Season.piece("n" + numbers[index]), YEAR_AT + Vector2(index * YEAR_GAP, 7.0 * sin(index * 2.1)), YEAR_TALL, 0.08 * sin(index * 2.9 + 1.0))


## With air around it, for the white line of a sticker.
func _put(picture: Texture2D, at: Vector2, tall: float, angle: float) -> void:
	if picture == null:
		return
	var box := picture.get_size() * tall / picture.get_height()
	_things.draw_set_transform(at, angle)
	_things.draw_texture_rect(picture, Rect2(box / -2.0, box), false)
	_things.draw_set_transform(Vector2.ZERO)
