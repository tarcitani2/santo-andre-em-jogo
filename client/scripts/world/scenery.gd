class_name Scenery
extends RefCounted
## Backdrop of each neighbourhood, seen behind its lots. Shapes come from the research in
## docs/game-design/bairros-e-ruas.md: every place keeps one landmark nobody else has.
##
## Each recipe fills about 11 units along X, starting 2 units behind the pavement.

const WALLS: Array[Color] = [Color("fff3da"), Color("f2c98f"), Color("e9a58a"), Color("bcd3c4"), Color("e7d3b8"), Color("cfd8e6")]
const LOUD: Array[Color] = [Color("ff8a3c"), Color("ffd34d"), Color("3f9fd8"), Color("ff5d6c"), Color("54b98a")]
const EARTH := Color("b4593c")
const LEAF_GROUND := Color("6da35d")


static func district(id: String, seed_value: int, base: Transform3D) -> Builder:
	var b := Builder.new(seed_value, base)
	match id:
		"paranapiacaba":
			_paranapiacaba(b)
		"vila_luzita":
			_vila_luzita(b)
		"capuava":
			_capuava(b)
		"utinga":
			_utinga(b)
		"santa_teresinha":
			_santa_teresinha(b)
		"centro":
			_centro(b)
		"vila_assuncao":
			_vila_assuncao(b)
		"jardim":
			_jardim(b)
		_:
			_anywhere(b)
	return b


## Railway village: plank houses, the clock tower and a footbridge lost in the mist.
static func _paranapiacaba(b: Builder) -> void:
	var planks: Array[Color] = [Color("7d2f2b"), Color("8c4030"), Color("e8d3a0"), Color("6b2a2a")]
	for index: int in 4:
		b.at(Vector3(-4.4 + index * 2.5, 0, -3.1 - (index % 2) * 0.4))
		b.solid.box(Vector3.ZERO, Vector3(2.0, 0.25, 1.5), Palette.NEUTRAL)
		b.at(Vector3(-4.4 + index * 2.5, 0.25, -3.1 - (index % 2) * 0.4))
		_plank_house(b, planks[index])
	b.at(Vector3(3.3, 0, -5.4))
	b.solid.box(Vector3.ZERO, Vector3(1.15, 6.2, 1.15), Color("a9472f"), Vector2(0.86, 0.86))
	b.solid.box(Vector3(0, 6.2, 0), Vector3(1.25, 0.16, 1.25), Palette.PAPER)
	b.solid.box(Vector3(0, 6.36, 0), Vector3(1.08, 1.15, 1.08), Color("7d2f2b"))
	b.solid.roof(Vector3(0, 7.51, 0), Vector3(1.4, 0.9, 1.4), Palette.SLATE, 0.69)
	b.solid.tube(Vector3(0, 8.3, 0), 0.05, 0.02, 0.7, Palette.INK, 5)
	_clock_face(b, Vector3(3.3, 6.93, -4.85), 0.44)
	# Footbridge over the yard, from the lower to the upper village.
	b.at(Vector3(-1.5, 0, -9.5))
	for side: float in [-5.0, 0.0, 5.0]:
		b.solid.box(Vector3(side, 0, 0), Vector3(0.16, 3.2, 0.16), Palette.SLATE)
	b.solid.box(Vector3(0, 3.2, 0), Vector3(11.0, 0.12, 0.7), Palette.SLATE)
	for index: int in 11:
		var x := -5.5 + index
		b.solid.quad(Vector3(x, 3.3, 0.36), Vector3(x + 0.08, 3.3, 0.36), Vector3(x + 1.0, 4.0, 0.36), Vector3(x + 0.92, 4.0, 0.36), Palette.SLATE)
	b.solid.box(Vector3(0, 4.0, 0.36), Vector3(11.0, 0.08, 0.05), Palette.SLATE)
	_hills(b, -15.0, 7.0, Color("2f6b57"), Color("4f8a76"))


