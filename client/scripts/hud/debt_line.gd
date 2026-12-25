class_name DebtLine
extends Control
## Who owes and who is owed, face to face, with the amount on its way between them.

const FACE := Vector2(74, 78)
const TALL := 112.0
const LETTERS := 17

var _names: Array[String] = []
var _owed_to_bank := false


static func create(debtor: int, creditor: int, data: MatchData) -> DebtLine:
	var line := DebtLine.new()
	line.custom_minimum_size.y = TALL
	line.mouse_filter = MOUSE_FILTER_IGNORE
	line._owed_to_bank = creditor == MatchData.NOBODY
	for who: int in [debtor, creditor]:
		line._names.append((MatchData.BANK if who == MatchData.NOBODY else data.you_or_name(who)).to_upper())
		if who != MatchData.NOBODY:
			var face := Portrait.create(data.character(who), FACE)
			face.slant = 9.0
			if who == debtor:
				face.pose = &"shock"
			else:
				face.set_anchors_preset(PRESET_TOP_RIGHT)
				face.offset_left = -FACE.x
			face.size = FACE
			line.add_child(face)
	return line


func _draw() -> void:
	if _owed_to_bank:
		var plate := Kit.slab(Rect2(Vector2(size.x - FACE.x, 0), FACE), 9.0)
		draw_colored_polygon(plate, Palette.TRANSIT)
		Kit.edge(self, Kit.inside(plate, 1.5), Palette.INK, 3.0)
		Icons.draw_solid(self, "bank", Rect2(size.x - FACE.x / 2.0 - 22.0, FACE.y / 2.0 - 22.0, 44, 44), Palette.INK, Palette.TRANSIT)
	var from := FACE.x + 10.0
	var to := size.x - FACE.x - 6.0
	var y := FACE.y / 2.0
	var arrow := PackedVector2Array([
		Vector2(from, y - 13), Vector2(to - 26, y - 13), Vector2(to - 26, y - 27), Vector2(to, y), Vector2(to - 26, y + 27), Vector2(to - 26, y + 13), Vector2(from, y + 13)])
	Kit.plate(self, arrow, Palette.STRIKE, 3.0, Vector2(3, 4))
	draw_string(Kit.UPRIGHT, Vector2(from, y + 7), "DEVE", HORIZONTAL_ALIGNMENT_CENTER, to - from - 16.0, 18, Kit.CREAM)
	var room := size.x / 2.0 - 6.0
	for index: int in 2:
		draw_string(Kit.UPRIGHT, Vector2(index * (size.x / 2.0 + 6.0), FACE.y + 24.0), _names[index],
			HORIZONTAL_ALIGNMENT_LEFT if index == 0 else HORIZONTAL_ALIGNMENT_RIGHT, room, Kit.fit(Kit.UPRIGHT, _names[index], LETTERS + 3, room), Palette.INK)
