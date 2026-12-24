class_name Builder
extends RefCounted
## Pieces of city shared by the scenery and the lots. Solid parts and glass go to two meshes,
## so a whole neighbourhood costs two draw calls.

const CONCRETE := Color("e9e2d0")
const ROOF := Color("d0603a")
const LEAF := Color("4f9d54")
const LEAF_DARK := Color("2f7a55")
const TRUNK := Color("6d4a35")
const STEEL := Color("a9b4c4")

var solid := MeshKit.new()
var glass := MeshKit.new()
var random := RandomNumberGenerator.new()
var _base := Transform3D.IDENTITY


func _init(seed_value: int, base := Transform3D.IDENTITY) -> void:
	random.seed = seed_value
	_base = base
	at(Vector3.ZERO)


## Following pieces are placed from here, turned by `turn` radians.
func at(origin: Vector3, turn := 0.0) -> Builder:
	solid.frame = _base * Transform3D(Basis(Vector3.UP, turn), origin)
	glass.frame = solid.frame
	return self


func nodes() -> Array[MeshInstance3D]:
	var result: Array[MeshInstance3D] = [solid.node()]
	if not glass.is_empty():
		result.append(glass.node(MeshKit.glass()))
	return result


## Rows of panes on a wall that faces the camera at depth `z`.
func panes(left: float, bottom: float, z: float, columns: int, floors: int, step: Vector2, pane: Vector2) -> void:
	for row: int in floors:
		for column: int in columns:
			var x := left + column * step.x
			var y := bottom + row * step.y
			glass.quad(Vector3(x, y, z), Vector3(x + pane.x, y, z), Vector3(x + pane.x, y + pane.y, z), Vector3(x, y + pane.y, z), Color.WHITE)


func house(size: Vector3, wall: Color, roof := ROOF) -> void:
	solid.box(Vector3.ZERO, size, wall)
	solid.roof(Vector3(0, size.y, 0), Vector3(size.x * 1.14, size.y * 0.5, size.z * 1.14), roof, size.x * 0.28)
	solid.box(Vector3(-size.x * 0.2, 0, size.z / 2.0), Vector3(size.x * 0.2, size.y * 0.62, 0.04), TRUNK)
	panes(size.x * 0.06, size.y * 0.32, size.z / 2.0 + 0.02, 1, 1, Vector2.ONE, Vector2(size.x * 0.28, size.y * 0.32))


## Two floors, a garage with a barred gate and a tiled awning, as in the old workers' districts.
func townhouse(width: float, wall: Color) -> void:
	solid.box(Vector3.ZERO, Vector3(width, 1.9, 1.4), wall)
	solid.box(Vector3(0, 1.9, 0), Vector3(width * 1.04, 0.1, 1.46), wall.darkened(0.2))
	solid.box(Vector3(0, 0.98, 0.85), Vector3(width * 0.98, 0.07, 0.5), ROOF)
	solid.box(Vector3(0, 0, 1.0), Vector3(width * 0.94, 0.72, 0.03), Palette.SLATE)
	for bar: int in 4:
		solid.box(Vector3(0, 0.1 + bar * 0.17, 1.03), Vector3(width * 0.94, 0.08, 0.02), Palette.PAPER)
	panes(-width * 0.34, 1.2, 0.72, 2, 1, Vector2(width * 0.42, 1), Vector2(width * 0.26, 0.42))


func shop(width: float, floors: int, wall: Color, sign_color: Color) -> void:
	var height := 0.85 + floors * 0.75
	solid.box(Vector3.ZERO, Vector3(width, height, 1.6), wall)
	solid.box(Vector3(0, 0.78, 0.84), Vector3(width * 0.98, 0.34, 0.12), sign_color)
	solid.box(Vector3(0, 0.62, 1.02), Vector3(width, 0.05, 0.5), sign_color.darkened(0.25))
	panes(-width * 0.44, 0.08, 0.82, 2, 1, Vector2(width * 0.46, 1), Vector2(width * 0.4, 0.52))
	panes(-width * 0.38, 1.26, 0.82, 3, floors, Vector2(width * 0.28, 0.72), Vector2(width * 0.18, 0.4))


