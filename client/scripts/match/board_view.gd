class_name BoardView
extends Node3D
## The ring of spaces and the people on it. Built from the data of the match, so any board
## size works. Purely visual: animations never delay or change results.

signal stepped

const TILE := 2.2
const TILE_HEIGHT := 0.2
const STEP_SECONDS := 0.2
const FIGURE_SCALE := 0.86
## Plates lean back so that the camera reads them.
const PLATE_LEAN := -PI / 2.0 + 0.42
const PLATE_SIZE := Vector2(2.02, 0.76)
const NAME_HEIGHT := 0.28
const NOTE_HEIGHT := 0.26
const SIGN_FRAME := Transform3D(Vector3(1, 0, 0), Vector3(0, 0.878, -0.479), Vector3(0, 0.479, 0.878), Vector3(0, 0.16, 0))
const LETTERS: Font = preload("res://fonts/trilho.ttf")
const SIGNAGE: Font = preload("res://fonts/sinalizacao_negrito.tres")
const SPECIAL: Dictionary[String, Color] = {
	"start": Color("d81e2c"), "tax": Color("5b4a86"), "refund": Color("1d7f6e"), "rest": Color("5f7488"),
}

var _pawns: Dictionary[int, Figure] = {}
var _walks: Dictionary[int, Tween] = {}
var _signs: Array[Node3D] = []
var _notes: Array[Label3D] = []
var _holders: Array[int] = []
var _sign_meshes: Dictionary[Color, Mesh] = {}
var _space_count := 0
var _built: Node3D
var _marker: MeshInstance3D
var _property_spaces: Array = []
var _time := 0.0
var _arrival_ms := 0


func _process(delta: float) -> void:
	_time += delta
	if _marker != null and _marker.visible:
		_marker.scale = Vector3.ONE * (1.0 + 0.025 * sin(_time * 6.0))


## Half sizes of the area inside the ring and of the whole ring.
func ring() -> Vector2:
	var half := _ring_side() * TILE / 2.0
	return Vector2(half - TILE / 2.0, half + TILE / 2.0)


func clear() -> void:
	if _built != null:
		_built.queue_free()
		_built = null
	_pawns.clear()
	_walks.clear()
	_signs.clear()
	_notes.clear()
	_holders.clear()
	_marker = null


func build(data: MatchData) -> void:
	clear()
	_built = Node3D.new()
	add_child(_built)
	_space_count = data.spaces().size()
	_property_spaces = data.property_spaces
	var ground := MeshKit.new()
	for index: int in _space_count:
		_add_space(index, data, ground)
	_built.add_child(ground.node())
	_marker = _draw_marker()
	for player: Dictionary in data.view["players"]:
		_add_pawn(player["id"], player["position"], data)
	refresh(data)


func refresh(data: MatchData) -> void:
	for property: int in _signs.size():
		var holder := data.owner_of(property)
		var note := GameClient.short_money(data.quote(property))
		if holder != MatchData.NOBODY:
			note = "aluguel " + GameClient.short_money(data.rent(property))
		_write(_notes[property], note, NOTE_HEIGHT)
		_notes[property].modulate = Palette.POSTER if holder == MatchData.NOBODY else Palette.ENAMEL
		if _holders[property] != holder:
			_holders[property] = holder
			_repaint_sign(property, holder, data)
	for player: Dictionary in data.view["players"]:
		var id: int = player["id"]
		_pawns[id].visible = not player["bankrupt"]
		var in_debt: bool = data.turn() == id and data.phase()["kind"] == "awaiting_payment"
		if not is_walking(id):
			_pawns[id].mood = Figure.Pose.SLUMP if in_debt else Figure.Pose.IDLE


## Returns how long the walk takes, in seconds.
func walk(player: int, from: int, to: int) -> float:
	var pawn := _pawns[player]
	if _walks.has(player):
		_walks[player].kill()
	# Bound to the pawn, so leaving the match in the middle of a walk ends both.
	var tween := pawn.create_tween()
	_walks[player] = tween
	pawn.mood = Figure.Pose.WALK
	pawn.position = _pawn_position(player, from)
	var here := pawn.position
	var steps := posmod(to - from, _space_count)
	if steps == 0:
		steps = _space_count
	for step: int in range(1, steps + 1):
		var target := _pawn_position(player, posmod(from + step, _space_count))
		tween.tween_callback(pawn.face.bind(target - here))
		tween.tween_property(pawn, "position", target, STEP_SECONDS)
		tween.tween_callback(stepped.emit)
		here = target
	tween.tween_callback(func() -> void:
		pawn.mood = Figure.Pose.IDLE
		pawn.face(Vector3.BACK))
	_arrival_ms = Time.get_ticks_msec() + int(steps * STEP_SECONDS * 1000.0)
	return steps * STEP_SECONDS


## People talk about a place only after getting there.
func seconds_until_arrival() -> float:
	return maxf(0.0, (_arrival_ms - Time.get_ticks_msec()) / 1000.0)


