class_name Town
extends Node3D
## The city around and inside the board: houses, factory, railway station, civic centre and hills.
## Invented scenery inspired by Santo André. Purely decorative and rebuilt for any board size.

const CELL := 1.5
const ROAD_WIDTH := 1.35
const SIDEWALK := 0.75
const HALF_WIDTH := 21
const DEPTH := 26
const FRONT := 9.0
const SEED := 1553

const WALLS: Array[Color] = [
	Color("f4efe6"), Color("f7d9a8"), Color("cfe3ea"), Color("f0b7a4"), Color("dfe8cf"), Color("e9e4f0"), Color("ffffff"),
]
const TOWERS: Array[Color] = [Color("e6ebf0"), Color("d3dce6"), Color("f1e6d8"), Color("c4d2de"), Color("dcd6cc")]
const ROOFS: Array[Color] = [Color("c9613f"), Color("b6533a"), Color("d27a52"), Color("9d8f86")]
const LEAVES: Array[Color] = [Color("4f9a55"), Color("5fae5a"), Color("3f8657"), Color("77b45a")]
## Ipê trees, in bloom all year because this is a game.
const BLOSSOMS: Array[Color] = [Color("ffcf26"), Color("ee79b4"), Color("c46ad0")]
const GRASS := Color("9cc089")
const PAVEMENT := Color("cdd5dc")
const ROAD := Color("4b5566")

var _random := RandomNumberGenerator.new()
var _placed: Dictionary[StringName, Array] = {}
var _smoke: Array[Vector3] = []


## `inner` and `outer` are the half sizes of the ring of spaces.
func build(inner: float, outer: float) -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_placed.clear()
	_smoke.clear()
	_random.seed = SEED
	var road := outer + SIDEWALK + ROAD_WIDTH / 2.0
	add_child(_draw_ground(inner, outer, road).node())
	var rail := -(road + ROAD_WIDTH / 2.0 + 2.6)
	_add_landmarks(road, rail)
	_fill_outside(road + ROAD_WIDTH / 2.0, rail)
	_fill_inside(inner)
	_add_hills()
	_commit()
	_add_smoke()
	var traffic := Traffic.new()
	add_child(traffic)
	traffic.build(road, ROAD_WIDTH, rail)


func _draw_ground(inner: float, outer: float, road: float) -> MeshKit:
	var kit := MeshKit.new()
	kit.box(Vector3(0, -0.5, -20), Vector3(160, 0.42, 110), GRASS)
	var edge := road + ROAD_WIDTH / 2.0
	kit.box(Vector3(0, -0.1, 0), Vector3.ONE * (edge + SIDEWALK) * 2.0 * Vector3(1, 0, 1) + Vector3(0, 0.05, 0), PAVEMENT)
	kit.box(Vector3(0, -0.1, 0), Vector3.ONE * edge * 2.0 * Vector3(1, 0, 1) + Vector3(0, 0.07, 0), ROAD)
	kit.box(Vector3(0, -0.1, 0), Vector3.ONE * (outer + SIDEWALK) * 2.0 * Vector3(1, 0, 1) + Vector3(0, 0.1, 0), PAVEMENT)
	kit.box(Vector3(0, -0.1, 0), Vector3.ONE * inner * 2.0 * Vector3(1, 0, 1) + Vector3(0, 0.13, 0), GRASS)
	kit.box(Vector3(0, -0.1, edge + 3.4), Vector3(13, 0.05, 6.2), PAVEMENT)
	# Streets that leave the ring, and the dashes in the middle of the road.
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(side * (edge + 30.0), -0.1, road - ROAD_WIDTH / 2.0), Vector3(60, 0.06, ROAD_WIDTH), ROAD)
	var dashes := int(road * 2.0 / 0.9)
	for index: int in dashes:
		var along := -road + (index + 0.5) * road * 2.0 / dashes
		for side: float in [-1.0, 1.0]:
			kit.box(Vector3(along, -0.03, side * road), Vector3(0.4, 0.005, 0.05), Palette.ENAMEL)
			kit.box(Vector3(side * road, -0.03, along), Vector3(0.05, 0.005, 0.4), Palette.ENAMEL)
	return kit