static func _plank_house(b: Builder, wall: Color) -> void:
	b.solid.box(Vector3.ZERO, Vector3(1.8, 1.05, 1.3), wall)
	for line: int in 5:
		b.solid.box(Vector3(0, 0.16 + line * 0.19, 0.655), Vector3(1.8, 0.025, 0.01), wall.darkened(0.35))
	b.solid.roof(Vector3(0, 1.05, 0), Vector3(2.3, 0.75, 1.9), Color("6d7683"), 0.55)
	b.solid.box(Vector3(0.45, 1.3, -0.2), Vector3(0.22, 0.8, 0.22), Color("a9472f"))
	for x: float in [-0.52, 0.5]:
		b.solid.box(Vector3(x, 0.3, 0.66), Vector3(0.42, 0.52, 0.03), Palette.PAPER)
		b.panes(x - 0.15, 0.36, 0.69, 1, 1, Vector2.ONE, Vector2(0.3, 0.4))
	b.solid.box(Vector3(0, 0, 0.66), Vector3(0.36, 0.78, 0.03), Palette.PAPER)


static func _clock_face(b: Builder, center: Vector3, radius: float) -> void:
	b.at(center)
	b.solid.frame = b.solid.frame * Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3.ZERO)
	b.solid.tube(Vector3.ZERO, radius, radius, 0.05, Palette.PAPER, 16)
	b.solid.box(Vector3(0, 0.05, -radius * 0.3), Vector3(radius * 0.14, 0.02, radius * 0.7), Palette.INK)
	b.solid.box(Vector3(radius * 0.22, 0.05, 0), Vector3(radius * 0.5, 0.02, radius * 0.13), Palette.INK)


## Southern centre: the barrel vault of the bus terminal, loud shops and houses up the hill.
static func _vila_luzita(b: Builder) -> void:
	b.at(Vector3(-1.9, 0, -3.8)).vault(7.0, 1.45, 1.15, 9, Color("e3e8ee"), Color("2f7fc4"))
	b.at(Vector3(-1.9, 0, -3.8)).solid.box(Vector3.ZERO, Vector3(7.2, 0.18, 3.0), Palette.NEUTRAL)
	b.solid.box(Vector3(0.6, 0.2, 0.2), Vector3(3.0, 0.75, 0.8), Palette.PAPER)
	b.solid.box(Vector3(0.6, 0.5, 0.2), Vector3(3.02, 0.26, 0.82), Palette.STRIKE)
	for index: int in 3:
		b.at(Vector3(2.9 + index * 1.75, 0, -3.2)).shop(1.65, 1, LOUD[index], LOUD[(index + 2) % 5])
	for index: int in 3:
		b.at(Vector3(-4.6 + index * 4.6, 0, -1.9)).pole(3.6)
	b.at(Vector3(0, 0, -1.9))
	for wire: int in 3:
		for span: int in 2:
			b.cable(Vector3(-4.6 + span * 4.6 - 0.4 + wire * 0.4, 3.3, 0), Vector3(span * 4.6 - 0.4 + wire * 0.4, 3.3, 0), 0.4)
	for row: int in 4:
		for index: int in 8:
			var x := -5.2 + index * 1.45 + (row % 2) * 0.6
			b.at(Vector3(x, row * 1.25 - 0.1, -8.0 - row * 1.5))
			b.solid.box(Vector3(0, -2.0, 0), Vector3(1.6, 2.0, 1.6), EARTH if row > 0 else LEAF_GROUND)
			b.solid.box(Vector3.ZERO, Vector3(1.25, 1.15, 1.2), [EARTH.lightened(0.18), WALLS[index % 6], LOUD[(index + row) % 5]][(index + row) % 3])
			b.panes(-0.4, 0.35, 0.62, 2, 1, Vector2(0.45, 1), Vector2(0.28, 0.34))
			b.solid.box(Vector3(0.2, 1.15, 0), Vector3(0.45, 0.3, 0.45), Color("2f7fc4"))


