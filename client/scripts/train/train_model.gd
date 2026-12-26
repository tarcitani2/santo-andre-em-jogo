class_name TrainModel
extends RefCounted
## The shapes of the Christmas train: the red and steel one that crosses the city every day, dressed
## for the party, in the same paper and ink as the board. Every piece looks along X and stands on the rail, with the origin in the middle of its foot.

const INK := 0.016
const RED := Color("c8232c")
const DARK_RED := Color("8f1820")
const GREEN := Color("2f8f5b")
const DARK_GREEN := Color("1f6b45")
const GOLD := Palette.CLOCK
const CREAM := Kit.CREAM
const STEEL := Color("9aa2ae")
const PALE := Color("ced4dc")
const SKIRT := Color("2b2f3a")
const GLASS := Color("10141c")
const BODY: Array[Color] = [SKIRT, STEEL, RED, PALE, RED, RED]
const WOOD := Color("7a4a2a")
const SNOW := Color("f2f6ff")
const LIT := Color("ffe08a")
## From the middle of one car to the next.
const GAP := 0.98
const WRAPS: Array[Color] = [RED, GREEN, Color("2456a6"), Color("8b5fd6"), Color("ef7f2e"), Color("e05a9c")]
const RIBBONS: Array[Color] = [GOLD, CREAM, GOLD, CREAM, CREAM, GOLD]
## Where the wire is touched, the middle of the windscreen and the lamps, from the middle of the
## first car.
const PANTOGRAPH := Vector3(-0.22, 0.755, 0.0)
const DRIVER := Vector3(0.523, 0.327, 0.0)
const LAMP := Vector3(0.56, 0.15, 0.0)
const LAMP_WIDE := 0.1

static var _glow: StandardMaterial3D


## For windows and lamps: they do not care about the night.
static func glow() -> StandardMaterial3D:
	if _glow == null:
		_glow = StandardMaterial3D.new()
		_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_glow.vertex_color_use_as_albedo = true
	return _glow


## Half of the section of a car, from the foot of the side to the middle of the roof: (z, y).
const SECTION: Array[Vector2] = [Vector2(0.15, 0.07), Vector2(0.168, 0.12), Vector2(0.17, 0.25), Vector2(0.17, 0.4), Vector2(0.165, 0.435), Vector2(0.13, 0.5), Vector2(0.06, 0.535)]
## The same points on the way to the nose and on the nose itself: (x, z).
const CHEEK: Array[Vector2] = [Vector2(0.42, 0.148), Vector2(0.44, 0.165), Vector2(0.44, 0.167), Vector2(0.36, 0.163), Vector2(0.34, 0.155), Vector2(0.27, 0.12), Vector2(0.21, 0.058)]
const NOSE: Array[Vector2] = [Vector2(0.54, 0.12), Vector2(0.56, 0.135), Vector2(0.565, 0.135), Vector2(0.47, 0.125), Vector2(0.44, 0.12), Vector2(0.36, 0.09), Vector2(0.29, 0.05)]


## The first car: a slanted windscreen, the name under it and somebody driving.
static func engine() -> Node3D:
	var node := Node3D.new()
	var kit := MeshKit.new()
	kit.ink = INK
	_bogies(kit)
	var rear := _ring(-0.46)
	var waist := _ring(0.13)
	kit.loft([rear, waist], _livery(BODY))
	kit.cap(rear, [SKIRT, STEEL, STEEL, STEEL, RED, RED], false)
	var nose := _bent_ring(NOSE)
	kit.loft([waist, _bent_ring(CHEEK), nose], _livery([SKIRT, RED, RED, RED, RED, RED]))
	kit.cap(nose, [SKIRT, GLASS, GLASS, GLASS, RED, RED], true)
	# The bumpers and the coupler.
	kit.box(Vector3(0.55, 0.055, 0), Vector3(0.09, 0.07, 0.29), RED)
	kit.box(Vector3(0.6, 0.06, 0), Vector3(0.09, 0.045, 0.07), SKIRT)
	kit.ink = INK * 0.6
	_door(kit, -0.3)
	_door(kit, -0.02)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.235, 0.15, side * 0.163), Vector3(0.09, 0.27, 0.014), DARK_RED)
	kit.ink = INK
	_pantograph(kit)
	_hat(kit)
	for side: float in [-1.0, 1.0]:
		_wreath(kit, Vector3(0.235, 0.3, side * 0.18))
	_garland(kit, -0.44, 0.2)
	node.add_child(kit.node())
	var light := MeshKit.new()
	_panes(light, [-0.16])
	_door_panes(light, -0.3)
	_door_panes(light, -0.02)
	for side: float in [-1.0, 1.0]:
		light.ball(Vector3(LAMP.x, LAMP.y, side * LAMP_WIDE), Vector3(0.02, 0.026, 0.034), Color("fff3c4"), 10, 6)
	light.box(Vector3(0.42, 0.455, 0), Vector3(0.012, 0.028, 0.13), LIT)
	node.add_child(light.node(glow()))
	node.add_child(_name(Transform3D(Basis(Vector3.FORWARD, Vector3.UP, Vector3.RIGHT), Vector3(0.578, 0.18, 0)), 0.0011, CREAM))
	for side: float in [-1.0, 1.0]:
		node.add_child(_name(Transform3D(Basis(Vector3(side, 0, 0), Vector3.UP, Vector3(0, 0, side)), Vector3(-0.16, 0.185, side * 0.174)), 0.0005, DARK_RED))
	return node