func _add_landmarks(road: float, rail: float) -> void:
	var tracks := MeshKit.new()
	tracks.box(Vector3(0, -0.09, rail), Vector3(120, 0.06, 1.5), Color("a59c90"))
	for side: float in [-0.35, 0.35]:
		tracks.box(Vector3(0, -0.03, rail + side), Vector3(120, 0.04, 0.05), Color("6b7280"))
	add_child(tracks.node())
	var station := _draw_station().node()
	station.position = Vector3(road * 0.42, 0, rail - 1.6)
	add_child(station)
	var factory := _draw_factory().node()
	factory.position = Vector3(-road - 5.2, 0, rail + 3.4)
	add_child(factory)
	for chimney: Vector3 in [Vector3(-1.5, 3.4, -0.9), Vector3(-0.7, 2.9, -0.9)]:
		_smoke.append(factory.position + chimney)


## English style station with a clock tower, as in the railway village of Paranapiacaba.
func _draw_station() -> MeshKit:
	var kit := MeshKit.new()
	var wood := Color("9c2f2a")
	kit.box(Vector3(0, -0.08, 0.3), Vector3(5.6, 0.2, 1.7), PAVEMENT)
	kit.box(Vector3(0, 0.1, 0), Vector3(4.2, 0.75, 0.9), wood)
	kit.roof(Vector3(0, 0.85, 0), Vector3(4.6, 0.55, 1.3), Color("6d7683"), 0.4)
	for index: int in 5:
		kit.box(Vector3(-1.6 + index * 0.8, 0.25, 0.46), Vector3(0.3, 0.42, 0.03), Color("f1ead9"))
		kit.box(Vector3(-2.2 + index * 1.1, 0.1, 0.95), Vector3(0.06, 0.72, 0.06), Palette.ASPHALT)
	kit.box(Vector3(0, 0.82, 0.85), Vector3(5.2, 0.06, 0.9), Color("6d7683"))
	kit.box(Vector3(2.9, -0.08, 0), Vector3(0.7, 2.7, 0.7), Color("f1ead9"), Vector2(0.86, 0.86))
	kit.box(Vector3(2.9, 2.62, 0), Vector3(0.8, 0.08, 0.8), wood)
	kit.box(Vector3(2.9, 2.7, 0), Vector3(0.66, 0.62, 0.66), wood)
	kit.roof(Vector3(2.9, 3.32, 0), Vector3(0.84, 0.5, 0.84), Color("6d7683"), 0.41)
	kit.frame = Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(2.9, 3.01, 0.33))
	kit.tube(Vector3.ZERO, 0.25, 0.25, 0.03, Palette.ENAMEL, 12)
	kit.box(Vector3(0, 0.03, -0.07), Vector3(0.03, 0.02, 0.16), Palette.ASPHALT)
	kit.box(Vector3(0.05, 0.03, 0), Vector3(0.12, 0.02, 0.03), Palette.ASPHALT)
	return kit


