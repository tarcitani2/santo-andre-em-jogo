class_name Slip
extends Control
## A short message on a strip of card. It knows how much room it needs: one line when alone, up
## to three when it has to share the row.

enum Tone { PLAIN, GRAVE }

const LETTERS := 17
const TIGHT := 14
const PAD := 17.0
const TALL := 40.0
## Widest a slip may be next to something else, and by itself.
const SHARED := 200.0
const ALONE := 700.0

var _text := ""
var _tone := Tone.PLAIN
var _letters := LETTERS


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	size_flags_vertical = SIZE_SHRINK_CENTER


func say(text: String, tone: Tone, is_alone: bool) -> void:
	visible = not text.is_empty()
	var is_new := text != _text and visible
	_text = text
	_tone = tone
	var most := (ALONE if is_alone else SHARED) - PAD * 2.0
	_letters = LETTERS if is_alone or Kit.wide(Kit.STRONG, text, LETTERS) <= most else TIGHT
	var room := minf(Kit.wide(Kit.STRONG, text, _letters) + 2.0, most)
	var tall := Kit.STRONG.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, room, _letters).y
	custom_minimum_size = Vector2(room + PAD * 2.0, maxf(TALL, tall + 14.0))
	queue_redraw()
	if is_new and tone == Tone.GRAVE and not Preferences.calm and is_inside_tree():
		pivot_offset = custom_minimum_size / 2.0
		scale = Vector2.ONE * 1.18
		create_tween().tween_property(self, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _draw() -> void:
	var is_grave := _tone == Tone.GRAVE
	Kit.plate(self, Kit.slab(Rect2(Vector2.ZERO, size), 9.0), Palette.STRIKE if is_grave else Kit.CREAM, 2.5, Vector2(4, 5))
	var room := size.x - PAD * 2.0
	var tall := Kit.STRONG.get_multiline_string_size(_text, HORIZONTAL_ALIGNMENT_CENTER, room, _letters).y
	var top := (size.y - tall) / 2.0 + Kit.STRONG.get_ascent(_letters)
	draw_multiline_string(Kit.STRONG, Vector2(PAD, top), _text, HORIZONTAL_ALIGNMENT_CENTER, room, _letters, 3, Kit.CREAM if is_grave else Palette.INK)
