class_name ClueCard
extends Control
## A piece of the investigation: an index card with a drawing, what was found out and who did it.

const HEAD := 27.0

var label := ""
var text := ""
var icon := ""
var ground := Kit.CREAM
var letters := 18
## Where the pin holds it, and where the strings are tied.
var pin := Vector2.ZERO


static func create(label_: String, text_: String, icon_: String, area: Rect2, angle: float, ground_ := Kit.CREAM, letters_ := 18) -> ClueCard:
	var card := ClueCard.new()
	card.label = label_.to_upper()
	card.text = text_
	card.icon = icon_
	card.ground = ground_
	card.letters = letters_
	card.size = area.size
	card.position = area.position
	card.pivot_offset = area.size / 2.0
	card.rotation = angle
	card.pin = Vector2(area.size.x / 2.0, -2.0)
	card.mouse_filter = MOUSE_FILTER_IGNORE
	return card


func _draw() -> void:
	var area := Rect2(Vector2.ZERO, size)
	draw_rect(Rect2(Vector2(5, 7), size), Color(Palette.INK, 0.4))
	draw_rect(area, ground)
	draw_rect(Rect2(0, 0, size.x, HEAD), Palette.STRIKE)
	draw_rect(area, Palette.INK, false, 3.0)
	var name_size := Kit.fit(Kit.UPRIGHT, label, 17, size.x - 30.0)
	draw_string(Kit.UPRIGHT, Vector2(0, 20), label, HORIZONTAL_ALIGNMENT_CENTER, size.x, name_size, Kit.CREAM)
	Icons.draw_solid(self, icon, Rect2(12, HEAD + (size.y - HEAD) / 2.0 - 17.0, 34, 34), Palette.INK, ground)
	var room := size.x - 66.0
	var tall := Kit.STRONG.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, room, letters).y
	draw_multiline_string(Kit.STRONG, Vector2(56, HEAD + (size.y - HEAD - tall) / 2.0 + Kit.STRONG.get_ascent(letters)), text, HORIZONTAL_ALIGNMENT_LEFT, room, letters, -1, Palette.INK)
