class_name BoardFace
extends Control
## The printed face of the board: forty spaces and the middle. It is painted into a texture
## only when something on it changes, and the table lays that texture on the 3D board.

const CELL := Vector2(79, 78)
const GAP := 3.0
const NAMES: Font = preload("res://fonts/sinalizacao_nomes.tres")
## Largest and smallest letters of a name.
const NAME_MOST := 16
const NAME_LEAST := 12
const LETTERS: Font = preload("res://fonts/trilho.ttf")
const SLANTED: Font = preload("res://fonts/trilho_inclinado.tres")
const SPECIAL_COLORS: Dictionary[String, Color] = {
	"start": Palette.SIGNED, "chance": Palette.CLOCK, "city_event": Palette.STRIKE, "tax": Color("f0878f"), "refund": Palette.SIGNED,
	"jail": Color("b9b4cc"), "go_to_jail": Palette.STRIKE, "rest": Palette.CLOCK, "company": Palette.TRANSIT,
}
const SPECIAL_NAMES: Dictionary[String, String] = {
	"start": "Início", "chance": "Sorte", "city_event": "Evento", "tax": "Imposto", "refund": "Restituição", "jail": "Prisão", "go_to_jail": "Vai preso", "rest": "Feriado",
}

var circuit: Circuit

var _data: MatchData
var _focus := MatchData.NOBODY
var _hover := MatchData.NOBODY
var _seen := ""


func start(data: MatchData) -> void:
	_data = data
	circuit = Circuit.new(data.board["columns"], data.board["rows"])
	size = area()
	_seen = ""
	_repaint()


## Size of the whole face, in its own units.
func area() -> Vector2:
	return Vector2(circuit.columns, circuit.rows) * (CELL + Vector2.ONE * GAP) + Vector2.ONE * GAP


func cell_rect(space: int) -> Rect2:
	return Rect2(Vector2(circuit.cell(space)) * (CELL + Vector2.ONE * GAP) + Vector2.ONE * GAP, CELL)


func space_at(point: Vector2) -> int:
	if circuit == null:
		return MatchData.NOBODY
	for space: int in circuit.count:
		if cell_rect(space).has_point(point):
			return space
	return MatchData.NOBODY


## True when the picture changed and has to be painted again.
func refresh(data: MatchData, focus: int) -> bool:
	_data = data
	_focus = focus
	return _repaint()


func set_hover(space: int) -> bool:
	_hover = space
	return _repaint()


func _repaint() -> bool:
	if _data == null:
		return false
	var parts := PackedStringArray([str(_focus), str(_hover)])
	for property: int in _data.property_count():
		var title := _data.title(property)
		parts.append("%d %d %s %d" % [_data.owner_of(property), _data.level(property), title.get("mortgaged", false), (title.get("effects", []) as Array).size()])
	var look := " ".join(parts)
	if look == _seen:
		return false
	_seen = look
	queue_redraw()
	return true


func _draw() -> void:
	if _data == null:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Palette.INK)
	_draw_middle()
	for space: int in circuit.count:
		_draw_cell(space, cell_rect(space))
	if _focus != MatchData.NOBODY:
		var lit := cell_rect(_focus)
		draw_rect(lit.grow(2.0), Palette.INK, false, 9.0)
		draw_rect(lit.grow(1.0), Palette.CLOCK, false, 5.0)


## What is inside the ring of spaces.
func middle() -> Rect2:
	var ring := CELL + Vector2.ONE * GAP * 2.0
	return Rect2(ring, size - ring * 2.0)


## Quiet on purpose. The station and the two decks stand on it in 3D, and the news go below.
func _draw_middle() -> void:
	var inner := middle()
	draw_rect(inner, Color("f3e4c4"))
	draw_rect(inner.grow(-9.0), Color("a08f73"), false, 2.0)
	draw_rect(inner.grow(-14.0), Color("c9b994"), false, 1.0)


