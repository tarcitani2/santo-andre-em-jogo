class_name TrainModel
extends RefCounted
## The shapes of the Christmas train, in the same paper and ink as the board. Every piece looks
## along X and stands on the rail, with the origin in the middle of its foot.

const INK := 0.016
const RED := Color("c8232c")
const DARK_RED := Color("8f1820")
const GREEN := Color("2f8f5b")
const DARK_GREEN := Color("1f6b45")
const GOLD := Palette.CLOCK
const CREAM := Kit.CREAM
const STEEL := Color("3a3f4c")
const WOOD := Color("7a4a2a")
const SNOW := Color("f2f6ff")
const LIT := Color("ffe08a")
## From the middle of one car to the next.
const GAP := 0.98
const WIDE := 0.32
const WRAPS: Array[Color] = [RED, GREEN, Color("2456a6"), Color("8b5fd6"), Color("ef7f2e"), Color("e05a9c")]
const RIBBONS: Array[Color] = [GOLD, CREAM, GOLD, CREAM, CREAM, GOLD]
## Where the smoke leaves, the driver stands and the lamp shines, from the middle of the engine.
const CHIMNEY := Vector3(0.3, 0.62, 0.0)
const DRIVER := Vector3(-0.33, 0.12, 0.0)
const LAMP := Vector3(0.56, 0.4, 0.0)

static var _glow: StandardMaterial3D


## For windows and lamps: they do not care about the night.
static func glow() -> StandardMaterial3D:
	if _glow == null:
		_glow = StandardMaterial3D.new()
		_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_glow.vertex_color_use_as_albedo = true
	return _glow


static func engine() -> Node3D:
	var node := Node3D.new()
	var kit := MeshKit.new()
	kit.ink = INK
	_chassis(kit, STEEL)
	# The boiler lies down, looking forward.
	kit.frame = Transform3D(Basis(Vector3.BACK, -PI / 2.0), Vector3(-0.14, 0.3, 0.0))
	kit.tube(Vector3.ZERO, 0.145, 0.145, 0.62, RED, 14)
	for band: float in [0.1, 0.3, 0.5]:
		kit.tube(Vector3(0, band, 0), 0.153, 0.153, 0.028, GOLD, 14)
	kit.tube(Vector3(0, 0.62, 0), 0.12, 0.1, 0.03, STEEL, 14)
	kit.frame = Transform3D.IDENTITY
	kit.tube(Vector3(0.3, 0.43, 0), 0.042, 0.042, 0.1, STEEL, 10)
	kit.tube(Vector3(0.3, 0.52, 0), 0.048, 0.088, 0.08, STEEL, 10)
	kit.tube(Vector3(0.3, 0.6, 0), 0.092, 0.092, 0.022, GOLD, 10)
	kit.ball(Vector3(0.1, 0.45, 0), Vector3(0.062, 0.06, 0.062), GOLD, 10, 6)
	# The cab, open at the sides so that the driver can be seen.
	kit.box(Vector3(-0.33, 0.12, 0), Vector3(0.3, 0.2, WIDE), RED)
	for post: Vector2 in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, -1), Vector2(1, 1)]:
		kit.box(Vector3(-0.33 + post.x * 0.13, 0.32, post.y * 0.14), Vector3(0.03, 0.3, 0.03), DARK_RED)
	kit.box(Vector3(-0.33, 0.62, 0), Vector3(0.4, 0.04, 0.42), GREEN)
	kit.box(Vector3(-0.33, 0.66, 0), Vector3(0.36, 0.045, 0.38), SNOW, Vector2(0.86, 0.8))
	# The plough, and the antlers of whoever is pulling a sleigh today.
	kit.box(Vector3(0.53, 0.03, 0), Vector3(0.18, 0.13, 0.32), GOLD, Vector2(0.25, 0.9))
	for side: float in [-1.0, 1.0]:
		kit.frame = Transform3D(Basis(Vector3.RIGHT, side * 0.62), Vector3(0.42, 0.42, side * 0.05))
		kit.box(Vector3.ZERO, Vector3(0.026, 0.24, 0.026), WOOD)
		kit.frame = Transform3D(Basis(Vector3.RIGHT, side * -0.25), Vector3(0.42, 0.52, side * 0.13))
		kit.box(Vector3.ZERO, Vector3(0.022, 0.13, 0.022), WOOD)
	kit.frame = Transform3D.IDENTITY
	node.add_child(kit.node())
	var light := MeshKit.new()
	light.ball(Vector3(0.53, 0.3, 0), Vector3.ONE * 0.058, Color("ff3b30"), 12, 8)
	light.ball(LAMP + Vector3(-0.06, 0.02, 0), Vector3.ONE * 0.05, Color("fff3c4"), 10, 6)
	node.add_child(light.node(glow()))
	return node


## Each car carries something else: presents, the tree, more presents, the largest panettone in town.
static func car(index: int) -> Node3D:
	var node := Node3D.new()
	var kit := MeshKit.new()
	kit.ink = INK
	var color: Color = [GREEN, RED, Color("2456a6"), GOLD][index % 4]
	_chassis(kit, STEEL)
	kit.box(Vector3(0, 0.12, 0), Vector3(0.8, 0.19, WIDE), color)
	kit.box(Vector3(0, 0.31, 0), Vector3(0.86, 0.035, WIDE + 0.05), CREAM if color == GOLD else GOLD)
	kit.ink = INK * 0.6
	for panel: int in 4:
		kit.box(Vector3(-0.285 + panel * 0.19, 0.155, 0), Vector3(0.14, 0.11, WIDE + 0.012), color.darkened(0.24))
	kit.ink = INK
	match index % 4:
		0, 2: _heap(kit, index)
		1: _tree(kit)
		3: _panettone(kit)
	node.add_child(kit.node())
	if index % 4 == 1:
		var star := MeshKit.new()
		star.ball(Vector3(0, 1.0, 0), Vector3.ONE * 0.055, LIT, 8, 5)
		node.add_child(star.node(glow()))
	return node


