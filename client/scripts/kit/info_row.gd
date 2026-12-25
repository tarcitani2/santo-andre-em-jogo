class_name InfoRow
extends Control
## A fact with a drawing: yellow slab, black label and the text in a box.

const TALL := 72.0
const ICON := 78.0
const LETTERS := 18
const TEXT := 16

var _label := ""
var _text := ""
var _icon := ""


static func create(label: String, text: String, icon_name: String) -> InfoRow:
	var row := InfoRow.new()
	row._label = label.to_upper()
	row._text = text
	row._icon = icon_name
	row.custom_minimum_size.y = TALL
	row.size_flags_horizontal = SIZE_EXPAND_FILL
	row.mouse_filter = MOUSE_FILTER_IGNORE
	return row


func _draw() -> void:
	var left := ICON + 6.0
	var box := Kit.slab(Rect2(left, 17, size.x - left - 4.0, TALL - 24.0), 9.0)
	draw_colored_polygon(Kit.moved(box, Vector2(3, 4)), Color(Palette.INK, 0.35))
	draw_colored_polygon(box, Kit.CREAM)
	Kit.edge(self, box, Palette.INK, 2.5)
	var wide := Kit.LETTERS.get_string_size(_label, HORIZONTAL_ALIGNMENT_LEFT, -1, LETTERS).x + 38.0
	draw_colored_polygon(Kit.slab(Rect2(left + 2, 0, wide, 25), 9.0), Palette.INK)
	draw_string(Kit.LETTERS, Vector2(left + 20, 19), _label, HORIZONTAL_ALIGNMENT_LEFT, -1, LETTERS, Kit.CREAM)
	var room := size.x - left - 44.0
	var tall := Kit.STRONG.get_multiline_string_size(_text, HORIZONTAL_ALIGNMENT_LEFT, room, TEXT).y
	var letters := TEXT if tall < 24.0 else TEXT - 2
	tall = Kit.STRONG.get_multiline_string_size(_text, HORIZONTAL_ALIGNMENT_LEFT, room, letters).y
	draw_multiline_string(Kit.STRONG, Vector2(left + 20, 45.0 - tall / 2.0 + letters * 0.95), _text, HORIZONTAL_ALIGNMENT_LEFT, room, letters, 2, Palette.INK)
	var slab := Kit.slab(Rect2(0, 2, ICON, TALL - 12.0), 13.0)
	draw_colored_polygon(Kit.moved(slab, Vector2(4, 5)), Palette.INK)
	draw_colored_polygon(slab, Palette.CLOCK)
	Kit.edge(self, slab, Palette.INK, 3.0)
	Icons.draw_solid(self, _icon, Rect2(ICON / 2.0 - 20.0, 12, 40, 40), Palette.INK, Palette.CLOCK)
