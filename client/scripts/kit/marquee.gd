class_name Marquee
extends Control
## The name of a star: a red slab going uphill between two cream corners, gilded letters and the
## nickname on a strip over its foot. `strip_in` goes from 0, still behind, to 1.

const LEAN := -0.122
const TALL := 92.0
const LETTERS := 62

var strip_in := 1.0:
	set(value):
		strip_in = value
		_strip.position.x = -70.0 * (1.0 - value)

var _name := ""
var _tag := ""
var _slab := Control.new()
var _gilded := Control.new()
var _strip := Control.new()


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	rotation = LEAN
	var gold := ShaderMaterial.new()
	gold.shader = preload("res://shaders/gilded.gdshader")
	gold.set_shader_parameter(&"from_y", TALL * 0.42)
	gold.set_shader_parameter(&"to_y", TALL * 0.72)
	_gilded.material = gold
	for part: Control in [_slab, _strip]:
		part.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(part)
	_gilded.mouse_filter = MOUSE_FILTER_IGNORE
	_slab.add_child(_gilded)
	_slab.draw.connect(_draw_slab)
	_gilded.draw.connect(_draw_letters)
	_strip.draw.connect(_draw_strip)
	# Without a size they would vanish as soon as their corner left the stage.
	resized.connect(func() -> void:
		for part: Control in [_slab, _gilded, _strip]:
			part.size = size)


func write(title: String, tag: String) -> void:
	_name = title.to_upper()
	_tag = tag.to_upper()
	for part: Control in [_slab, _gilded, _strip]:
		part.queue_redraw()


func _letters() -> int:
	return Kit.fit(Kit.LETTERS, _name, LETTERS, size.x - 74.0)


func _draw_slab() -> void:
	var slab := Kit.slab(Rect2(0, 0, size.x, TALL), 20.0)
	for corner: PackedVector2Array in [
			PackedVector2Array([Vector2(6, -14), Vector2(126, -14), Vector2(122, 0), Vector2(18, 0), Vector2(0, 76), Vector2(-16, 76)]),
			PackedVector2Array([Vector2(size.x + 8, 24), Vector2(size.x + 22, 24), Vector2(size.x + 2, TALL + 16), Vector2(size.x - 124, TALL + 16), Vector2(size.x - 120, TALL), Vector2(size.x - 12, TALL)])]:
		_slab.draw_colored_polygon(Kit.moved(corner, Vector2(3, 4)), Color(Palette.INK, 0.5))
		_slab.draw_colored_polygon(corner, Palette.PAPER)
	_slab.draw_colored_polygon(Kit.moved(slab, Vector2(5, 7)), Color(Palette.INK, 0.55))
	_slab.draw_colored_polygon(slab, Color("b3161f"))
	var letters := _letters()
	var at := Vector2(0, TALL * 0.5 + letters * 0.35)
	for step: int in [6, 4, 2]:
		_slab.draw_string_outline(Kit.LETTERS, at + Vector2(step * 0.7, step), _name, HORIZONTAL_ALIGNMENT_CENTER, size.x, letters, 14, Palette.INK)
	_slab.draw_string_outline(Kit.LETTERS, at, _name, HORIZONTAL_ALIGNMENT_CENTER, size.x, letters, 14, Palette.INK)


func _draw_letters() -> void:
	var letters := _letters()
	_gilded.draw_string(Kit.LETTERS, Vector2(0, TALL * 0.5 + letters * 0.35), _name, HORIZONTAL_ALIGNMENT_CENTER, size.x, letters)


func _draw_strip() -> void:
	var letters := Kit.fit(Kit.LETTERS, _tag, 31, size.x - 90.0)
	var wide := Kit.LETTERS.get_string_size(_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x + 62.0
	var left := (size.x - wide) / 2.0 + 14.0
	var strip := Kit.slab(Rect2(left, TALL - 4.0, wide, 48), 11.0)
	_strip.draw_colored_polygon(Kit.moved(strip, Vector2(4, 6)), Color(Palette.INK, 0.5))
	_strip.draw_colored_polygon(strip, Kit.CREAM)
	_strip.draw_string(Kit.LETTERS, Vector2(left, TALL + 21.0 + letters * 0.36), _tag, HORIZONTAL_ALIGNMENT_CENTER, wide, letters, Palette.INK)