func _draw_factory() -> MeshKit:
	var kit := MeshKit.new()
	var brick := Color("c4694a")
	kit.box(Vector3(0.6, -0.08, 0.2), Vector3(3.6, 1.1, 2.2), brick)
	for index: int in 4:
		var x := -0.75 + index * 0.9
		kit.frame = Transform3D(Basis.IDENTITY, Vector3(x, 1.02, 0.2))
		# Sawtooth roof: one glass face and one slope.
		kit.quad(Vector3(-0.45, 0, 1.1), Vector3(0.45, 0, 1.1), Vector3(-0.45, 0.5, 1.1), Vector3(-0.45, 0.5, 1.1), brick)
		kit.quad(Vector3(0.45, 0, 1.1), Vector3(0.45, 0, -1.1), Vector3(-0.45, 0.5, -1.1), Vector3(-0.45, 0.5, 1.1), Color("8d99a8"))
		kit.quad(Vector3(-0.45, 0, -1.1), Vector3(-0.45, 0, 1.1), Vector3(-0.45, 0.5, 1.1), Vector3(-0.45, 0.5, -1.1), Color("bfe0ea"))
	kit.frame = Transform3D.IDENTITY
	for index: int in 5:
		kit.box(Vector3(-0.8 + index * 0.7, 0.3, 1.31), Vector3(0.36, 0.4, 0.03), Color("bfe0ea"))
	for chimney: Vector2 in [Vector2(-1.5, 3.4), Vector2(-0.7, 2.9)]:
		var stripes := 5
		for index: int in stripes:
			var share := chimney.y / stripes
			var color := Palette.BRUSH if index % 2 == 0 else Palette.ENAMEL
			var bottom := lerpf(0.26, 0.17, float(index) / stripes)
			kit.tube(Vector3(chimney.x, index * share, -0.9), bottom, bottom - 0.02, share, color, 8)
	return kit


func _fill_outside(edge: float, rail: float) -> void:
	var clear := edge + SIDEWALK + 0.5
	for row: int in DEPTH:
		for column: int in range(-HALF_WIDTH, HALF_WIDTH + 1):
			var at := Vector3(column * CELL, 0, FRONT - row * CELL)
			at += Vector3(_random.randf_range(-0.12, 0.12), 0, _random.randf_range(-0.12, 0.12))
			var distance := maxf(absf(at.x), absf(at.z))
			var on_avenue := absf(at.z - (edge - ROAD_WIDTH / 2.0)) < 1.1
			var on_rail := absf(at.z - rail) < 1.5 or (at.z < rail and at.z > rail - 3.4 and absf(at.x - edge * 0.4) < 4.6)
			var on_factory := absf(at.x + edge + 5.0) < 3.0 and absf(at.z - rail - 3.4) < 2.2
			var on_square := at.z > 0.0 and absf(at.x) < 6.5
			if distance < clear or on_avenue or on_rail or on_factory or on_square:
				continue
			_plant(at, distance - edge, at.z > edge)


func _plant(at: Vector3, distance: float, in_front: bool) -> void:
	var chance := _random.randf()
	if in_front or chance < 0.24:
		if chance < 0.62:
			_tree(at, _random.randf_range(0.7, 1.05))
	elif chance < 0.34 + distance * 0.018 and distance > 4.0:
		_tower(at, &"tall" if distance > 11.0 and _random.randf() < 0.45 else &"tower")
	elif chance < 0.94:
		_house(at)


## Low scenery only, so it never hides the spaces behind it.
func _fill_inside(inner: float) -> void:
	var square := MeshKit.new()
	_draw_civic_centre(square)
	add_child(square.node())
	var cells := int(inner * 2.0 / 1.1)
	for row: int in cells:
		for column: int in cells:
			var at := Vector3(column - (cells - 1) / 2.0, 0, row - (cells - 1) / 2.0) * 1.1
			if absf(at.x) < 1.75 and at.z > -1.4 and at.z < 1.7:
				continue
			if at.z < 0.9 - inner:
				continue
			if _random.randf() < 0.55 or inner < 3.0:
				_tree(at, _random.randf_range(0.55, 0.75))
			else:
				_house(at)


