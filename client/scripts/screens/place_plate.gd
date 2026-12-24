class_name PlacePlate
extends Control
## The blue plate on the corner of the menu, with the neighbourhood that is passing by.

const SIGNAGE: Font = preload("res://fonts/sinalizacao_negrito.tres")
const TEXT: Font = preload("res://fonts/sinalizacao.tres")

var _icon := ""
var _name := ""
var _note := ""


func show_place(icon: String, name_: String, note: String) -> void:
	_icon = icon
	_name = name_
	_note = note
	queue_redraw()


func _draw() -> void:
	if _name.is_empty():
		return
	var wide := maxf(TEXT.get_string_size(_note, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x, 200.0) + 112.0
	var area := Rect2(0, 0, wide, size.y - 6)
	draw_rect(Rect2(Vector2(5, 6), area.size), Palette.INK)
	draw_rect(area, Palette.PAPER)
	draw_rect(area.grow(-3), Street.PLATE)
	Icons.draw(self, _icon, Rect2(16, 14, 52, 52), Palette.PAPER, 2.2)
	draw_string(SIGNAGE, Vector2(84, 38), _name, HORIZONTAL_ALIGNMENT_LEFT, -1, 27, Palette.PAPER)
	draw_string(TEXT, Vector2(84, 63), _note, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.PAPER)