func react(player: int, pose: Figure.Pose, seconds := 2.2) -> void:
	if _pawns.has(player) and not is_walking(player):
		_pawns[player].react(pose, seconds)


func place_of_player(player: int) -> Vector3:
	return _pawns[player].position if _pawns.has(player) else Vector3.ZERO


## Where a speech balloon should point.
func head_of(player: int) -> Vector3:
	return place_of_player(player) + Vector3(0, 1.25, 0)


func place_of_property(property: int) -> Vector3:
	return _space_position(_property_spaces[property])


## Frames the street that everybody is disputing, or nothing.
func mark(property: int) -> void:
	if _marker == null:
		return
	_marker.visible = property != MatchData.NOBODY
	if _marker.visible:
		_marker.position = place_of_property(property)


func is_walking(player: int) -> bool:
	return _walks.has(player) and _walks[player].is_running()


func _ring_side() -> int:
	return _space_count / 4


## Spaces run clockwise from the near right corner.
func _space_position(index: int) -> Vector3:
	var side := _ring_side()
	var half := side * TILE / 2.0
	var along := (index % side) * TILE
	match index / side:
		0:
			return Vector3(half - along, 0.0, half)
		1:
			return Vector3(-half, 0.0, half - along)
		2:
			return Vector3(-half + along, 0.0, -half)
	return Vector3(half, 0.0, -half + along)


## Up to six people share the pavement of a space without overlapping.
func _pawn_position(player: int, space: int) -> Vector3:
	var slot := Vector3((player % 3 - 1) * 0.6 + (player / 3) * 0.24 - 0.12, TILE_HEIGHT, 0.18 - (player / 3) * 0.36)
	return _space_position(space) + slot


func _add_space(index: int, data: MatchData, ground: MeshKit) -> void:
	var space: Dictionary = data.spaces()[index]
	var center := _space_position(index)
	var is_street: bool = space["kind"] == "street"
	var color := data.neighborhood_color(space["neighborhood"]) if is_street else SPECIAL[space["kind"]]
	ground.frame = Transform3D(Basis.IDENTITY, center)
	ground.box(Vector3(0, -0.05, 0), Vector3(TILE * 0.97, TILE_HEIGHT + 0.03, TILE * 0.97), color)
	ground.box(Vector3(0, 0, 0.32), Vector3(TILE * 0.9, TILE_HEIGHT, 1.36), Color("dfe5ea"))
	ground.box(Vector3(0, 0, -0.68), Vector3(TILE * 0.9, TILE_HEIGHT, 0.68), Color("a9c795") if is_street else Color("cfd7de"))
	_draw_plate(ground, center, Palette.PLATE if is_street else color.darkened(0.25), color)

	_add_text(center, space["name"], NAME_HEIGHT, 0.19, Palette.ENAMEL)
	if is_street:
		_notes.append(_add_text(center, "", NOTE_HEIGHT, -0.1, Palette.POSTER))
		_signs.append(_add_sign(center + Vector3(0.66, TILE_HEIGHT, -0.52)))
		_holders.append(MatchData.NOBODY - 1)
		return
	ground.frame = Transform3D(Basis.IDENTITY, center + Vector3(0, TILE_HEIGHT, -0.66))
	match String(space["kind"]):
		"start":
			_draw_start(ground, center)
			_add_text(center, "salário a cada volta", NOTE_HEIGHT, -0.1, Palette.POSTER)
		"tax":
			_draw_tax_office(ground)
			_add_text(center, "− " + GameClient.short_money(space["amount"]), NOTE_HEIGHT, -0.1, Palette.POSTER)
		"refund":
			_draw_coins(ground)
			_add_text(center, "+ " + GameClient.short_money(space["amount"]), NOTE_HEIGHT, -0.1, Palette.POSTER)


func _plate_frame(center: Vector3) -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, PLATE_LEAN), center + Vector3(0, TILE_HEIGHT + 0.17, 0.68))


## Enamelled street plate: a white rim, a blue face and a strip in the neighbourhood colour.
func _draw_plate(ground: MeshKit, center: Vector3, face: Color, strip: Color) -> void:
	ground.frame = _plate_frame(center)
	var size := PLATE_SIZE
	ground.box(Vector3(0, -size.y / 2.0, -0.05), Vector3(size.x, size.y, 0.06), Palette.ENAMEL)
	ground.box(Vector3(0, -size.y / 2.0 + 0.04, 0), Vector3(size.x - 0.08, size.y - 0.08, 0.02), face)
	ground.box(Vector3(0, -size.y / 2.0 + 0.04, 0.005), Vector3(size.x - 0.08, 0.07, 0.022), strip)


## `height` is the size of the letters and `rise` the distance from the middle of the plate.
func _add_text(center: Vector3, text: String, height: float, rise: float, color: Color) -> Label3D:
	var label := Label3D.new()
	label.font = SIGNAGE
	label.font_size = 64
	label.outline_size = 0
	label.modulate = color
	label.transform = _plate_frame(center) * Transform3D(Basis.IDENTITY, Vector3(0, rise, 0.03))
	_write(label, text, height)
	_built.add_child(label)
	return label


