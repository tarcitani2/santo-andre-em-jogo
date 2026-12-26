class_name DevNote
extends MarginContainer
## A letter of who makes the game: ruled paper held by two pieces of tape, signed at the foot.

const PAPER := Color("fffdf2")
const RULE := Color("9cc4dd")
const LINE := 27.0
const TAPE := Color(0.96, 0.83, 0.5, 0.82)

var _signature := ""


static func create(text: String, signature: String) -> DevNote:
	var note := DevNote.new()
	note._signature = signature
	for side: Array in [[&"margin_left", 58], [&"margin_right", 26], [&"margin_top", 46], [&"margin_bottom", 48]]:
		note.add_theme_constant_override(side[0], side[1])
	note.size_flags_horizontal = SIZE_EXPAND_FILL
	note.mouse_filter = MOUSE_FILTER_IGNORE
	var label := CardBox.words(note, text)
	# Every line of the letter sits on a line of the paper.
	label.add_theme_font_size_override(&"font_size", 17)
	label.add_theme_constant_override(&"line_spacing", int(LINE - label.get_theme_font(&"font").get_height(17)))
	return note


func _draw() -> void:
	var sheet := PackedVector2Array([Vector2(6, 12), Vector2(size.x - 10, 8), Vector2(size.x - 6, size.y - 10), Vector2(4, size.y - 6)])
	draw_colored_polygon(Kit.moved(sheet, Vector2(4, 5)), Color(Palette.INK, 0.35))
	draw_colored_polygon(sheet, PAPER)
	var y := 46.0 + LINE - 5.0
	while y < size.y - 44.0:
		draw_line(Vector2(14, y), Vector2(size.x - 18, y), Color(RULE, 0.55), 1.5)
		y += LINE
	draw_line(Vector2(46, 12), Vector2(45, size.y - 8), Color(Palette.STRIKE, 0.55), 2.0)
	Kit.edge(self, sheet, Palette.INK, 2.5)
	draw_string(Kit.LETTERS, Vector2(58, 38), "RECADO DOS DESENVOLVEDORES", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Palette.STRIKE)
	draw_string(Kit.LETTERS, Vector2(58, size.y - 21), _signature, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 96.0, 24, Palette.INK)
	for tape: Array in [[Vector2(70, 9), -0.12], [Vector2(size.x - 78, 8), 0.1]]:
		draw_set_transform(tape[0], tape[1])
		draw_rect(Rect2(-42, -10, 84, 20), TAPE)
	draw_set_transform(Vector2.ZERO)
