class_name Street
extends Node3D
## The loop where everybody walks: lots, street plates, owners, works and people.
## Built from the data of the match. Purely visual: it never delays or changes a result.

signal stepped

const STEP_SECONDS := 0.26
const HURRY_AFTER := 8
const FIGURE_SCALE := 1.16
const PATH_Z := 0.62
const LOT_Z := -0.55
const SEEN_FROM := 17.0
## The real plate of Santo André: white letters on blue.
const PLATE := Color("2456a6")
const LETTERS: Font = preload("res://fonts/trilho.ttf")
const SIGNAGE: Font = preload("res://fonts/sinalizacao_negrito.tres")

var circuit: Circuit

var _people: Dictionary[int, Figure] = {}
var _spots: Dictionary[int, int] = {}
var _walks: Dictionary[int, Tween] = {}
var _arrivals: Dictionary[int, int] = {}
var _boards: Array[Node3D] = []
var _works: Array[Node3D] = []
var _seen: Array[String] = []
var _built: Node3D
var _marker: MeshInstance3D
var _property_spaces: Array = []
var _time := 0.0


func _process(delta: float) -> void:
	_time += delta
	if _marker != null and _marker.visible:
		_marker.position.y = 0.06 + 0.05 * sin(_time * 5.0)


func clear() -> void:
	if _built != null:
		_built.queue_free()
		_built = null
	_people.clear()
	_spots.clear()
	_walks.clear()
	_arrivals.clear()
	_boards.clear()
	_works.clear()
	_seen.clear()
	_marker = null


func build(data: MatchData) -> void:
	clear()
	circuit = Circuit.new(data.board["columns"], data.board["rows"])
	_property_spaces = data.property_spaces
	_built = Node3D.new()
	add_child(_built)
	var ground := MeshKit.new()
	for index: int in circuit.count:
		_add_space(index, data, ground)
	_built.add_child(ground.node())
	_marker = _draw_marker()
	for player: Dictionary in data.view["players"]:
		_add_person(player["id"], player["position"], data)
	refresh(data)


func refresh(data: MatchData) -> void:
	for property: int in _boards.size():
		var title := data.title(property)
		var state := "%s|%s|%s" % [title["owner"], title.get("building"), title.get("mortgaged", false)]
		if _seen[property] != state:
			var first := _seen[property].is_empty()
			_seen[property] = state
			_repaint(property, data, not first)
	for player: Dictionary in data.view["players"]:
		var id: int = player["id"]
		var person := _people[id]
		person.visible = not player["bankrupt"]
		var in_debt: bool = data.turn() == id and data.phase_kind() == "awaiting_payment"
		person.rest = Figure.Gesture.SLUMP if in_debt or player.get("jailed") != null else Figure.Gesture.NONE
		if not is_walking(id) and _spots[id] != int(player["position"]):
			_put(id, player["position"])


## Goes space by space, turning at the corners. Returns how long it takes, in seconds.
func walk(player: int, from: int, to: int, backwards := false) -> float:
	var person := _people[player]
	if _walks.has(player):
		_walks[player].kill()
	_put(player, from)
	# Bound to the person, so leaving the match in the middle of a walk ends both.
	var tween := person.create_tween()
	_walks[player] = tween
	person.walking = true
	var steps := posmod(from - to if backwards else to - from, circuit.count)
	if steps == 0:
		steps = circuit.count
	var pace := STEP_SECONDS * (1.0 if steps <= HURRY_AFTER else float(HURRY_AFTER) / steps)
	var here := person.position
	for step: int in range(1, steps + 1):
		var space := posmod(from - step if backwards else from + step, circuit.count)
		var target := _spot(player, space)
		tween.tween_callback(person.face.bind(target - here))
		tween.tween_property(person, "position", target, pace)
		tween.tween_callback(stepped.emit)
		here = target
	tween.tween_callback(_arrive.bind(player, to))
	_spots[player] = to
	_arrivals[player] = Time.get_ticks_msec() + int(steps * pace * 1000.0)
	return steps * pace


func react(player: int, feeling: Acting.Feeling) -> void:
	if _people.has(player):
		_people[player].react(feeling)


## People talk about a place only after getting there.
func seconds_until_arrival() -> float:
	var latest := 0
	for moment: int in _arrivals.values():
		latest = maxi(latest, moment)
	return maxf(0.0, (latest - Time.get_ticks_msec()) / 1000.0)


func is_walking(player: int) -> bool:
	return _walks.has(player) and _walks[player].is_running()


func person_at(player: int) -> Vector3:
	return _people[player].position if _people.has(player) else Vector3.ZERO


func space_of(player: int) -> int:
	return _spots.get(player, 0)


func frame_of(space: int) -> Transform3D:
	return circuit.place(space)


