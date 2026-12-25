class_name Centerpiece
extends RefCounted
## What stands on the board besides people: the old station with the clock tower in the middle,
## the two decks and the houses. Everything with a line of ink around it.

const INK := 0.03
const WALL := Color("eac67c")
const CREAM := Color("f4e3bd")
const TILES := Color("c4532f")
const BRICK := Color("b5402c")
const LEAF := Color("6f9a4a")
const LEAF_DARK := Color("557f3d")
const GROUND := Color("cdbfa5")
const GRASS := Color("a9b884")
const DARK := Color("3a2a26")
const STEEL := Color("6a6064")
const ROOF := Color("7a5a45")
const DECK := Vector2(0.92, 1.24)
const DECK_TALL := 0.2


## The square of the station: pool in front, clock tower, a train arriving and some trees.
static func city() -> MeshKit:
	var kit := MeshKit.new()
	kit.ink = INK
	kit.box(Vector3.ZERO, Vector3(4.7, 0.03, 1.95), GROUND)
	kit.ink = 0.0
	kit.box(Vector3(1.72, 0.03, -0.55), Vector3(1.2, 0.01, 0.8), GRASS)
	_pool(kit)
	_station(kit)
	_tower(kit)
	_train(kit)
	for spot: Vector3 in [Vector3(1.5, 0.04, -0.7), Vector3(2.0, 0.04, -0.52)]:
		_cottage(kit, spot, 0.4)
	for tree: Vector3 in [Vector3(-2.15, 0.03, -0.5), Vector3(-2.18, 0.03, 0.4), Vector3(-1.9, 0.03, 0.56), Vector3(1.55, 0.03, -0.02), Vector3(1.88, 0.03, 0.04), Vector3(2.16, 0.03, -0.1)]:
		_tree(kit, tree)
	return kit


static func _pool(kit: MeshKit) -> void:
	kit.ink = INK * 0.7
	kit.box(Vector3(-0.65, 0.03, 0.62), Vector3(1.9, 0.025, 0.46), CREAM)
	kit.ink = 0.0
	kit.box(Vector3(-0.65, 0.05, 0.62), Vector3(1.76, 0.012, 0.34), Color("4d93b8"))
	kit.box(Vector3(-0.95, 0.056, 0.56), Vector3(0.6, 0.01, 0.025), Color("a9d6e6"))
	kit.box(Vector3(-0.35, 0.056, 0.68), Vector3(0.8, 0.01, 0.025), Color("a9d6e6"))


static func _station(kit: MeshKit) -> void:
	kit.ink = INK
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(-0.72 + side * 0.72, 0.03, -0.3), Vector3(0.86, 0.52, 0.6), WALL)
		kit.roof(Vector3(-0.72 + side * 0.72, 0.55, -0.3), Vector3(0.98, 0.2, 0.74), TILES, 0.26)
	kit.box(Vector3(-0.72, 0.03, -0.22), Vector3(0.62, 0.7, 0.66), WALL)
	kit.roof(Vector3(-0.72, 0.73, -0.22), Vector3(0.76, 0.24, 0.82), TILES, 0.34)
	kit.ink = INK * 0.45
	for window: int in 3:
		for side: float in [-1.0, 1.0]:
			kit.box(Vector3(-0.72 + side * (0.48 + window * 0.23), 0.16, 0.005), Vector3(0.12, 0.26, 0.015), DARK)
		kit.box(Vector3(-0.9 + window * 0.18, 0.04, 0.11), Vector3(0.13, 0.4, 0.015), DARK)
	kit.box(Vector3(-0.72, 0.54, 0.115), Vector3(0.54, 0.13, 0.015), CREAM)
	kit.ink = 0.0
	kit.box(Vector3(-0.83, 0.57, 0.13), Vector3(0.2, 0.075, 0.01), Palette.STRIKE)
	kit.box(Vector3(-0.61, 0.57, 0.13), Vector3(0.2, 0.075, 0.01), Color("2f8f5b"))


static func _tower(kit: MeshKit) -> void:
	kit.ink = INK
	kit.box(Vector3(0.92, 0.03, -0.3), Vector3(0.52, 0.2, 0.52), CREAM)
	kit.box(Vector3(0.92, 0.23, -0.3), Vector3(0.36, 0.66, 0.36), BRICK)
	kit.box(Vector3(0.92, 0.89, -0.3), Vector3(0.48, 0.05, 0.48), CREAM)
	kit.box(Vector3(0.92, 0.94, -0.3), Vector3(0.4, 0.34, 0.4), BRICK)
	kit.box(Vector3(0.92, 1.28, -0.3), Vector3(0.5, 0.05, 0.5), CREAM)
	kit.box(Vector3(0.92, 1.33, -0.3), Vector3(0.42, 0.3, 0.42), ROOF, Vector2(0.12, 0.12))
	kit.ink = INK * 0.45
	kit.box(Vector3(0.92, 0.97, -0.095), Vector3(0.28, 0.28, 0.012), Palette.PAPER)
	for slit: int in 2:
		kit.box(Vector3(0.92, 0.34 + slit * 0.27, -0.115), Vector3(0.08, 0.16, 0.012), DARK)
	kit.ink = 0.0
	kit.box(Vector3(0.92, 1.1, -0.08), Vector3(0.026, 0.11, 0.01), Palette.INK)
	kit.box(Vector3(0.96, 1.09, -0.08), Vector3(0.09, 0.026, 0.01), Palette.INK)