## A quiet street in front of the petrochemical skyline.
static func _capuava(b: Builder) -> void:
	for index: int in 5:
		b.at(Vector3(-4.6 + index * 2.25, 0, -3.0))
		var brick := index % 2 == 0
		b.solid.box(Vector3.ZERO, Vector3(1.8, 1.1 + (index % 3) * 0.55, 1.3), EARTH.lightened(0.22) if brick else WALLS[index])
		b.solid.box(Vector3(0, 0, 0.8), Vector3(1.85, 0.62, 0.05), Palette.SLATE)
		b.panes(-0.6, 0.72, 0.67, 2, 1, Vector2(0.65, 1), Vector2(0.42, 0.28))
	b.at(Vector3(0, 0, -5.2)).solid.box(Vector3.ZERO, Vector3(12.0, 0.8, 1.2), EARTH, Vector2(0.98, 0.5))
	var columns: Array[Vector2] = [Vector2(-4.4, 6.5), Vector2(-3.7, 8.8), Vector2(-3.1, 5.2), Vector2(-1.0, 9.8), Vector2(-0.4, 7.0), Vector2(2.4, 8.2), Vector2(3.0, 6.0), Vector2(4.6, 9.2)]
	for index: int in columns.size():
		var column := columns[index]
		b.at(Vector3(column.x, 0, -8.6 - (index % 3) * 0.9))
		b.solid.tube(Vector3.ZERO, 0.3, 0.24, column.y, Palette.PAPER, 9)
		for ring: int in 3:
			b.solid.tube(Vector3(0, column.y * (0.35 + ring * 0.22), 0), 0.42, 0.42, 0.1, Palette.SLATE, 9)
		if index % 3 == 0:
			b.solid.tube(Vector3(0, column.y, 0), 0.24, 0.24, 0.5, Palette.STRIKE, 9)
	for x: float in [-2.0, 1.0]:
		b.at(Vector3(x, 0, -7.4))
		b.solid.ball(Vector3(0, 1.75, 0), Vector3.ONE * 1.25, Palette.PAPER, 16, 10)
		for leg: float in [-0.8, 0.0, 0.8]:
			b.solid.box(Vector3(leg, 0, 0.4), Vector3(0.12, 1.2, 0.12), Palette.INK)
	b.at(Vector3(4.0, 0, -7.0)).solid.tube(Vector3.ZERO, 1.2, 1.2, 1.7, Palette.PAPER, 18)
	b.solid.tube(Vector3(0, 1.3, 0), 1.22, 1.22, 0.18, Palette.STRIKE, 18)
	b.at(Vector3(0, 2.6, -8.0)).solid.box(Vector3.ZERO, Vector3(11.0, 0.14, 0.14), Palette.SLATE)
	b.solid.box(Vector3(0, 0.4, 0), Vector3(11.0, 0.1, 0.1), Palette.SLATE)


## Workers' town: townhouses on the pavement, the mill and the station canopy.
static func _utinga(b: Builder) -> void:
	for index: int in 5:
		b.at(Vector3(-4.7 + index * 2.3, 0, -3.0)).townhouse(2.15, WALLS[(index * 2) % 6])
	b.at(Vector3(-3.2, 0, -8.2)).solid.box(Vector3.ZERO, Vector3(4.4, 5.4, 2.4), Color("d9c7a4"))
	b.panes(-1.95, 0.8, 1.22, 8, 7, Vector2(0.5, 0.62), Vector2(0.28, 0.36))
	b.solid.box(Vector3(1.5, 5.4, 0), Vector3(1.4, 1.6, 1.6), Color("d9c7a4").darkened(0.12))
	for silo: int in 3:
		b.at(Vector3(-0.2 + silo * 1.25, 0, -8.4)).solid.tube(Vector3.ZERO, 0.62, 0.62, 4.6, Palette.PAPER, 13)
	b.at(Vector3(3.8, 0, -6.4)).solid.box(Vector3(0, 1.9, 0), Vector3(4.6, 0.16, 1.7), Palette.PAPER.darkened(0.1))
	for x: float in [-1.8, 0.0, 1.8]:
		b.solid.box(Vector3(x, 0, 0), Vector3(0.18, 1.9, 0.18), Palette.NEUTRAL)
	b.solid.box(Vector3(0, 3.1, -0.9), Vector3(5.4, 0.95, 0.8), Palette.SLATE)
	b.panes(-2.4, 3.35, -0.48, 9, 1, Vector2(0.55, 1), Vector2(0.4, 0.45))


