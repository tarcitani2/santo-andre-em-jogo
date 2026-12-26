class_name Bubble
extends Control
## A speech balloon. The tail points down to the left, to whoever is speaking.

const LETTERS := 32

## The tail goes to somebody on the right.
var is_mirrored := false

var _words := PackedStringArray()


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


## Breaks the text in lines of about the same length, as a letterer would.
func say(text: String) -> void:
	var all := text.to_upper().split(" ")
	var count := 1 if text.length() <= 9 else (2 if text.length() <= 22 else 3)
	var goal := float(text.length()) / count
	_words = PackedStringArray([""])
	for word: String in all:
		var line := _words[-1]
		if not line.is_empty() and _words.size() < count and line.length() + word.length() / 2.0 > goal:
			_words.append(word)
		else:
			_words[-1] = word if line.is_empty() else line + " " + word
	queue_redraw()


func _draw() -> void:
	var points := PackedVector2Array()
	for step: int in 48:
		var way := Vector2.from_angle(TAU * step / 48.0)
		points.append(size / 2.0 + Vector2(signf(way.x) * pow(absf(way.x), 0.75), signf(way.y) * pow(absf(way.y), 0.75)) * size / 2.0)
		if step == 17:
			points.append(Vector2(-size.x * 0.02, size.y * 1.32))
	if is_mirrored:
		points = Transform2D(Vector2(-1, 0), Vector2(0, 1), Vector2(size.x, 0)) * points
	draw_colored_polygon(Kit.moved(points, Vector2(5, 7)), Color(Palette.INK, 0.85))
	draw_colored_polygon(points, Kit.CREAM)
	Kit.edge(self, points, Palette.INK, 5.0)
	var letters := LETTERS
	for line: String in _words:
		letters = Kit.fit(Kit.LETTERS, line, letters, size.x - 44.0)
	letters = mini(letters, int((size.y - 26.0) / _words.size()))
	draw_set_transform(size / 2.0, -0.06)
	for index: int in _words.size():
		var y := (index - (_words.size() - 1) / 2.0) * letters * 1.02 + letters * 0.36
		draw_string(Kit.LETTERS, Vector2(-size.x / 2.0, y), _words[index], HORIZONTAL_ALIGNMENT_CENTER, size.x, letters, Palette.INK)
	draw_set_transform(Vector2.ZERO)
