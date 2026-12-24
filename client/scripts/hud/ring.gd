class_name Ring
extends Control
## The board is the frame of the screen: forty spaces around the window to the city.
## Every space can be pressed to read its deed, and the tokens walk here at the same time as
## the people walk on the street.

signal space_pressed(space: int)

const GAP := 3.0
## Border of the picture for the space that leans out of the row.
const LEAN_ROOM := 10.0
const TIGHT: Font = preload("res://fonts/sinalizacao_estreita.tres")
const LETTERS: Font = preload("res://fonts/trilho.ttf")
const SPECIAL_COLORS: Dictionary[String, Color] = {
	"start": Palette.SIGNED, "chance": Palette.CLOCK, "city_event": Palette.STRIKE, "tax": Color("f0878f"), "refund": Palette.SIGNED,
	"jail": Color("b9b4cc"), "go_to_jail": Palette.STRIKE, "rest": Palette.CLOCK, "company": Palette.TRANSIT,
}
const SPECIAL_NAMES: Dictionary[String, String] = {
	"start": "Início", "chance": "Sorte", "city_event": "Evento", "tax": "Imposto", "refund": "Restituição", "jail": "Prisão", "go_to_jail": "Vai preso", "rest": "Feriado",
}

var _data: MatchData
var _circuit: Circuit
var _hover := MatchData.NOBODY
var _focus := MatchData.NOBODY
var _tokens: RingTokens
var _stamp := Stamp.create(Callable(), LEAN_ROOM)
## One canvas per space, and what each one showed last. The space that leans comes on top.
var _cells: Array[Control] = []
var _seen: Array[String] = []
var _lifted := Control.new()
var _lifted_seen := ""


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_PASS
	add_child(_stamp)
	resized.connect(_repaint.bind(true))
	_tokens = RingTokens.new()
	_tokens.ring = self
	_tokens.set_anchors_preset(PRESET_FULL_RECT)
	_tokens.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_tokens)
	mouse_exited.connect(func() -> void: _set_hover(MatchData.NOBODY))


func start(data: MatchData) -> void:
	_data = data
	_circuit = Circuit.new(data.board["columns"], data.board["rows"])
	_tokens.start(data)
	_make_cells()
	_repaint(true)


func refresh(data: MatchData, focus: int) -> void:
	_data = data
	_focus = focus
	_tokens.refresh(data)
	_repaint()


func _make_cells() -> void:
	for cell: Node in _stamp.canvas.get_children():
		if cell != _lifted:
			cell.queue_free()
	_cells.clear()
	_seen.clear()
	for space: int in _circuit.count:
		var cell := Control.new()
		cell.draw.connect(func() -> void: _draw_cell(cell, space, cell_rect(space), space == _hover))
		_stamp.canvas.add_child(cell)
		_cells.append(cell)
		_seen.append("")
	if _lifted.get_parent() == null:
		_lifted.draw.connect(_draw_lifted)
		_stamp.canvas.add_child(_lifted)
	_stamp.canvas.move_child(_lifted, -1)


## Only the spaces that look different are drawn again.
func _repaint(everything := false) -> void:
	if _circuit == null or _data == null:
		return
	var changed := everything
	for space: int in _cells.size():
		var look := _describe(space)
		if everything or look != _seen[space]:
			_seen[space] = look
			_cells[space].queue_redraw()
			changed = true
	var lifted := "%d %s" % [_focus, _seen[_focus] if _focus != MatchData.NOBODY else ""]
	if everything or lifted != _lifted_seen:
		_lifted_seen = lifted
		_lifted.queue_redraw()
		changed = true
	if changed:
		_stamp.refresh(size)
		queue_redraw()


## Everything that changes how a space looks.
func _describe(space: int) -> String:
	var property := _data.property_at(space)
	var lit := space == _hover
	if property == MatchData.NOBODY:
		return str(lit)
	var title := _data.title(property)
	return "%s %d %d %s" % [lit, _data.owner_of(property), _data.level(property), (title.get("effects", []) as Array).size()]


func walk(player: int, from: int, to: int, seconds: float, backwards: bool) -> void:
	_tokens.walk(player, from, to, seconds, backwards)


## The rectangle left for the city.
func window() -> Rect2:
	if _circuit == null:
		return Rect2(Vector2.ZERO, size)
	var cell := cell_size()
	return Rect2(cell + Vector2.ONE * GAP, size - (cell + Vector2.ONE * GAP) * 2.0)


func cell_size() -> Vector2:
	return Vector2((size.x - GAP * (_circuit.columns - 1)) / _circuit.columns, (size.y - GAP * (_circuit.rows - 1)) / _circuit.rows)


func cell_rect(space: int) -> Rect2:
	var at := Vector2(_circuit.cell(space))
	var cell := cell_size()
	return Rect2(at * (cell + Vector2.ONE * GAP), cell)


func circuit() -> Circuit:
	return _circuit


func _gui_input(event: InputEvent) -> void:
	if _circuit == null:
		return
	if event is InputEventMouseMotion:
		_set_hover(_space_at((event as InputEventMouseMotion).position))
	elif event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		var space := _space_at(button.position)
		if button.pressed and button.button_index == MOUSE_BUTTON_LEFT and space != MatchData.NOBODY:
			space_pressed.emit(space)
			accept_event()


