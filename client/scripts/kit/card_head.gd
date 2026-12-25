class_name CardHead
extends Control
## The title of a sheet: a leaning strip of colour, with a face or a drawing on the left.

const TALL := 40.0
const LETTERS := 23

var _word := ""
var _color := Palette.CLOCK
var _icon := ""
var _start := 14.0


static func create(title: String, color: Color, icon := "", character := -1) -> CardHead:
	var strip := CardHead.new()
	strip._word = title.to_upper()
	strip._color = color
	strip._icon = icon
	strip.custom_minimum_size.y = TALL + 4.0
	strip.mouse_filter = MOUSE_FILTER_IGNORE
	if Cast.is_valid(character):
		var face := Portrait.create(character, Vector2(46, TALL))
		face.slant = 8.0
		face.size = face.custom_minimum_size
		strip.add_child(face)
		strip._start = 58.0
	elif not icon.is_empty():
		strip._start = 50.0
	return strip


func _draw() -> void:
	Kit.plate(self, Kit.slab(Rect2(0, 0, size.x - 4.0, TALL), 8.0), _color, 3.0, Vector2(3, 4))
	var ink := Kit.CREAM if _color.get_luminance() < 0.3 else Palette.INK
	if not _icon.is_empty():
		Icons.draw_solid(self, _icon, Rect2(16, 7, 26, 26), ink, _color)
	var room := size.x - _start - 20.0
	var letters := Kit.fit(Kit.UPRIGHT, _word, LETTERS, room)
	draw_string(Kit.UPRIGHT, Vector2(_start, TALL * 0.5 + letters * 0.36), _word, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, ink)