## Modernist civic centre with a mosaic square, after the Paço by Rino Levi and Burle Marx.
func _draw_civic_centre(kit: MeshKit) -> void:
	kit.box(Vector3(0, 0.03, 0.25), Vector3(3.1, 0.03, 2.5), Color("e8ecef"))
	for band: int in 5:
		for step: int in 12:
			var x := -1.42 + step * 0.26
			var z := 0.42 + band * 0.24 + 0.07 * sin(step * 1.05)
			kit.box(Vector3(x, 0.055, z), Vector3(0.27, 0.012, 0.1), Palette.ASPHALT.lightened(0.15))
	kit.box(Vector3(-0.35, 0.05, -0.55), Vector3(1.7, 0.12, 0.5), Palette.ASPHALT)
	kit.box(Vector3(-0.35, 0.17, -0.55), Vector3(1.6, 1.05, 0.44), Color("f4f6f8"))
	for index: int in 11:
		kit.box(Vector3(-1.08 + index * 0.146, 0.2, -0.32), Vector3(0.05, 0.98, 0.05), Color("c3cdd8"))
	kit.box(Vector3(0.95, 0.05, -0.5), Vector3(0.75, 0.34, 0.6), Color("f4f6f8"))
	kit.box(Vector3(0.95, 0.12, -0.19), Vector3(0.62, 0.2, 0.02), Color("e2a72e"))
	kit.box(Vector3(0.8, 0.13, -0.175), Vector3(0.18, 0.18, 0.02), Color("2b6cb0"))
	kit.box(Vector3(1.08, 0.13, -0.175), Vector3(0.14, 0.12, 0.02), Color("1f8f5f"))


func _add_hills() -> void:
	var kit := MeshKit.new()
	for layer: int in 2:
		var z := -37.0 - layer * 7.0
		var color := Color("5f8f7d").lerp(Color("7fa3b0"), layer * 0.7)
		var previous := Vector2(-90, 6)
		for step: int in range(1, 31):
			var next := Vector2(-90 + step * 6.0, 4.5 + layer * 3.5 + 3.4 * sin(step * 0.9 + layer * 2.0) + _random.randf_range(0.0, 2.2))
			kit.quad(Vector3(previous.x, -1, z + 5), Vector3(next.x, -1, z + 5), Vector3(next.x, next.y, z), Vector3(previous.x, previous.y, z), color)
			previous = next
	add_child(kit.node())


func _house(at: Vector3) -> void:
	var turn := PI / 2.0 * _random.randi_range(0, 3)
	var size := Vector3(_random.randf_range(0.8, 1.02), _random.randf_range(0.8, 1.25), _random.randf_range(0.75, 0.95))
	var place := Transform3D(Basis(Vector3.UP, turn) * Basis.from_scale(size), at)
	_place(&"walls", place, WALLS[_random.randi() % WALLS.size()])
	_place(&"roof", place, ROOFS[_random.randi() % ROOFS.size()])


func _tower(at: Vector3, kind: StringName) -> void:
	var size := Vector3(1.0, _random.randf_range(0.75, 1.3), 1.0)
	var place := Transform3D(Basis(Vector3.UP, PI / 2.0 * _random.randi_range(0, 3)) * Basis.from_scale(size), at)
	_place(kind, place, TOWERS[_random.randi() % TOWERS.size()])
	_place(StringName(kind + "_glass"), place, Color.WHITE)


func _tree(at: Vector3, size: float) -> void:
	var place := Transform3D(Basis(Vector3.UP, _random.randf() * TAU).scaled(Vector3.ONE * size), at)
	var in_bloom := _random.randf() < 0.22
	_place(&"trunk", place, Color.WHITE)
	_place(&"leaves", place, (BLOSSOMS if in_bloom else LEAVES)[_random.randi() % (BLOSSOMS if in_bloom else LEAVES).size()])


func _place(kind: StringName, where: Transform3D, color: Color) -> void:
	if not _placed.has(kind):
		_placed[kind] = []
	_placed[kind].append([where, color])


## One draw call per kind, however many there are.
func _commit() -> void:
	for kind: StringName in _placed:
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_colors = true
		many.mesh = _mesh_of(kind)
		many.instance_count = _placed[kind].size()
		for index: int in many.instance_count:
			many.set_instance_transform(index, _placed[kind][index][0])
			many.set_instance_color(index, _placed[kind][index][1])
		var instance := MultiMeshInstance3D.new()
		instance.multimesh = many
		add_child(instance)