## Round square, wide low church with brown stripes and tall palms.
static func _santa_teresinha(b: Builder) -> void:
	var cream := Color("f3e2bd")
	var stripe := Color("8a5a3c")
	b.at(Vector3(0, 0, -5.6)).solid.box(Vector3.ZERO, Vector3(5.2, 2.2, 3.0), cream)
	b.solid.roof(Vector3(0, 2.2, 0), Vector3(5.9, 1.15, 3.5), Builder.ROOF)
	for index: int in 7:
		b.solid.box(Vector3(-2.35 + index * 0.78, 0, 1.52), Vector3(0.14, 2.2 + 0.9 * (1.0 - absf(index - 3) / 3.0), 0.06), stripe)
	b.solid.box(Vector3(0, 0, 1.75), Vector3(1.9, 1.15, 0.55), cream.darkened(0.08))
	b.solid.box(Vector3(0, 0, 2.05), Vector3(0.7, 0.85, 0.04), stripe)
	b.solid.box(Vector3(0, 3.2, 1.2), Vector3(0.1, 1.0, 0.1), stripe)
	b.solid.box(Vector3(0, 3.75, 1.2), Vector3(0.5, 0.1, 0.1), stripe)
	b.at(Vector3(0, 0, -2.6)).solid.tube(Vector3.ZERO, 1.9, 1.9, 0.05, Color("ead0b0"), 22)
	for ray: int in 4:
		b.at(Vector3(0, 0.05, -2.6), PI * ray / 4.0).solid.box(Vector3.ZERO, Vector3(3.6, 0.02, 0.28), Palette.PAPER)
	for x: float in [-3.4, -2.6, 2.7, 3.5]:
		b.at(Vector3(x, 0, -3.3 - absf(x) * 0.12)).palm(3.4 + absf(x) * 0.2)
	for side: float in [-1.0, 1.0]:
		b.at(Vector3(side * 4.7, 0, -4.4)).shop(1.9, 1, WALLS[1], stripe)
	for index: int in 6:
		b.at(Vector3(-5.0 + index * 2.0, 0, -9.5)).tower(5 + (index * 5) % 6, Vector2(1.5, 1.3), WALLS[index % 6])


## The covered promenade in front, the City Hall and its comb of concrete behind.
static func _centro(b: Builder) -> void:
	b.at(Vector3(-1.6, 0, -3.6)).vault(7.6, 1.5, 1.9, 10, Color("fdfaf0"), Palette.PAPER)
	for index: int in 4:
		b.at(Vector3(-4.4 + index * 1.95, 0, -5.2)).shop(1.8, 2, WALLS[index], LOUD[(index + 3) % 5])
	b.at(Vector3(3.9, 0, -7.2))
	b.solid.box(Vector3(0, 0, 0), Vector3(2.7, 0.7, 1.5), Palette.SLATE)
	b.solid.box(Vector3(0, 0.7, 0), Vector3(3.0, 8.4, 1.6), Color("3a4566"))
	b.panes(-1.42, 0.95, 0.82, 9, 13, Vector2(0.32, 0.62), Vector2(0.22, 0.42))
	for rib: int in 10:
		b.solid.box(Vector3(-1.5 + rib * 0.333, 0, 0.9), Vector3(0.1, 9.9, 0.16), Builder.CONCRETE)
	for band: int in 13:
		b.solid.box(Vector3(0, 0.84 + band * 0.62, 0.85), Vector3(3.0, 0.07, 0.08), Builder.CONCRETE)
	b.at(Vector3(4.4, 0, -4.2)).solid.box(Vector3.ZERO, Vector3(2.6, 0.95, 1.2), Builder.CONCRETE)
	for facet: int in 9:
		var from := TAU * facet / 9.0
		var to := TAU * (facet + 1) / 9.0
		b.solid.quad(
			Vector3(cos(from) * 0.95, 0.95, sin(from) * 0.6), Vector3(cos(from) * 0.55, 1.75, sin(from) * 0.35),
			Vector3(cos(to) * 0.55, 1.75, sin(to) * 0.35), Vector3(cos(to) * 0.95, 0.95, sin(to) * 0.6), Palette.PAPER if facet % 2 == 0 else Palette.STRIKE.lightened(0.3))
	# The red loop of the square.
	b.at(Vector3(2.4, 0, -2.5))
	for step: int in 22:
		var a := TAU * step / 22.0
		var c := TAU * (step + 1) / 22.0
		var ring := func(angle: float, reach: float) -> Vector3: return Vector3(cos(angle) * 0.62 * reach + sin(angle) * 0.2, 1.45 + sin(angle) * 1.4 * reach, cos(angle) * 0.3)
		b.solid.quad(ring.call(a, 1.0), ring.call(a, 0.76), ring.call(c, 0.76), ring.call(c, 1.0), Palette.STRIKE)
		b.solid.quad(ring.call(c, 1.0), ring.call(c, 0.76), ring.call(a, 0.76), ring.call(a, 1.0), Palette.DEBT)
	for index: int in 5:
		b.at(Vector3(-5.0 + index * 1.7, 0, -9.2)).tower(8 + (index * 7) % 5, Vector2(1.4, 1.3), WALLS[(index + 2) % 6])


