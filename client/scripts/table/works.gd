class_name Works
extends RefCounted
## What was built on a street: one building that grows with each level and tells its kind by the
## shape. The roof has the colour of the owner, and the last level gets gold on the top.

const INK := 0.02
const WALL := Color("f7ecd2")
const SHADE := Color("e2cfa6")
const GLASS := Color("5fa8c4")
const DARK := Color("3a2a26")
const GOLD := Palette.CLOCK
## Height of one floor.
const FLOOR := 0.1
const LEAN := -0.72


## Upright, for a camera close to the ground, or leaning back with zero.
static func stand(works: Node3D, share: float) -> void:
	for building: Node in works.get_children():
		if building.get_child_count() > 1:
			(building.get_child(1) as Node3D).rotation.x = LEAN * (1.0 - share)


static func build(kind: String, level: int, color: Color) -> Node3D:
	var works := Node3D.new()
	# The lot lies flat, in the colour of the owner.
	var lot := MeshKit.new()
	lot.ink = INK
	lot.box(Vector3(0, 0.002, -0.05), Vector3(0.66, 0.014, 0.3), color.darkened(0.12))
	works.add_child(lot.node())
	var kit := MeshKit.new()
	match kind:
		"commercial": _shop(kit, level, color)
		"industrial": _plant(kit, level, color)
		"entertainment": _venue(kit, level, color)
		_: _homes(kit, level, color)
	# The camera looks from high above and would only see roofs, so the building leans back like
	# the page of a pop-up book.
	var building := kit.node()
	building.rotation.x = LEAN
	building.position = Vector3(0, 0.03, 0.02)
	works.add_child(building)
	return works


## A house, then two, then a block of flats between them.
static func _homes(kit: MeshKit, level: int, color: Color) -> void:
	match level:
		1: _house(kit, Vector3(0, 0.0, 0), 0.34, 1, color)
		2:
			_house(kit, Vector3(-0.15, 0.0, 0.01), 0.25, 1, color)
			_house(kit, Vector3(0.13, 0.0, -0.02), 0.27, 2, color)
		_:
			_house(kit, Vector3(-0.2, 0.0, 0.04), 0.2, 1, color)
			_tower(kit, Vector3(0.07, 0.0, -0.02), Vector2(0.32, 0.24), 3, WALL, color)
			_crown(kit, Vector3(0.07, 0.0 + FLOOR * 3.0 + 0.035, -0.02))


## Awning over the door, one more floor each time, and the sign at the end.
static func _shop(kit: MeshKit, level: int, color: Color) -> void:
	_tower(kit, Vector3(0, 0.0, -0.03), Vector2(0.44, 0.22), level, SHADE, color)
	kit.ink = INK * 0.6
	for stripe: int in 5:
		kit.box(Vector3(-0.176 + stripe * 0.088, 0.115, 0.115), Vector3(0.088, 0.03, 0.09), color if stripe % 2 == 0 else Kit.CREAM)
	if level == 3:
		_crown(kit, Vector3(0, 0.0 + FLOOR * 3.0 + 0.035, -0.03))


## Saw roofs and one more chimney each time.
static func _plant(kit: MeshKit, level: int, color: Color) -> void:
	var sheds := mini(level + 1, 3)
	var wide := 0.54 / sheds
	kit.ink = INK
	kit.box(Vector3(0, 0.0, 0.02), Vector3(0.54, 0.13, 0.26), SHADE)
	for shed: int in sheds:
		kit.roof(Vector3(-0.27 + wide * (shed + 0.5), 0.154, 0.02), Vector3(wide, 0.09, 0.28), color)
	for chimney: int in level:
		var at := Vector3(0.2 - chimney * 0.17, 0.12, -0.11)
		kit.ink = INK * 0.8
		kit.tube(at, 0.04, 0.032, 0.2 + chimney * 0.07, Color("b5402c"), 10)
		kit.ink = INK * 0.5
		kit.tube(at + Vector3(0, 0.2 + chimney * 0.07, 0), 0.042, 0.042, 0.03, GOLD if level == 3 else Kit.CREAM, 10)
	kit.ink = INK * 0.4
	for window: int in 4:
		kit.box(Vector3(-0.19 + window * 0.127, 0.06, 0.152), Vector3(0.07, 0.05, 0.008), GLASS)


## A stage with lights, then a hall, then a dome.
static func _venue(kit: MeshKit, level: int, color: Color) -> void:
	var tall := 0.1 + 0.055 * level
	kit.ink = INK
	kit.box(Vector3(0, 0.0, -0.02), Vector3(0.46, tall, 0.24), color)
	kit.box(Vector3(0, 0.0, 0.09), Vector3(0.3, tall * 0.62, 0.06), WALL)
	kit.box(Vector3(0, 0.0 + tall * 0.62, 0.1), Vector3(0.38, 0.045, 0.09), GOLD)
	kit.ink = 0.0
	for light: int in 5:
		kit.ball(Vector3(-0.15 + light * 0.075, 0.046 + tall * 0.62, 0.15), Vector3.ONE * 0.014, Kit.CREAM, 6, 4)
	kit.ink = INK * 0.4
	kit.box(Vector3(0, 0.0, 0.122), Vector3(0.1, tall * 0.42, 0.008), DARK)
	kit.ink = INK
	if level >= 2:
		kit.ball(Vector3(0, 0.0 + tall, -0.02), Vector3(0.17, 0.11, 0.11), Kit.CREAM if level == 2 else color.lightened(0.3), 14, 8, 0)
	if level == 3:
		_crown(kit, Vector3(0, 0.0 + tall + 0.1, -0.02))


static func _house(kit: MeshKit, at: Vector3, side: float, floors: int, color: Color) -> void:
	var tall := FLOOR * floors
	kit.ink = INK
	kit.box(at, Vector3(side, tall, side * 0.74), WALL)
	kit.roof(at + Vector3(0, tall, 0), Vector3(side * 1.2, side * 0.42, side * 0.98), color)
	kit.ink = INK * 0.4
	var front := at.z + side * 0.37
	kit.box(Vector3(at.x, at.y, front), Vector3(side * 0.2, 0.075, 0.008), DARK)
	for window: float in [-1.0, 1.0]:
		for level: int in floors:
			kit.box(Vector3(at.x + window * side * 0.31, at.y + 0.045 + level * FLOOR, front), Vector3(side * 0.18, 0.045, 0.008), GLASS)


static func _tower(kit: MeshKit, at: Vector3, side: Vector2, floors: int, wall: Color, color: Color) -> void:
	kit.ink = INK
	kit.box(at, Vector3(side.x, FLOOR * floors, side.y), wall)
	kit.box(at + Vector3(0, FLOOR * floors, 0), Vector3(side.x + 0.05, 0.035, side.y + 0.05), color)
	kit.ink = INK * 0.4
	for level: int in floors:
		for window: int in 3:
			kit.box(at + Vector3((window - 1) * side.x * 0.29, 0.042 + level * FLOOR, side.y / 2.0), Vector3(side.x * 0.19, 0.05, 0.008), GLASS)


## The gold on the top of the last level.
static func _crown(kit: MeshKit, at: Vector3) -> void:
	kit.ink = INK * 0.8
	kit.tube(at, 0.055, 0.045, 0.03, GOLD, 10)
	kit.ball(at + Vector3(0, 0.065, 0), Vector3.ONE * 0.042, GOLD, 10, 6)
