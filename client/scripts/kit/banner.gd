class_name Banner
extends Control
## The title of a frame: a red strip going uphill, large cream letters, a drawing on the left and
## sparks on the right.

const LEAN := -0.085
const TALL := 74.0
const LETTERS := 50
const EMBLEM := 96.0

var _word := ""
var _emblem := &""


static func create(title: String, emblem: StringName) -> Banner:
	var banner := Banner.new()
	banner._word = title.to_upper()
	banner._emblem = emblem
	banner.mouse_filter = MOUSE_FILTER_IGNORE
	banner.size = Vector2(EMBLEM + Kit.LETTERS.get_string_size(banner._word, HORIZONTAL_ALIGNMENT_LEFT, -1, LETTERS).x + 58.0, TALL)
	return banner


func _draw() -> void:
	draw_set_transform(Vector2(0, 46), LEAN)
	var strip := PackedVector2Array([
		Vector2(EMBLEM * 0.6, 0), Vector2(size.x - 12, 0), Vector2(size.x + 8, 20), Vector2(size.x - 16, TALL), Vector2(EMBLEM * 0.5, TALL)])
	draw_colored_polygon(Kit.moved(strip, Vector2(6, 9)), Color(Palette.INK, 0.6))
	for layer: Array in [[Palette.INK, 11.0], [Palette.PAPER, 8.0], [Palette.INK, 4.0]]:
		draw_colored_polygon(Geometry2D.offset_polygon(strip, layer[1], Geometry2D.JOIN_MITER)[0], layer[0])
	draw_colored_polygon(strip, Palette.STRIKE)
	# A darker foot gives the strip some body.
	draw_colored_polygon(PackedVector2Array([strip[4] - Vector2(-2, 12), strip[3] - Vector2(-4, 12), strip[3], strip[4]]), Palette.DEBT)
	Emblems.draw(self, _emblem, Rect2(-6, -16, EMBLEM, EMBLEM))
	var at := Vector2(EMBLEM + 8, TALL * 0.5 + LETTERS * 0.34)
	for step: int in range(6, 0, -2):
		draw_string_outline(Kit.LETTERS, at + Vector2(step * 0.6, step), _word, HORIZONTAL_ALIGNMENT_LEFT, -1, LETTERS, 9, Palette.INK)
	draw_string_outline(Kit.LETTERS, at, _word, HORIZONTAL_ALIGNMENT_LEFT, -1, LETTERS, 9, Palette.INK)
	draw_string(Kit.LETTERS, at, _word, HORIZONTAL_ALIGNMENT_LEFT, -1, LETTERS, Kit.CREAM)
	Kit.sparks(self, Vector2(size.x - 4, 10), -0.7, 30.0)
	draw_set_transform(Vector2.ZERO)