## Frames the lot under dispute, or nothing.
func mark(property: int) -> void:
	if _marker == null:
		return
	_marker.visible = property != MatchData.NOBODY
	if _marker.visible:
		_marker.transform = circuit.place(_property_spaces[property])


func _arrive(player: int, space: int) -> void:
	var person := _people[player]
	person.walking = false
	person.face(circuit.place(space).basis.z)


func _put(player: int, space: int) -> void:
	_spots[player] = space
	_people[player].position = _spot(player, space)
	_people[player].snap_to(circuit.place(space).basis.z)


## Up to six people share a space: two rows of three, nobody hidden.
func _spot(player: int, space: int) -> Vector3:
	var slot := Vector3((player % 3 - 1) * 0.72 + (player / 3) * 0.26, 0.1, PATH_Z - (player / 3) * 0.46)
	return circuit.place(space) * slot


func _add_space(index: int, data: MatchData, ground: MeshKit) -> void:
	var space: Dictionary = data.spaces()[index]
	var kind: String = space["kind"]
	var here := circuit.place(index)
	var wide := Circuit.TILE
	var color := Color(String(data.neighborhood(space["neighborhood"])["color"])) if kind == "street" else Palette.SLATE
	ground.frame = here
	if circuit.is_corner(index):
		ground.box(Vector3(0, -0.12, 0.1), Vector3(wide * 1.42, 0.2, wide * 1.36), Color("e6dcc6"))
	else:
		ground.box(Vector3(0, -0.12, 0.58), Vector3(wide, 0.2, 1.36), Color("e6dcc6") if index % 2 == 0 else Color("d8cdb5"))
		ground.box(Vector3(0, -0.12, LOT_Z - 0.1), Vector3(wide, 0.26, 1.34), color)
		ground.box(Vector3(0, 0, LOT_Z - 0.1), Vector3(wide - 0.22, 0.17, 1.16), Color("9cc07a") if kind == "street" else Color("cfc6b2"))
	# Three slanted bars on the pavement: the mark of the game is street paint.
	if circuit.is_corner(index) or index % 4 == 0:
		for bar: int in 3:
			var x := -0.5 + bar * 0.42
			ground.quad(Vector3(x, 0.085, 1.2), Vector3(x + 0.2, 0.085, 1.2), Vector3(x + 0.42, 0.085, 0.75), Vector3(x + 0.22, 0.085, 0.75), Palette.STRIKE if index == 0 else Palette.PAPER)

	var holder := Node3D.new()
	holder.transform = here
	_built.add_child(holder)
	match kind:
		"street":
			_add_plate(holder, space, data)
			_add_board(holder)
		"company":
			_place(holder, Lots.special(space), Vector3(-0.1, 0.05, LOT_Z))
			_add_caption(holder, space["short"], Palette.PAPER)
			_add_board(holder)
		_:
			_place(holder, Lots.special(space), Vector3(0, 0.08, -0.75 if circuit.is_corner(index) else LOT_Z))
			_add_caption(holder, space["name"], Palette.PAPER)
			if kind == "chance":
				_add_text(holder, "?", LETTERS, 1.0, Vector3(0.1, 1.12, LOT_Z + 0.06), Palette.INK)


func _place(holder: Node3D, builder: Builder, at: Vector3) -> Node3D:
	var group := Node3D.new()
	group.position = at
	for part: MeshInstance3D in builder.nodes():
		group.add_child(part)
	holder.add_child(group)
	return group


## Two plates on a thin pole, as on the corners of the city.
func _add_plate(holder: Node3D, space: Dictionary, data: MatchData) -> void:
	var kit := MeshKit.new()
	kit.box(Vector3(-1.12, 0, 0.12), Vector3(0.07, 2.25, 0.07), Palette.NEUTRAL)
	kit.box(Vector3(-0.42, 1.55, 0.12), Vector3(1.5, 0.66, 0.05), Palette.PAPER)
	kit.box(Vector3(-0.42, 1.58, 0.135), Vector3(1.44, 0.6, 0.04), PLATE)
	kit.box(Vector3(-0.42, 1.72, 0.15), Vector3(1.3, 0.018, 0.03), Palette.PAPER)
	holder.add_child(kit.node())
	var full: String = space["name"]
	var first := full.get_slice(" ", 0)
	var rest := full.trim_prefix(first + " ")
	_add_text(holder, first, SIGNAGE, 0.1, Vector3(-1.07, 2.09, 0.19), Palette.PAPER, 1.3, HORIZONTAL_ALIGNMENT_LEFT)
	_add_text(holder, rest, SIGNAGE, 0.27, Vector3(-0.42, 1.88, 0.19), Palette.PAPER, 1.32)
	_add_text(holder, "B. " + String(data.neighborhood(space["neighborhood"])["name"]), SIGNAGE, 0.1, Vector3(0.23, 1.645, 0.19), Palette.PAPER, 1.3, HORIZONTAL_ALIGNMENT_RIGHT)