func _get_tooltip(at: Vector2) -> String:
	var space := _space_at(at)
	return "" if space == MatchData.NOBODY or _data == null else _data.space_name(space)


func _space_at(point: Vector2) -> int:
	for space: int in _circuit.count:
		if cell_rect(space).has_point(point):
			return space
	return MatchData.NOBODY


func _set_hover(space: int) -> void:
	if space != _hover:
		_hover = space
		mouse_default_cursor_shape = CURSOR_ARROW if space == MatchData.NOBODY else CURSOR_POINTING_HAND
		_repaint()


func _draw() -> void:
	_stamp.draw_on(self)


## The space that matters now leaves the row, leaning, with a hard shadow.
func _draw_lifted() -> void:
	if _focus == MatchData.NOBODY:
		return
	var area := cell_rect(_focus)
	var middle := area.get_center()
	var lean := 0.0 if Preferences.calm else -0.05
	_lifted.draw_set_transform_matrix(Transform2D(lean, Vector2.ONE * 1.1, 0.0, middle) * Transform2D(0.0, -middle))
	_lifted.draw_rect(Rect2(area.position + Vector2(5, 6), area.size), Palette.INK)
	_lifted.draw_rect(area.grow(3.5), Palette.PAPER)
	_draw_cell(_lifted, _focus, area, true)


func _draw_cell(on: Control, space: int, area: Rect2, lit: bool) -> void:
	var item: Dictionary = _data.spaces()[space]
	var kind: String = item["kind"]
	var property := _data.property_at(space)
	var is_street := kind == "street"
	var ground := (Palette.PAPER if is_street else SPECIAL_COLORS[kind]) as Color
	if lit:
		ground = Palette.CLOCK if on == _lifted else ground.lightened(0.45)
	on.draw_rect(area, ground)
	var band := area.size.y * 0.16
	if is_street:
		on.draw_rect(Rect2(area.position, Vector2(area.size.x, band)), _data.property_color(property))
		on.draw_rect(Rect2(area.position + Vector2(0, band), Vector2(area.size.x, 2)), Palette.INK)
	var icon: String = item["neighborhood"] if is_street else (item["sector"] if kind == "company" else kind)
	var side := minf(area.size.x, area.size.y) * 0.46
	Icons.draw(on, icon, Rect2(area.get_center() + Vector2(-side / 2.0, -side * 0.62), Vector2(side, side)), Palette.INK, 2.7)
	var caption: String = SPECIAL_NAMES.get(kind, item.get("short", item["name"]))
	_draw_caption(on, caption, area)
	if property == MatchData.NOBODY:
		return
	var holder := _data.owner_of(property)
	if holder != MatchData.NOBODY:
		_draw_owner(on, area, holder, band)
	for step: int in _data.level(property):
		var at := area.position + Vector2(5 + step * 11, area.size.y * 0.27)
		on.draw_colored_polygon(PackedVector2Array([at + Vector2(0, 4), at + Vector2(4.5, 0), at + Vector2(9, 4), at + Vector2(9, 10), at + Vector2(0, 10)]), Palette.INK)
	if not (_data.title(property).get("effects", []) as Array).is_empty():
		Icons.draw(on, "city_event", Rect2(area.end - Vector2(17, area.size.y * 0.6), Vector2(14, 14)), Palette.STRIKE, 4.0)


## The corner of the owner: colour and initial, so colour is never alone.
func _draw_owner(on: Control, area: Rect2, holder: int, band: float) -> void:
	var corner := Vector2(area.end.x, area.position.y)
	var reach := maxf(band * 2.1, 22.0)
	on.draw_colored_polygon(PackedVector2Array([corner + Vector2(-reach * 1.25, 0), corner, corner + Vector2(0, reach * 1.25)]), Palette.INK)
	on.draw_colored_polygon(PackedVector2Array([corner + Vector2(-reach * 1.25 + 5, 0), corner, corner + Vector2(0, reach * 1.25 - 5)]), _data.player_color(holder))
	on.draw_string(LETTERS, corner + Vector2(-13, 14), _data.player_name(holder).left(1).to_upper(), HORIZONTAL_ALIGNMENT_CENTER, 12, 14, Palette.PAPER)


func _draw_caption(on: Control, text: String, area: Rect2) -> void:
	var room := area.size.x - 4.0
	var letters := 12
	var box := TIGHT.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, room, letters)
	# Two lines at most, and never a word broken in half.
	while letters > 9 and (box.y > letters * 2.7 or _longest_word(text, letters) > room):
		letters -= 1
		box = TIGHT.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, room, letters)
	on.draw_multiline_string(TIGHT, Vector2(area.position.x + 2.0, area.end.y - box.y + letters * 0.92), text, HORIZONTAL_ALIGNMENT_CENTER, room, letters, 2, Palette.INK)


func _longest_word(text: String, letters: int) -> float:
	var longest := 0.0
	for word: String in text.split(" "):
		longest = maxf(longest, TIGHT.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x)
	return longest