func tower(floors: int, size: Vector2, wall: Color, balconies := false) -> void:
	var height := floors * 0.5 + 0.5
	solid.box(Vector3.ZERO, Vector3(size.x, height, size.y), wall)
	solid.box(Vector3(size.x * 0.1, height, 0), Vector3(size.x * 0.5, 0.45, size.y * 0.5), wall.darkened(0.18))
	var columns := maxi(2, int(size.x / 0.5))
	var step := size.x / columns
	panes(-size.x / 2.0 + step * 0.18, 0.55, size.y / 2.0 + 0.012, columns, floors, Vector2(step, 0.5), Vector2(step * 0.62, 0.3))
	for level: int in floors:
		if balconies:
			solid.box(Vector3(-size.x * 0.22, 0.42 + level * 0.5, size.y / 2.0 + 0.12), Vector3(size.x * 0.46, 0.13, 0.26), wall.lightened(0.35))
		elif level % 2 == 0:
			solid.box(Vector3(0, 0.44 + level * 0.5, size.y / 2.0 + 0.02), Vector3(size.x * 1.01, 0.05, 0.05), wall.darkened(0.25))


func tree(size := 1.0, leaf := LEAF) -> void:
	solid.tube(Vector3.ZERO, 0.1 * size, 0.07 * size, 0.9 * size, TRUNK, 6)
	solid.ball(Vector3(0, 1.35 * size, 0), Vector3(0.72, 0.62, 0.66) * size, leaf, 8, 5)
	solid.ball(Vector3(-0.42 * size, 1.05 * size, 0.2 * size), Vector3(0.44, 0.38, 0.42) * size, leaf.darkened(0.14), 7, 4)
	solid.ball(Vector3(0.45 * size, 1.12 * size, -0.05 * size), Vector3(0.42, 0.36, 0.4) * size, leaf.lightened(0.12), 7, 4)


func palm(height: float) -> void:
	solid.tube(Vector3.ZERO, 0.11, 0.07, height, TRUNK.lightened(0.2), 6)
	for blade: int in 8:
		var direction := Vector3.BACK.rotated(Vector3.UP, TAU * blade / 8.0)
		var root := Vector3(0, height, 0)
		var tip := root + direction * 0.95 + Vector3(0, -0.28, 0)
		var middle := root + direction * 0.5 + Vector3(0, 0.22, 0)
		var across := direction.cross(Vector3.UP) * 0.13
		for flip: int in 2:
			var edge := across if flip == 0 else -across
			solid.quad(root, middle - edge, tip, middle + edge, LEAF_DARK if blade % 2 == 0 else LEAF)


func pole(height := 3.0) -> void:
	solid.box(Vector3.ZERO, Vector3(0.1, height, 0.1), Palette.SLATE)
	solid.box(Vector3(0, height - 0.35, 0), Vector3(1.0, 0.07, 0.07), Palette.SLATE)
	solid.box(Vector3(0.18, height - 0.85, 0.06), Vector3(0.2, 0.34, 0.2), Palette.NEUTRAL)


## Sagging cable between two points, in the current frame.
func cable(from: Vector3, to: Vector3, sag := 0.25) -> void:
	var previous := from
	for step: int in range(1, 7):
		var share := step / 6.0
		var next := from.lerp(to, share) - Vector3(0, sin(PI * share) * sag, 0)
		var up := Vector3(0, 0.035, 0)
		solid.quad(previous, next, next + up, previous + up, Palette.INK)
		previous = next


## Half cylinder along X, open below: arcade roofs and the bus terminal.
func vault(length: float, radius: float, base: float, ribs: int, skin: Color, rib: Color) -> void:
	for step: int in 8:
		var from := PI * step / 8.0
		var to := PI * (step + 1) / 8.0
		var a := Vector3(0, base + sin(from) * radius, cos(from) * radius)
		var b := Vector3(0, base + sin(to) * radius, cos(to) * radius)
		var half := Vector3(length / 2.0, 0, 0)
		if step % 2 == 0 or skin.a > 0.99:
			solid.quad(a - half, a + half, b + half, b - half, skin)
			solid.quad(b - half, b + half, a + half, a - half, skin.darkened(0.3))
		for index: int in ribs:
			var x := -length / 2.0 + length * index / (ribs - 1)
			var wide := Vector3(0.07, 0, 0)
			var out := Vector3(x, 0, 0)
			solid.quad(a * 1.02 + out - wide, a * 1.02 + out + wide, b * 1.02 + out + wide, b * 1.02 + out - wide, rib)
	for index: int in ribs:
		var x := -length / 2.0 + length * index / (ribs - 1)
		for side: float in [-radius, radius]:
			solid.box(Vector3(x, 0, side), Vector3(0.12, base, 0.12), rib)