func _add_caption(holder: Node3D, text: String, color: Color) -> void:
	var kit := MeshKit.new()
	kit.box(Vector3(0, 0.08, 0.14), Vector3(2.3, 0.4, 0.07), Palette.INK)
	holder.add_child(kit.node())
	_add_text(holder, text, LETTERS, 0.3, Vector3(0, 0.275, 0.2), color, 2.1)


## `height` is the size of the letters. Long names shrink to `width`.
func _add_text(holder: Node3D, text: String, font: Font, height: float, at: Vector3, color: Color, width := 9.0, align := HORIZONTAL_ALIGNMENT_CENTER) -> Label3D:
	var label := Label3D.new()
	label.font = font
	label.font_size = 72
	label.outline_size = 0
	label.modulate = color
	label.text = text
	var natural := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 72).x
	label.pixel_size = minf(height / 72.0, width / maxf(natural, 1.0))
	label.horizontal_alignment = align
	label.position = at
	label.visibility_range_end = SEEN_FROM
	holder.add_child(label)
	return label


func _add_board(holder: Node3D) -> void:
	var board := Node3D.new()
	board.position = Vector3(0.88, 0.05, 0.02)
	holder.add_child(board)
	_boards.append(board)
	var works := Node3D.new()
	works.position = Vector3(0.0, 0.05, LOT_Z)
	holder.add_child(works)
	_works.append(works)
	_seen.append("")


## A placard while the bank sells. Then the colour and the initial of the owner.
func _repaint(property: int, data: MatchData, animated: bool) -> void:
	var board := _boards[property]
	for child: Node in board.get_children():
		child.queue_free()
	var holder := data.owner_of(property)
	var is_free := holder == MatchData.NOBODY
	var kit := MeshKit.new()
	kit.box(Vector3.ZERO, Vector3(0.07, 0.5, 0.07), Palette.INK)
	kit.frame = Transform3D(Basis(Vector3.FORWARD, 0.07), Vector3(0, 0.42, 0))
	kit.box(Vector3.ZERO, Vector3(0.82, 0.62, 0.06), Palette.PAPER if is_free else data.player_color(holder))
	if is_free:
		for bar: int in 3:
			var x := -0.3 + bar * 0.2
			kit.quad(Vector3(x, 0.05, 0.035), Vector3(x + 0.1, 0.05, 0.035), Vector3(x + 0.16, 0.17, 0.035), Vector3(x + 0.06, 0.17, 0.035), Palette.STRIKE)
	board.add_child(kit.node())
	if is_free:
		_add_text(board, "VENDE", LETTERS, 0.22, Vector3(0, 0.86, 0.05), Palette.INK, 0.72).rotation.z = -0.07
		_add_text(board, GameClient.short_money(data.quote(property)), SIGNAGE, 0.15, Vector3(0, 0.67, 0.05), Palette.INK, 0.74).rotation.z = -0.07
	else:
		_add_text(board, data.player_name(holder).left(1).to_upper(), LETTERS, 0.52, Vector3(0, 0.74, 0.05), Palette.PAPER).rotation.z = -0.07
		if data.title(property).get("mortgaged", false):
			_add_text(board, "EM GARANTIA", SIGNAGE, 0.1, Vector3(0, 0.47, 0.06), Palette.PAPER, 0.74).rotation.z = -0.07
	var works := _works[property]
	for child: Node in works.get_children():
		child.queue_free()
	var building: Variant = data.title(property).get("building")
	if building != null:
		for part: MeshInstance3D in Lots.building(building["kind"], building["level"], data.player_color(holder) if not is_free else Palette.NEUTRAL).nodes():
			works.add_child(part)
	if animated:
		_pop(board)
		if building != null:
			_pop(works)


func _pop(node: Node3D) -> void:
	node.scale = Vector3(1.25, 0.1, 1.25)
	node.create_tween().tween_property(node, "scale", Vector3.ONE, 0.6).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func _draw_marker() -> MeshInstance3D:
	var kit := MeshKit.new()
	var reach := Vector2(Circuit.TILE, 1.36) * 0.5
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0, 0, LOT_Z - 0.1 + reach.y * side), Vector3(reach.x * 2.0 + 0.14, 0.34, 0.14), Palette.CLOCK)
		kit.box(Vector3(reach.x * side, 0, LOT_Z - 0.1), Vector3(0.14, 0.34, reach.y * 2.0), Palette.CLOCK)
	var marker := kit.node()
	marker.visible = false
	_built.add_child(marker)
	return marker


func _add_person(id: int, space: int, data: MatchData) -> void:
	var person := Figure.create(data.look(id), data.player_color(id))
	person.scale = Vector3.ONE * FIGURE_SCALE
	_built.add_child(person)
	_people[id] = person
	_put(id, space)