## Each car carries something else on the roof: presents, the tree, more presents, the largest
## panettone in town.
static func car(index: int) -> Node3D:
	var node := Node3D.new()
	var kit := MeshKit.new()
	kit.ink = INK
	_bogies(kit)
	var rear := _ring(-0.46)
	var front := _ring(0.46)
	kit.loft([rear, front], _livery(BODY))
	for is_front: bool in [false, true]:
		kit.cap(front if is_front else rear, [SKIRT, STEEL, STEEL, STEEL, RED, RED], is_front)
	kit.box(Vector3(-0.49, 0.12, 0), Vector3(0.07, 0.34, 0.2), SKIRT)
	kit.ink = INK * 0.6
	for door: float in [-0.29, 0.0, 0.29]:
		_door(kit, door)
	kit.ink = INK
	_garland(kit, -0.44, 0.44)
	kit.frame = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.86), Vector3(0, 0.25, 0))
	match index % 4:
		0, 2: _heap(kit, index)
		1: _tree(kit)
		3: _panettone(kit)
	kit.frame = Transform3D.IDENTITY
	node.add_child(kit.node())
	var light := MeshKit.new()
	_panes(light, [-0.145, 0.145])
	for door: float in [-0.29, 0.0, 0.29]:
		_door_panes(light, door)
	if index % 4 == 1:
		light.ball(Vector3(0, 1.1, 0), Vector3.ONE * 0.055, LIT, 8, 5)
	node.add_child(light.node(glow()))
	return node


static func _ring(x: float) -> PackedVector3Array:
	var ring := PackedVector3Array()
	for point: Vector2 in SECTION:
		ring.append(Vector3(x, point.y, point.x))
	return _mirrored(ring)


static func _bent_ring(shape: Array[Vector2]) -> PackedVector3Array:
	var ring := PackedVector3Array()
	for index: int in SECTION.size():
		ring.append(Vector3(shape[index].x, SECTION[index].y, shape[index].y))
	return _mirrored(ring)


static func _mirrored(half: PackedVector3Array) -> PackedVector3Array:
	var ring := half.duplicate()
	for index: int in range(half.size() - 1, -1, -1):
		ring.append(half[index] * Vector3(1, 1, -1))
	return ring


## The colours of one side, over the roof and down the other.
static func _livery(half: Array[Color]) -> Array[Color]:
	var all := half.duplicate()
	all.append(half[-1])
	for index: int in range(half.size() - 1, -1, -1):
		all.append(half[index])
	return all


static func _bogies(kit: MeshKit) -> void:
	for bogie: float in [-0.3, 0.27]:
		kit.box(Vector3(bogie, 0.045, 0), Vector3(0.27, 0.05, 0.25), SKIRT)
		for axle: float in [-0.08, 0.08]:
			for side: float in [-1.0, 1.0]:
				kit.frame = Transform3D(Basis(Vector3.RIGHT, PI / 2.0 * side), Vector3(bogie + axle, 0.06, side * 0.1))
				kit.tube(Vector3.ZERO, 0.058, 0.058, 0.035, STEEL, 12)
		kit.frame = Transform3D.IDENTITY


## Two leaves with a line between them, on both sides.
static func _door(kit: MeshKit, x: float) -> void:
	kit.box(Vector3(x, 0.105, 0), Vector3(0.135, 0.305, 0.352), PALE)
	for leaf: float in [-0.03, 0.03]:
		kit.box(Vector3(x + leaf, 0.115, 0), Vector3(0.052, 0.28, 0.36), RED)