func _draw_cell(space: int, area_: Rect2) -> void:
	var item: Dictionary = _data.spaces()[space]
	var kind: String = item["kind"]
	var property := _data.property_at(space)
	var is_street := kind == "street"
	var ground := (Palette.PAPER if is_street else SPECIAL_COLORS[kind]) as Color
	if space == _hover:
		ground = ground.lightened(0.45)
	draw_rect(area_, ground)
	var band := area_.size.y * 0.17
	if is_street:
		draw_rect(Rect2(area_.position, Vector2(area_.size.x, band)), _data.property_color(property))
		draw_rect(Rect2(area_.position + Vector2(0, band), Vector2(area_.size.x, 2)), Palette.INK)
	var icon: String = item["neighborhood"] if is_street else (item["sector"] if kind == "company" else kind)
	var caption: String = SPECIAL_NAMES.get(kind, item.get("short", item["name"]))
	# Where there are works, the building stands in the place of the drawing.
	if property == MatchData.NOBODY or _data.level(property) == 0:
		# Between the band and the name, which may have two lines.
		var is_long := _lines(caption, _letters_for(caption, area_.size.x - 7.0), area_.size.x - 7.0) > 1
		var side := area_.size.y * (0.29 if is_long else 0.36)
		var y := area_.position.y + area_.size.y * ((0.35 if is_street else 0.29) if is_long else 0.43)
		Icons.draw(self, icon, Rect2(Vector2(area_.get_center().x, y) - Vector2.ONE * side / 2.0, Vector2(side, side)), Palette.INK, 3.0)
	_draw_caption(caption, area_)
	if property == MatchData.NOBODY:
		return
	var holder := _data.owner_of(property)
	if holder != MatchData.NOBODY:
		_draw_owner(area_, holder)
	if _data.title(property).get("mortgaged", false):
		for line: int in 6:
			draw_line(area_.position + Vector2(line * 14.0, band + 3), area_.position + Vector2(maxf(line * 14.0 - 30.0, 0.0), band + 33), Color(Palette.DEBT, 0.75), 4.0)
	if not (_data.title(property).get("effects", []) as Array).is_empty():
		Icons.draw(self, "city_event", Rect2(area_.position + Vector2(3, area_.size.y * 0.25), Vector2(17, 17)), Palette.STRIKE, 4.0)


## A frame and a corner of the owner, with the initial, so colour is never alone.
func _draw_owner(area_: Rect2, holder: int) -> void:
	var color := _data.player_color(holder)
	draw_rect(area_.grow(-2.5), color, false, 5.0)
	var corner := Vector2(area_.end.x, area_.position.y)
	draw_colored_polygon(PackedVector2Array([corner + Vector2(-34, 0), corner, corner + Vector2(0, 34)]), color)
	draw_string(LETTERS, corner + Vector2(-17, 17), _data.player_name(holder).left(1).to_upper(), HORIZONTAL_ALIGNMENT_CENTER, 16, 16, Palette.PAPER)


## One or two lines, as large as they fit, and never a word broken in half.
func _draw_caption(text: String, area_: Rect2) -> void:
	var room := area_.size.x - 7.0
	var letters := _letters_for(text, room)
	var step := letters * 1.02
	var count := _lines(text, letters, room)
	var foot := area_.end.y - 5.0 - letters * 0.12
	var line := ""
	var row := 0
	for word: String in text.split(" "):
		var longer := word if line.is_empty() else line + " " + word
		if not line.is_empty() and _wide(longer, letters) > room:
			_write_name(line, foot - step * (count - 1 - row), letters, area_)
			line = word
			row += 1
		else:
			line = longer
	_write_name(line, foot, letters, area_)


func _letters_for(text: String, room: float) -> int:
	var letters := NAME_MOST
	while letters > NAME_LEAST and (_longest_word(text, letters) > room or _lines(text, letters, room) > 2):
		letters -= 1
	return letters


func _write_name(line: String, y: float, letters: int, area_: Rect2) -> void:
	draw_string(NAMES, Vector2(area_.position.x, y), line, HORIZONTAL_ALIGNMENT_CENTER, area_.size.x, letters, Palette.INK)


func _lines(text: String, letters: int, room: float) -> int:
	var count := 1
	var line := ""
	for word: String in text.split(" "):
		var longer := word if line.is_empty() else line + " " + word
		if not line.is_empty() and _wide(longer, letters) > room:
			count += 1
			line = word
		else:
			line = longer
	return count


func _longest_word(text: String, letters: int) -> float:
	var longest := 0.0
	for word: String in text.split(" "):
		longest = maxf(longest, _wide(word, letters))
	return longest


func _wide(text: String, letters: int) -> float:
	return NAMES.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x