## Long names shrink to fit the plate.
func _write(label: Label3D, text: String, height: float) -> void:
	var width := SIGNAGE.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.font_size).x
	label.text = text
	label.pixel_size = minf(height / label.font_size, (PLATE_SIZE.x - 0.16) / maxf(width, 1.0))


func _add_sign(at: Vector3) -> Node3D:
	var holder := Node3D.new()
	holder.position = at
	var board := MeshInstance3D.new()
	holder.add_child(board)
	var text := Label3D.new()
	text.font = LETTERS
	text.font_size = 96
	text.outline_size = 0
	holder.add_child(text)
	_built.add_child(holder)
	return holder


## "For sale" while the bank has it. Then the colour and initial of the owner.
func _repaint_sign(property: int, holder: int, data: MatchData) -> void:
	var is_free := holder == MatchData.NOBODY
	var color := Palette.POSTER if is_free else data.player_color(holder)
	if not _sign_meshes.has(color):
		var kit := MeshKit.new()
		kit.box(Vector3(0, 0, -0.03), Vector3(0.06, 0.3, 0.06), Color("8a6b52"))
		kit.frame = SIGN_FRAME
		kit.box(Vector3(0, 0, -0.03), Vector3(0.74, 0.44, 0.05), Palette.ENAMEL)
		kit.box(Vector3(0, 0.03, 0), Vector3(0.68, 0.38, 0.03), color)
		_sign_meshes[color] = kit.build()
	var sign := _signs[property]
	(sign.get_child(0) as MeshInstance3D).mesh = _sign_meshes[color]
	var text := sign.get_child(1) as Label3D
	text.text = "VENDE" if is_free else data.player_name(holder).left(1)
	text.modulate = Palette.BRUSH if is_free else Palette.ENAMEL
	text.pixel_size = 0.0021 if is_free else 0.0043
	text.transform = SIGN_FRAME * Transform3D(Basis.IDENTITY, Vector3(0, 0.225, 0.035))
	if not is_free:
		sign.scale = Vector3.ONE * 0.1
		create_tween().tween_property(sign, "scale", Vector3.ONE, 0.7).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func _draw_marker() -> MeshInstance3D:
	var kit := MeshKit.new()
	var half := TILE * 0.52
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0, 0, half * side), Vector3(half * 2.0 + 0.12, 0.3, 0.12), Palette.POSTER)
		kit.box(Vector3(half * side, 0, 0), Vector3(0.12, 0.3, half * 2.0), Palette.POSTER)
	var marker := kit.node()
	marker.visible = false
	_built.add_child(marker)
	return marker


func _draw_start(kit: MeshKit, center: Vector3) -> void:
	for side: float in [-0.9, 0.9]:
		kit.box(Vector3(side, 0, 0.16), Vector3(0.07, 0.6, 0.07), Palette.ENAMEL)
	kit.box(Vector3(0, 0.2, 0.18), Vector3(1.8, 0.4, 0.04), Palette.POSTER)
	var text := Label3D.new()
	text.font = LETTERS
	text.font_size = 96
	text.outline_size = 0
	text.pixel_size = 0.0034
	text.modulate = Palette.BRUSH
	text.text = "LARGADA"
	text.position = center + Vector3(0, TILE_HEIGHT + 0.4, -0.45)
	_built.add_child(text)


func _draw_tax_office(kit: MeshKit) -> void:
	var stone := Color("eef1f4")
	kit.frame *= Transform3D(Basis.from_scale(Vector3(1.0, 0.78, 1.0)), Vector3(0, 0, 0.08))
	kit.box(Vector3.ZERO, Vector3(1.5, 0.08, 0.6), stone)
	kit.box(Vector3(0, 0.08, -0.1), Vector3(1.2, 0.36, 0.3), stone.darkened(0.12))
	for index: int in 5:
		kit.tube(Vector3(-0.56 + index * 0.28, 0.08, 0.17), 0.05, 0.045, 0.36, stone, 6)
	kit.box(Vector3(0, 0.44, 0), Vector3(1.4, 0.06, 0.56), stone)
	kit.roof(Vector3(0, 0.5, 0), Vector3(1.4, 0.2, 0.56), Color("8f7fc0"))


func _draw_coins(kit: MeshKit) -> void:
	for stack: Vector3 in [Vector3(-0.5, 5, 0.1), Vector3(-0.12, 3, 0.16), Vector3(0.26, 6, 0.08), Vector3(0.62, 2, 0.15)]:
		for level: int in int(stack.y):
			var color := Palette.POSTER if level % 2 == 0 else Palette.POSTER.darkened(0.15)
			kit.tube(Vector3(stack.x, level * 0.065, stack.z), 0.15, 0.15, 0.065, color, 9)


func _add_pawn(player: int, space: int, data: MatchData) -> void:
	var pawn := Figure.create(data.member(player).get("avatar", MatchData.NOBODY))
	pawn.scale = Vector3.ONE * FIGURE_SCALE
	pawn.position = _pawn_position(player, space)
	_built.add_child(pawn)
	_pawns[player] = pawn