static func _train(kit: MeshKit) -> void:
	kit.frame = Transform3D(Basis(Vector3.UP, -0.42), Vector3(1.2, 0.03, 0.52))
	kit.ink = 0.0
	for sleeper: int in 15:
		kit.box(Vector3(-1.12 + sleeper * 0.16, 0.0, 0.0), Vector3(0.05, 0.015, 0.34), Color("6b4a32"))
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0, 0.015, side * 0.1), Vector3(2.36, 0.022, 0.028), Palette.INK)
	kit.ink = INK
	kit.box(Vector3(0.46, 0.07, 0), Vector3(0.8, 0.22, 0.28), BRICK)
	kit.box(Vector3(0.46, 0.29, 0), Vector3(0.86, 0.07, 0.34), STEEL, Vector2(0.94, 0.6))
	kit.ink = INK * 0.45
	for window: int in 4:
		kit.box(Vector3(0.19 + window * 0.18, 0.15, 0.142), Vector3(0.1, 0.09, 0.01), CREAM)
	kit.frame = Transform3D.IDENTITY


static func _cottage(kit: MeshKit, at: Vector3, side: float) -> void:
	kit.ink = INK * 0.8
	kit.box(at, Vector3(side, side * 0.5, side * 0.7), CREAM)
	kit.roof(at + Vector3(0, side * 0.5, 0), Vector3(side * 1.16, side * 0.42, side * 0.9), TILES)
	kit.ink = 0.0
	for window: float in [-1.0, 1.0]:
		kit.box(at + Vector3(side * 0.22 * window, side * 0.16, side * 0.35), Vector3(side * 0.16, side * 0.2, 0.01), DARK)


static func _tree(kit: MeshKit, at: Vector3) -> void:
	kit.ink = INK * 0.6
	kit.box(at, Vector3(0.05, 0.16, 0.05), Color("6b4a32"))
	kit.ink = INK * 0.9
	kit.ball(at + Vector3(0, 0.3, 0), Vector3(0.19, 0.18, 0.19), LEAF, 9, 5)
	kit.ink = 0.0
	kit.ball(at + Vector3(0.05, 0.24, 0.05), Vector3(0.15, 0.13, 0.155), LEAF_DARK, 8, 4)


## A stack of cards lying on the board, with the name of what comes out of it.
static func deck(color: Color, word: String) -> Node3D:
	var kit := MeshKit.new()
	kit.ink = INK
	kit.box(Vector3.ZERO, Vector3(DECK.x, DECK_TALL, DECK.y), Palette.PAPER)
	kit.ink = 0.0
	for sheet: int in 3:
		kit.box(Vector3(0, 0.045 + sheet * 0.045, 0), Vector3(DECK.x + 0.006, 0.008, DECK.y + 0.006), Color("b9a98a"))
	kit.box(Vector3(0, DECK_TALL, 0), Vector3(DECK.x - 0.09, 0.006, DECK.y - 0.09), color)
	for bar: float in [-1.0, 1.0]:
		for line: int in 2:
			kit.box(Vector3(0, DECK_TALL + 0.006, bar * (0.25 + line * 0.075)), Vector3(DECK.x - 0.09, 0.003, 0.026), Palette.PAPER)
	var pile := kit.node()
	var label := Label3D.new()
	label.text = word.to_upper()
	label.font = Kit.LETTERS
	label.font_size = 96
	label.outline_size = 0
	label.pixel_size = 0.0021
	label.modulate = Palette.PAPER
	label.shaded = false
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	label.rotation.x = -PI / 2.0
	label.position.y = DECK_TALL + 0.014
	pile.add_child(label)
	return pile


static func house(color: Color) -> MeshKit:
	var kit := MeshKit.new()
	kit.ink = 0.014
	kit.box(Vector3.ZERO, Vector3(0.17, 0.12, 0.17), color.lightened(0.35))
	kit.roof(Vector3(0, 0.12, 0), Vector3(0.2, 0.13, 0.22), color)
	kit.ink = 0.0
	kit.box(Vector3(0, 0.0, 0.086), Vector3(0.05, 0.075, 0.006), Palette.INK)
	return kit