static func _chassis(kit: MeshKit, color: Color) -> void:
	kit.box(Vector3(0, 0.07, 0), Vector3(0.86, 0.05, 0.27), color)
	for axle: float in [-0.29, 0.0, 0.29]:
		for side: float in [-1.0, 1.0]:
			kit.frame = Transform3D(Basis(Vector3.RIGHT, PI / 2.0 * side), Vector3(axle, 0.08, side * 0.12))
			kit.tube(Vector3.ZERO, 0.08, 0.08, 0.035, STEEL, 12)
			kit.tube(Vector3(0, 0.035, 0), 0.04, 0.03, 0.012, GOLD, 8)
	kit.frame = Transform3D.IDENTITY


static func _heap(kit: MeshKit, seed_: int) -> void:
	var places: Array[Vector3] = [Vector3(-0.26, 0.34, 0.03), Vector3(0.0, 0.34, -0.04), Vector3(0.26, 0.34, 0.02), Vector3(-0.12, 0.52, 0.0), Vector3(0.15, 0.53, 0.0)]
	for index: int in places.size():
		var side := 0.2 + 0.03 * ((index * 7 + seed_ * 3) % 3)
		kit.frame = Transform3D(Basis(Vector3.UP, 0.5 * sin(index * 4.1 + seed_)), places[index])
		_wrap(kit, side, WRAPS[(index + seed_) % WRAPS.size()], RIBBONS[(index + seed_) % RIBBONS.size()])
	kit.frame = Transform3D.IDENTITY


static func _tree(kit: MeshKit) -> void:
	kit.tube(Vector3(0, 0.32, 0), 0.04, 0.04, 0.1, WOOD, 8)
	for tier: int in 4:
		kit.tube(Vector3(0, 0.4 + tier * 0.135, 0), 0.23 - tier * 0.045, 0.05 - tier * 0.012, 0.2, DARK_GREEN if tier % 2 == 0 else GREEN, 10)


static func _panettone(kit: MeshKit) -> void:
	kit.tube(Vector3(0, 0.33, 0), 0.19, 0.225, 0.22, DARK_RED, 14)
	kit.tube(Vector3(0, 0.38, 0), 0.208, 0.215, 0.05, CREAM, 14)
	kit.ball(Vector3(0, 0.55, 0), Vector3(0.245, 0.17, 0.245), Color("b06a2c"), 14, 7, 0)
	kit.ink = 0.0
	for fruit: int in 9:
		var around := fruit * 2.4
		var high := 0.35 + 0.1 * (fruit % 3)
		kit.ball(Vector3(0, 0.55, 0) + Vector3(cos(around) * 0.245 * cos(high * 2.2), 0.17 * sin(high * 2.2), sin(around) * 0.245 * cos(high * 2.2)), Vector3.ONE * 0.022, [RED, GREEN, GOLD][fruit % 3], 6, 4)


## A box with its ribbon and bow, standing on the ground.
static func _wrap(kit: MeshKit, side: float, color: Color, ribbon: Color) -> void:
	var tall := side * 0.82
	kit.box(Vector3.ZERO, Vector3(side, tall, side), color)
	kit.box(Vector3(0, tall * 0.8, 0), Vector3(side * 1.1, tall * 0.24, side * 1.1), color.lightened(0.12))
	var line := kit.ink
	kit.ink = line * 0.5
	kit.box(Vector3(0, -0.002, 0), Vector3(side * 0.2, tall * 1.06, side * 1.13), ribbon)
	kit.box(Vector3(0, -0.002, 0), Vector3(side * 1.13, tall * 1.06, side * 0.2), ribbon)
	kit.ink = line * 0.7
	for loop: float in [-1.0, 1.0]:
		kit.ball(Vector3(loop * side * 0.2, tall * 1.18, 0), Vector3(side * 0.2, side * 0.12, side * 0.11), ribbon, 8, 5)
	kit.ball(Vector3(0, tall * 1.16, 0), Vector3.ONE * side * 0.09, ribbon.darkened(0.15), 7, 4)
	kit.ink = line


## One present by itself. The golden one is larger and has a star instead of a bow.
static func gift(index: int, is_golden: bool) -> Node3D:
	var kit := MeshKit.new()
	kit.ink = INK
	if is_golden:
		_wrap(kit, 0.4, GOLD, RED)
		return kit.node()
	_wrap(kit, 0.29, WRAPS[posmod(index, WRAPS.size())], RIBBONS[posmod(index, RIBBONS.size())])
	return kit.node()


## One sleeper with its piece of rail, `long` units of track.
static func rail(long: float) -> ArrayMesh:
	var kit := MeshKit.new()
	kit.box(Vector3(0, 0.0, 0), Vector3(long * 0.42, 0.022, 0.42), WOOD)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0, 0.02, side * 0.115), Vector3(long * 1.04, 0.024, 0.03), Color("aab4c6"))
	return kit.build()
