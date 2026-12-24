class_name BoardView
extends Node3D
## Provisional low poly board. Built from the data of the match, so any board size works.
## Purely visual: animations never delay or change results.

const TILE := 2.2
const TILE_HEIGHT := 0.3
const STEP_SECONDS := 0.16
const CAMERA_OFFSET := Vector3(0.0, 13.0, 9.5)
const CAMERA_SPEED := 2.2
## How much the camera leans from the centre of the board towards the active pawn.
const CAMERA_LEAN := 0.35
const TILE_COLORS: Dictionary[String, Color] = {
	"start": Color("f2b132"), "tax": Color("b9462f"), "refund": Color("6fa77f"), "rest": Color("a9b7a5"),
}

var _materials: Dictionary[Color, StandardMaterial3D] = {}
var _pawns: Dictionary[int, Node3D] = {}
var _walks: Dictionary[int, Tween] = {}
var _flags: Array[MeshInstance3D] = []
var _space_count: int = 0
var _built: Node3D
var _focus: Vector3 = Vector3.ZERO

@onready var _camera: Camera3D = %Camera


func _process(delta: float) -> void:
	var goal := _focus * CAMERA_LEAN + CAMERA_OFFSET
	_camera.position = _camera.position.lerp(goal, 1.0 - exp(-CAMERA_SPEED * delta))
	_camera.look_at(_camera.position - CAMERA_OFFSET + Vector3(0.0, 0.0, 0.6))


func build(data: MatchData) -> void:
	if _built != null:
		_built.queue_free()
	_built = Node3D.new()
	add_child(_built)
	_pawns.clear()
	_walks.clear()
	_flags.clear()
	_space_count = data.spaces().size()
	_camera.position = CAMERA_OFFSET
	_add_box(Vector3(0.0, -0.3, 0.0), Vector3.ONE * _ring_side() * TILE * 1.25 * Vector3(1.0, 0.0, 1.0) + Vector3(0.0, 0.3, 0.0), Color("7f9187"))
	for index: int in _space_count:
		_add_tile(index, data)
	_add_city()
	for player: Dictionary in data.view["players"]:
		_add_pawn(player["id"], player["position"], data)
	refresh(data)


func refresh(data: MatchData) -> void:
	for property: int in data.property_count():
		var holder := data.owner_of(property)
		_flags[property].visible = holder != MatchData.NOBODY
		_flags[property].material_override = _material(data.player_color(holder))
	for player: Dictionary in data.view["players"]:
		var pawn := _pawns[player["id"]]
		pawn.visible = not player["bankrupt"]
		if player["id"] == data.turn():
			_focus = _space_position(player["position"])


func walk(player: int, from: int, to: int) -> void:
	var pawn := _pawns[player]
	if _walks.has(player):
		_walks[player].kill()
	var tween := create_tween()
	_walks[player] = tween
	var steps := posmod(to - from, _space_count)
	if steps == 0:
		steps = _space_count
	for step: int in range(1, steps + 1):
		var target := _pawn_position(player, posmod(from + step, _space_count))
		var peak := target + Vector3(0.0, 0.5, 0.0)
		tween.tween_property(pawn, "position", peak, STEP_SECONDS * 0.6)
		tween.tween_property(pawn, "position", target, STEP_SECONDS * 0.4)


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


## Up to six pawns share a space without overlapping.
func _pawn_position(player: int, space: int) -> Vector3:
	var slot := Vector3((player % 3 - 1) * 0.55, TILE_HEIGHT, 0.35 + (player / 3) * 0.45)
	return _space_position(space) + slot


func _add_tile(index: int, data: MatchData) -> void:
	var space: Dictionary = data.spaces()[index]
	var center := _space_position(index)
	var is_street: bool = space["kind"] == "street"
	var base := Color("efe6d3") if is_street else TILE_COLORS[space["kind"]]
	_add_box(center, Vector3(TILE * 0.95, TILE_HEIGHT, TILE * 0.95), base)
	var caption: String = space["name"]
	if is_street:
		var strip := data.neighborhood_color(space["neighborhood"])
		_add_box(center + Vector3(0.0, TILE_HEIGHT, -TILE * 0.36), Vector3(TILE * 0.95, 0.12, TILE * 0.23), strip)
		caption += "\n" + GameClient.short_money(space["reference_price"])
		var flag := _add_box(center + Vector3(TILE * 0.32, TILE_HEIGHT + 0.12, -TILE * 0.36), Vector3(0.34, 0.62, 0.34), Palette.NEUTRAL)
		_flags.append(flag)
	var label := Label3D.new()
	label.text = caption
	label.font_size = 64
	label.outline_size = 0
	label.pixel_size = 0.0052
	label.modulate = Color("22313f")
	label.position = center + Vector3(0.0, TILE_HEIGHT + 0.02, -0.12)
	label.rotation_degrees.x = -90.0
	_built.add_child(label)


## Decorative blocks in the middle, in a single draw call.
func _add_city() -> void:
	var mesh := BoxMesh.new()
	mesh.material = StandardMaterial3D.new()
	(mesh.material as StandardMaterial3D).vertex_color_use_as_albedo = true
	var blocks := MultiMesh.new()
	blocks.transform_format = MultiMesh.TRANSFORM_3D
	blocks.use_colors = true
	blocks.mesh = mesh
	var per_side := (_ring_side() - 1) * 2
	blocks.instance_count = per_side * per_side
	var random := RandomNumberGenerator.new()
	random.seed = 1553
	var walls: Array[Color] = [Color("d8cbb2"), Color("c58f6c"), Color("9fb0ae"), Color("e4dcc8")]
	for index: int in blocks.instance_count:
		var cell := Vector2(index % per_side, index / per_side) - Vector2.ONE * (per_side - 1) / 2.0
		var height := random.randf_range(0.35, 1.25)
		var size := Vector3(random.randf_range(0.6, 0.85), height, random.randf_range(0.6, 0.85))
		var center := Vector3(cell.x * TILE / 2.0, height / 2.0, cell.y * TILE / 2.0)
		blocks.set_instance_transform(index, Transform3D(Basis.from_scale(size), center))
		blocks.set_instance_color(index, walls[random.randi() % walls.size()])
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = blocks
	_built.add_child(instance)


func _add_pawn(player: int, space: int, data: MatchData) -> void:
	var pawn := Node3D.new()
	var body := MeshInstance3D.new()
	var coat := CylinderMesh.new()
	coat.top_radius = 0.1
	coat.bottom_radius = 0.24
	coat.height = 0.62
	coat.radial_segments = 7
	coat.rings = 0
	body.mesh = coat
	body.position.y = 0.31
	body.material_override = _material(data.player_color(player))
	var head := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.17
	ball.height = 0.34
	ball.radial_segments = 7
	ball.rings = 4
	head.mesh = ball
	head.position.y = 0.74
	head.material_override = _material(Color("c99871"))
	pawn.add_child(body)
	pawn.add_child(head)
	pawn.position = _pawn_position(player, space)
	_built.add_child(pawn)
	_pawns[player] = pawn


## `base` is the centre of the bottom face.
func _add_box(base: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var box := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	box.mesh = mesh
	box.position = base + Vector3(0.0, size.y / 2.0, 0.0)
	box.material_override = _material(color)
	_built.add_child(box)
	return box


func _material(color: Color) -> StandardMaterial3D:
	if not _materials.has(color):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 0.9
		_materials[color] = material
	return _materials[color]