static func _door_panes(light: MeshKit, x: float) -> void:
	for leaf: float in [-0.03, 0.03]:
		light.box(Vector3(x + leaf, 0.245, 0), Vector3(0.032, 0.12, 0.365), LIT)


static func _panes(light: MeshKit, places: Array[float]) -> void:
	for x: float in places:
		light.box(Vector3(x, 0.272, 0), Vector3(0.105, 0.1, 0.352), LIT)


static func _pantograph(kit: MeshKit) -> void:
	kit.ink = INK * 0.5
	kit.box(Vector3(-0.27, 0.535, 0), Vector3(0.2, 0.03, 0.16), SKIRT)
	kit.frame = Transform3D(Basis(Vector3.BACK, 0.95), Vector3(-0.2, 0.555, 0))
	kit.box(Vector3.ZERO, Vector3(0.018, 0.16, 0.05), PALE)
	kit.frame = Transform3D(Basis(Vector3.BACK, -0.8), Vector3(-0.33, 0.645, 0))
	kit.box(Vector3.ZERO, Vector3(0.016, 0.14, 0.04), PALE)
	kit.frame = Transform3D.IDENTITY
	kit.box(PANTOGRAPH - Vector3(0, 0.02, 0), Vector3(0.05, 0.02, 0.3), SKIRT)
	kit.ink = INK


## The hat of Santa Claus, falling backwards with the wind.
static func _hat(kit: MeshKit) -> void:
	kit.frame = Transform3D(Basis(Vector3.BACK, 0.16), Vector3(0.17, 0.52, 0))
	kit.tube(Vector3.ZERO, 0.13, 0.13, 0.05, SNOW, 12)
	kit.tube(Vector3(0, 0.05, 0), 0.112, 0.075, 0.09, RED, 12)
	kit.frame = Transform3D(Basis(Vector3.BACK, 0.85), Vector3(0.145, 0.65, 0))
	kit.tube(Vector3.ZERO, 0.075, 0.03, 0.13, RED, 10)
	kit.frame = Transform3D.IDENTITY
	kit.ball(Vector3(0.03, 0.75, 0), Vector3.ONE * 0.048, SNOW, 10, 6)


static func _wreath(kit: MeshKit, at: Vector3) -> void:
	kit.ink = INK * 0.45
	for leaf: int in 9:
		var around := TAU * leaf / 9.0
		kit.ball(at + Vector3(cos(around), sin(around), 0) * 0.052, Vector3(0.028, 0.028, 0.016), GREEN if leaf % 2 == 0 else DARK_GREEN, 6, 4)
	for loop: float in [-1.0, 1.0]:
		kit.ball(at + Vector3(loop * 0.02, -0.055, signf(at.z) * 0.012), Vector3(0.022, 0.015, 0.01), GOLD, 6, 4)
	kit.ink = INK


## Green along both edges of the roof. The string of lights hangs on it.
static func _garland(kit: MeshKit, from: float, to: float) -> void:
	kit.ink = INK * 0.45
	var tufts := int((to - from) / 0.06)
	for side: float in [-1.0, 1.0]:
		for tuft: int in tufts + 1:
			var x := lerpf(from, to, float(tuft) / tufts)
			kit.ball(Vector3(x, 0.455 + 0.012 * sin(tuft * 2.1), side * 0.168), Vector3(0.04, 0.026, 0.024), GREEN if tuft % 2 == 0 else DARK_GREEN, 6, 4)
	kit.ink = INK


static func _name(place: Transform3D, scale: float, color: Color) -> Label3D:
	var label := Label3D.new()
	label.text = "CPTÊMI"
	label.font = Kit.UPRIGHT
	label.font_size = 80
	label.outline_size = 0
	label.pixel_size = scale
	label.modulate = color
	label.transform = place
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return label


static func _heap(kit: MeshKit, seed_: int) -> void:
	var stand := kit.frame
	var places: Array[Vector3] = [Vector3(-0.26, 0.34, 0.03), Vector3(0.0, 0.34, -0.04), Vector3(0.26, 0.34, 0.02), Vector3(-0.12, 0.52, 0.0), Vector3(0.15, 0.53, 0.0)]
	for index: int in places.size():
		var side := 0.2 + 0.03 * ((index * 7 + seed_ * 3) % 3)
		kit.frame = stand * Transform3D(Basis(Vector3.UP, 0.5 * sin(index * 4.1 + seed_)), places[index])
		_wrap(kit, side, WRAPS[(index + seed_) % WRAPS.size()], RIBBONS[(index + seed_) % RIBBONS.size()])
	kit.frame = stand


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