## The pink mother church on its stairs and rows of identical houses with a gate.
static func _vila_assuncao(b: Builder) -> void:
	var pink := Color("f2a8b4")
	b.at(Vector3(-0.6, 0, -6.4))
	for step: int in 4:
		b.solid.box(Vector3(0, step * 0.16, 2.4 - step * 0.26), Vector3(4.4 - step * 0.3, 0.16, 0.3 + step * 0.05), Palette.PAPER)
	b.at(Vector3(-0.6, 0.55, -6.4)).solid.box(Vector3.ZERO, Vector3(3.6, 3.1, 3.0), pink)
	b.solid.roof(Vector3(0, 3.1, 1.2), Vector3(4.1, 1.25, 0.75), pink.lightened(0.2))
	b.solid.box(Vector3(0, 4.2, 1.35), Vector3(0.1, 0.85, 0.1), Palette.PAPER)
	b.solid.box(Vector3(0, 4.68, 1.35), Vector3(0.46, 0.1, 0.1), Palette.PAPER)
	for column: int in 4:
		b.solid.tube(Vector3(-1.05 + column * 0.7, 0, 1.85), 0.12, 0.11, 1.35, Palette.PAPER, 8)
	b.solid.box(Vector3(0, 1.35, 1.7), Vector3(2.7, 0.16, 0.75), Palette.PAPER)
	b.panes(-0.32, 1.75, 1.52, 1, 1, Vector2.ONE, Vector2(0.64, 0.95))
	b.at(Vector3(2.0, 0, -7.2)).solid.box(Vector3.ZERO, Vector3(1.25, 6.6, 1.25), pink.darkened(0.08))
	b.solid.roof(Vector3(0, 6.6, 0), Vector3(1.5, 1.3, 1.5), Builder.ROOF, 0.74)
	for level: int in 4:
		b.panes(-0.18, 1.6 + level * 1.2, 0.64, 1, 1, Vector2.ONE, Vector2(0.36, 0.7))
	b.at(Vector3(-3.3, 0, -4.8)).palm(4.2)
	for index: int in 3:
		b.at(Vector3(3.2 + index * 1.35, 0, -3.1)).house(Vector3(1.28, 1.0, 1.2), Palette.PAPER if index % 2 == 0 else Color("e7d3b8"))
	b.at(Vector3(3.0, 0, -2.2))
	for side: float in [-0.7, 0.7]:
		b.solid.box(Vector3(side, 0, 0), Vector3(0.26, 1.5, 0.26), Palette.PAPER)
	b.solid.roof(Vector3(0, 1.5, 0), Vector3(1.9, 0.5, 0.36), Builder.ROOF)
	for index: int in 2:
		b.at(Vector3(-5.0 + index * 1.4, 0, -3.1)).house(Vector3(1.28, 1.0, 1.2), Color("e7d3b8"))
	for index: int in 5:
		b.at(Vector3(-5.0 + index * 2.5, 0, -11.0)).tower(7 + (index * 3) % 6, Vector2(1.5, 1.3), WALLS[(index + 1) % 6], index % 2 == 0)