func _mesh_of(kind: StringName) -> Mesh:
	var kit := MeshKit.new()
	match kind:
		&"walls":
			kit.box(Vector3(0, -0.08, 0), Vector3(1, 0.6, 1), Color.WHITE)
			kit.box(Vector3(-0.2, -0.08, 0.5), Vector3(0.2, 0.36, 0.03), Color("7a5a48"))
			for x: float in [0.2, -0.25]:
				kit.box(Vector3(x, 0.12, 0.5 if x > 0.0 else -0.5), Vector3(0.24, 0.2, 0.03), Color("6f8799"))
		&"roof":
			kit.roof(Vector3(0, 0.52, 0), Vector3(1.16, 0.36, 1.16), Color.WHITE, 0.32)
		&"tower":
			_draw_tower(kit, 5)
		&"tall":
			_draw_tower(kit, 10)
		&"tower_glass":
			_draw_windows(kit, 5)
			return kit.build(MeshKit.glow())
		&"tall_glass":
			_draw_windows(kit, 10)
			return kit.build(MeshKit.glow())
		&"trunk":
			kit.tube(Vector3(0, -0.08, 0), 0.07, 0.05, 0.5, Color("7b5a43"), 5)
		&"leaves":
			kit.ball(Vector3(0, 0.72, 0), Vector3(0.42, 0.42, 0.42), Color.WHITE, 6, 4)
			kit.ball(Vector3(0.2, 0.55, 0.12), Vector3(0.26, 0.24, 0.26), Color("e8e8e8"), 5, 3)
	return kit.build()


func _draw_tower(kit: MeshKit, floors: int) -> void:
	kit.box(Vector3(0, -0.08, 0), Vector3(1.0, 0.2 + floors * 0.36, 1.0), Color.WHITE)
	kit.box(Vector3(0.12, 0.1 + floors * 0.36, 0), Vector3(0.4, 0.22, 0.45), Color("c9ced6"))
	kit.box(Vector3(0, 0.12 + floors * 0.36, 0), Vector3(1.06, 0.05, 1.06), Color("dfe4ea"))


func _draw_windows(kit: MeshKit, floors: int) -> void:
	for side: int in 4:
		kit.frame = Transform3D(Basis(Vector3.UP, PI / 2.0 * side), Vector3.ZERO)
		for level: int in floors:
			for column: int in 3:
				kit.quad(
					Vector3(-0.4 + column * 0.3, 0.16 + level * 0.36, 0.505), Vector3(-0.2 + column * 0.3, 0.16 + level * 0.36, 0.505),
					Vector3(-0.2 + column * 0.3, 0.36 + level * 0.36, 0.505), Vector3(-0.4 + column * 0.3, 0.36 + level * 0.36, 0.505), Color.WHITE)


func _vapour() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(Palette.ENAMEL, 0.6)
	return material


func _add_smoke() -> void:
	for source: Vector3 in _smoke:
		var puffs := CPUParticles3D.new()
		puffs.position = source
		puffs.amount = 9
		puffs.lifetime = 6.0
		puffs.preprocess = 6.0
		puffs.mesh = MeshKit.new().ball(Vector3.ZERO, Vector3.ONE * 0.3, Color.WHITE, 7, 5).build(_vapour())
		puffs.direction = Vector3(0.6, 1, 0)
		puffs.spread = 8.0
		puffs.gravity = Vector3.ZERO
		puffs.initial_velocity_min = 0.32
		puffs.initial_velocity_max = 0.42
		var growth := Curve.new()
		growth.add_point(Vector2(0, 0.35))
		growth.add_point(Vector2(0.55, 1.0))
		growth.add_point(Vector2(1, 0.0))
		puffs.scale_amount_curve = growth
		puffs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(puffs)
