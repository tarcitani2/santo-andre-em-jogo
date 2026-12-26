class_name CaseTitle
extends Control
## The question of the case, cut out of a newspaper and taped over the board, with its number.

const SIDE := Vector2(470, 74)
const LETTERS := 52

var _title := ""
var _number := ""


static func create(title: String, number: String, middle: Vector2) -> CaseTitle:
	var strip := CaseTitle.new()
	strip._title = title.to_upper()
	strip._number = number.to_upper()
	strip.size = SIDE
	strip.position = middle - SIDE / 2.0
	strip.pivot_offset = SIDE / 2.0
	strip.rotation = -0.018
	strip.mouse_filter = MOUSE_FILTER_IGNORE
	return strip


func _draw() -> void:
	# Torn on both sides.
	var paper := PackedVector2Array([Vector2(8, 0), Vector2(SIDE.x - 4, 3)])
	for tooth: int in 5:
		paper.append(Vector2(SIDE.x - (0.0 if tooth % 2 else 9.0), 12.0 + tooth * 13.0))
	paper.append_array([Vector2(SIDE.x - 8, SIDE.y), Vector2(4, SIDE.y - 3)])
	for tooth: int in 5:
		paper.append(Vector2(9.0 if tooth % 2 else 0.0, SIDE.y - 12.0 - tooth * 13.0))
	Kit.plate(self, paper, Color("fffaf0"), 3.0, Vector2(5, 7))
	draw_string(Kit.LETTERS, Vector2(0, 56), _title, HORIZONTAL_ALIGNMENT_CENTER, SIDE.x, Kit.fit(Kit.LETTERS, _title, LETTERS, SIDE.x - 50.0), Palette.INK)
	var wide := Kit.wide(Kit.UPRIGHT, _number, 16) + 28.0
	var slab := Kit.slab(Rect2(SIDE.x - wide + 14.0, SIDE.y - 12.0, wide, 26), 7.0)
	Kit.plate(self, slab, Palette.CLOCK, 2.5, Vector2(3, 4))
	draw_string(Kit.UPRIGHT, Vector2(SIDE.x - wide + 14.0, SIDE.y + 7.0), _number, HORIZONTAL_ALIGNMENT_CENTER, wide, 16, Palette.INK)