## Slim towers with stacked balconies above wide fig trees and tables on the pavement.
static func _jardim(b: Builder) -> void:
	var floors: Array[int] = [15, 20, 12, 18, 22, 14]
	for index: int in 6:
		b.at(Vector3(-5.0 + index * 2.05, 0, -6.4 - (index % 2) * 2.4)).tower(floors[index], Vector2(1.55, 1.4), [Palette.PAPER, Color("e7d3b8"), Color("c99c78")][index % 3], true)
	for index: int in 4:
		b.at(Vector3(-4.3 + index * 2.9, 0, -2.9)).tree(1.75 + (index % 2) * 0.25, Builder.LEAF_DARK if index % 2 == 0 else Builder.LEAF)
	b.at(Vector3(-2.9, 0, -4.2)).shop(2.0, 0, WALLS[2], Palette.INK)
	b.at(Vector3(2.9, 0, -4.2)).shop(2.0, 1, WALLS[0], Palette.DEBT)
	for index: int in 4:
		b.at(Vector3(-3.6 + index * 2.4, 0, -2.0))
		b.solid.tube(Vector3.ZERO, 0.05, 0.05, 0.45, Palette.INK, 5)
		b.solid.tube(Vector3(0, 0.45, 0), 0.32, 0.32, 0.05, Palette.CLOCK, 10)
		for side: float in [-0.45, 0.45]:
			b.solid.box(Vector3(side, 0.22, 0), Vector3(0.24, 0.05, 0.24), Palette.STRIKE)
			b.solid.box(Vector3(side * 1.25, 0.22, 0), Vector3(0.04, 0.36, 0.24), Palette.STRIKE)


## Between neighbourhoods and beyond them: ordinary Santo André, with ipês in bloom.
static func _anywhere(b: Builder) -> void:
	for row: int in 4:
		for index: int in 5:
			var x := -4.6 + index * 2.3 + b.random.randf_range(-0.25, 0.25)
			b.at(Vector3(x, 0, -3.2 - row * 2.6))
			var chance := b.random.randf()
			if chance < 0.24:
				b.tree(b.random.randf_range(1.0, 1.5), [Color("ffcf3a"), Color("ee79b4"), Builder.LEAF, Builder.LEAF_DARK][b.random.randi() % 4])
			elif chance < 0.45 + row * 0.12:
				b.tower(b.random.randi_range(4, 7 + row * 3), Vector2(1.5, 1.4), WALLS[b.random.randi() % 6], b.random.randf() < 0.4)
			else:
				b.house(Vector3(1.6, 1.05, 1.4), WALLS[b.random.randi() % 6])


static func _hills(b: Builder, z: float, height: float, near: Color, far: Color) -> void:
	b.at(Vector3.ZERO)
	for layer: int in 2:
		var previous := Vector2(-14, height * 0.5)
		for step: int in range(1, 9):
			var next := Vector2(-14 + step * 3.5, height * (0.62 + 0.38 * sin(step * 1.3 + layer * 2.1)) + layer * 2.6)
			var back := z - layer * 4.0
			b.solid.quad(Vector3(previous.x, -0.5, back + 4), Vector3(next.x, -0.5, back + 4), Vector3(next.x, next.y, back), Vector3(previous.x, previous.y, back), near if layer == 0 else far)
			previous = next


## Middle of the loop: the park with its lake, far enough not to cover anybody.
static func park(half: Vector2) -> Builder:
	var b := Builder.new(1553)
	b.at(Vector3(0, 0.05, 0)).solid.box(Vector3.ZERO, Vector3(half.x * 0.9, 0.04, 2.4), Color("3c93ad"))
	for ring: int in 14:
		var angle := TAU * ring / 14.0
		var reach := Vector2(half.x * 0.4, 1.9)
		b.at(Vector3(cos(angle) * reach.x, 0, sin(angle) * reach.y)).tree(b.random.randf_range(0.8, 1.15), [Builder.LEAF, Builder.LEAF_DARK, Color("ffcf3a"), Color("ee79b4")][ring % 4])
	return b
