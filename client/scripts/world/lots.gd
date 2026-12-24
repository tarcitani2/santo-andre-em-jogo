class_name Lots
extends RefCounted
## What stands on each space: the works of each kind, the companies and the special corners.
## Footprint 2.4 by 1.2, facing +Z. Every level changes the silhouette, not only the size.

const DEPTH := 1.2


static func building(kind: String, level: int, color: Color) -> Builder:
	var b := Builder.new(level * 7 + kind.hash())
	match kind:
		"residential":
			_residential(b, level, color)
		"commercial":
			_commercial(b, level, color)
		"industrial":
			_industrial(b, level, color)
		"entertainment":
			_entertainment(b, level, color)
	return b


static func _residential(b: Builder, level: int, color: Color) -> void:
	match level:
		1:
			b.at(Vector3(-0.3, 0, -0.1)).house(Vector3(1.15, 0.75, 0.85), Palette.PAPER)
		2:
			b.at(Vector3(-0.25, 0, -0.1)).tower(4, Vector2(1.5, 0.85), Palette.PAPER, true)
		_:
			b.at(Vector3(-0.25, 0, -0.1)).tower(8, Vector2(1.45, 0.85), Palette.PAPER, true)
			b.solid.box(Vector3(0.55, 0, 0.0), Vector3(0.5, 3.4, 0.7), color.lightened(0.35))
	b.at(Vector3(-0.25, 0, 0.42)).solid.box(Vector3.ZERO, Vector3(1.6, 0.16, 0.12), color)


static func _commercial(b: Builder, level: int, color: Color) -> void:
	b.at(Vector3(-0.2, 0, -0.3)).shop(1.7, level - 1, Palette.PAPER, color)
	if level > 1:
		b.at(Vector3(0.35, 1.0, 0.55), 0.0).solid.box(Vector3.ZERO, Vector3(0.1, 1.1, 0.32), Palette.STRIKE)
	if level > 2:
		b.at(Vector3(-0.2, 2.35, -0.3)).solid.box(Vector3.ZERO, Vector3(1.5, 0.75, 0.16), color)
		for bar: int in 3:
			b.solid.box(Vector3(-0.35 + bar * 0.35, 0.12, 0.09), Vector3(0.16, 0.5, 0.05), Palette.PAPER)


static func _industrial(b: Builder, level: int, color: Color) -> void:
	b.at(Vector3(-0.2, 0, -0.1)).solid.box(Vector3.ZERO, Vector3(1.8, 0.85, 1.0), color.lightened(0.25))
	for tooth: int in 3:
		var x := -0.6 + tooth * 0.6
		b.solid.quad(Vector3(x - 0.3, 0.85, 0.5), Vector3(x + 0.3, 0.85, 0.5), Vector3(x - 0.3, 1.25, 0.5), Vector3(x - 0.3, 1.25, 0.5), color.lightened(0.25))
		b.solid.quad(Vector3(x + 0.3, 0.85, 0.5), Vector3(x + 0.3, 0.85, -0.5), Vector3(x - 0.3, 1.25, -0.5), Vector3(x - 0.3, 1.25, 0.5), Palette.SLATE)
		b.glass.quad(Vector3(x - 0.3, 0.85, -0.5), Vector3(x - 0.3, 0.85, 0.5), Vector3(x - 0.3, 1.25, 0.5), Vector3(x - 0.3, 1.25, -0.5), Color.WHITE)
	b.panes(-0.8, 0.2, 0.52, 4, 1, Vector2(0.42, 1), Vector2(0.28, 0.32))
	for chimney: int in level - 1:
		for stripe: int in 5:
			b.solid.tube(Vector3(0.45 - chimney * 0.4, 0.85 + stripe * 0.42, -0.25), 0.13, 0.12, 0.42, Palette.STRIKE if stripe % 2 == 0 else Palette.PAPER, 8)


static func _entertainment(b: Builder, level: int, color: Color) -> void:
	b.at(Vector3(-0.2, 0, -0.2)).solid.box(Vector3.ZERO, Vector3(1.6, 0.9 + level * 0.35, 0.9), Palette.SLATE)
	b.solid.box(Vector3(0, 0.6, 0.55), Vector3(1.5, 0.12, 0.4), Palette.CLOCK)
	b.panes(-0.55, 0.05, 0.47, 3, 1, Vector2(0.42, 1), Vector2(0.3, 0.45))
	var height := 0.9 + level * 0.75
	b.at(Vector3(0.62, 0, 0.3)).solid.box(Vector3.ZERO, Vector3(0.36, height, 0.14), color)
	for lamp: int in 2 + level:
		b.solid.ball(Vector3(0, 0.75 + lamp * 0.42, 0.1), Vector3.ONE * 0.09, Palette.CLOCK, 6, 4)
	if level > 2:
		b.at(Vector3(-0.4, 1.95, -0.2)).vault(1.1, 0.42, 0.0, 4, Palette.STRIKE, Palette.CLOCK)


static func special(space: Dictionary) -> Builder:
	var kind: String = space["kind"]
	var b := Builder.new(kind.hash())
	match kind:
		"company":
			_company(b, space["sector"])
		"start":
			for side: float in [-1.0, 1.0]:
				b.solid.box(Vector3(side * 1.05, 0, 0), Vector3(0.12, 1.75, 0.12), Palette.INK)
			b.solid.box(Vector3(0, 1.2, 0.02), Vector3(2.3, 0.55, 0.08), Palette.CLOCK)
		"tax":
			b.solid.box(Vector3.ZERO, Vector3(1.9, 0.14, 1.0), Palette.PAPER)
			b.solid.box(Vector3(0, 0.14, -0.15), Vector3(1.5, 0.75, 0.6), Palette.PAPER.darkened(0.16))
			for index: int in 5:
				b.solid.tube(Vector3(-0.68 + index * 0.34, 0.14, 0.32), 0.075, 0.065, 0.75, Palette.PAPER, 7)
			b.solid.box(Vector3(0, 0.89, 0), Vector3(1.75, 0.1, 0.95), Palette.PAPER)
			b.solid.roof(Vector3(0, 0.99, 0), Vector3(1.75, 0.42, 0.95), Palette.DEBT)
		"refund":
			for stack: Vector3 in [Vector3(-0.6, 6, 0), Vector3(-0.15, 11, -0.1), Vector3(0.32, 4, 0.1), Vector3(0.75, 8, -0.05)]:
				for level: int in int(stack.y):
					b.solid.tube(Vector3(stack.x, level * 0.09, stack.z), 0.21, 0.21, 0.09, Palette.CLOCK if level % 2 == 0 else Palette.CLOCK.darkened(0.16), 11)
		"jail":
			b.solid.box(Vector3.ZERO, Vector3(1.9, 1.15, 0.9), Palette.SLATE)
			b.solid.box(Vector3(0, 1.15, 0), Vector3(2.0, 0.14, 1.0), Palette.PAPER)
			b.solid.box(Vector3(0.2, 0.2, 0.46), Vector3(1.0, 0.7, 0.03), Palette.INK)
			for bar: int in 6:
				b.solid.box(Vector3(-0.22 + bar * 0.17, 0.2, 0.5), Vector3(0.05, 0.7, 0.05), Palette.PAPER)
			b.solid.box(Vector3(-0.62, 0, 0.46), Vector3(0.4, 0.8, 0.04), Palette.STRIKE)
		"go_to_jail":
			b.solid.box(Vector3(0, 0, 0), Vector3(0.12, 1.7, 0.12), Palette.INK)
			b.solid.frame = Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, 1.45, 0.08))
			b.solid.tube(Vector3.ZERO, 0.52, 0.52, 0.06, Palette.PAPER, 8)
			b.solid.tube(Vector3(0, 0.02, 0), 0.45, 0.45, 0.06, Palette.STRIKE, 8)
			b.at(Vector3(0, 0, 0.35)).solid.box(Vector3(0, 0.42, 0), Vector3(2.1, 0.2, 0.08), Palette.PAPER)
			for stripe: int in 5:
				b.solid.box(Vector3(-0.84 + stripe * 0.42, 0.42, 0.01), Vector3(0.2, 0.2, 0.08), Palette.STRIKE)
			for side: float in [-0.9, 0.9]:
				b.solid.box(Vector3(side, 0, 0), Vector3(0.09, 0.5, 0.09), Palette.INK)
		"rest":
			b.solid.tube(Vector3.ZERO, 0.05, 0.05, 1.5, Palette.INK, 6)
			for slice: int in 8:
				var from := TAU * slice / 8.0
				var to := TAU * (slice + 1) / 8.0
				var rim_a := Vector3(cos(from) * 1.0, 1.2, sin(from) * 0.8)
				var rim_b := Vector3(cos(to) * 1.0, 1.2, sin(to) * 0.8)
				b.solid.triangle(Vector3(0, 1.6, 0), rim_b, rim_a, Palette.STRIKE if slice % 2 == 0 else Palette.PAPER)
			b.solid.tube(Vector3(0, 0, 0), 0.4, 0.4, 0.06, Palette.PAPER, 9)
			b.solid.tube(Vector3(0, 0, 0), 0.1, 0.08, 0.5, Palette.INK, 6)
			b.solid.tube(Vector3(0, 0.5, 0), 0.42, 0.42, 0.06, Palette.PAPER, 10)
			for side: float in [-0.75, 0.75]:
				b.solid.box(Vector3(side, 0.25, 0.1), Vector3(0.36, 0.07, 0.36), Palette.CLOCK)
				b.solid.box(Vector3(side * 1.2, 0.25, 0.1), Vector3(0.06, 0.5, 0.36), Palette.CLOCK)
		"chance":
			b.solid.frame = Transform3D(Basis(Vector3.FORWARD, 0.12), Vector3(0, 0.25, 0))
			b.solid.box(Vector3(0, 0, -0.06), Vector3(1.12, 1.6, 0.06), Palette.INK)
			b.solid.box(Vector3(0, 0.05, 0), Vector3(1.0, 1.48, 0.04), Palette.CLOCK)
		"city_event":
			b.solid.box(Vector3.ZERO, Vector3(0.12, 1.9, 0.12), Palette.INK)
			for side: float in [-1.0, 1.0]:
				b.solid.frame = Transform3D(Basis(Vector3.FORWARD, side * PI / 2.0), Vector3(side * 0.08, 1.65, 0))
				b.solid.tube(Vector3.ZERO, 0.1, 0.32, 0.55, Palette.STRIKE, 9)
	return b


static func _company(b: Builder, sector: String) -> void:
	match sector:
		"auto":
			b.solid.box(Vector3(0, 0, -0.15), Vector3(2.2, 0.95, 0.9), Palette.TRANSIT)
			for tooth: int in 4:
				var x := -0.82 + tooth * 0.55
				b.solid.quad(Vector3(x - 0.27, 0.95, 0.3), Vector3(x + 0.28, 0.95, 0.3), Vector3(x - 0.27, 1.4, 0.3), Vector3(x - 0.27, 1.4, 0.3), Palette.TRANSIT)
				b.solid.quad(Vector3(x + 0.28, 0.95, 0.3), Vector3(x + 0.28, 0.95, -0.6), Vector3(x - 0.27, 1.4, -0.6), Vector3(x - 0.27, 1.4, 0.3), Palette.SLATE)
			b.panes(-0.95, 0.25, 0.31, 4, 1, Vector2(0.5, 1), Vector2(0.36, 0.4))
			for tyre: int in 5:
				b.solid.tube(Vector3(0.85, tyre * 0.13, 0.5), 0.22, 0.22, 0.12, Palette.INK, 11)
				b.solid.tube(Vector3(0.38, tyre * 0.13 if tyre < 3 else 0.0, 0.52), 0.22, 0.22, 0.12, Palette.SLATE, 11)
		"rail":
			b.solid.box(Vector3(-0.2, 0, -0.1), Vector3(1.7, 0.85, 0.75), Color("b7553a"))
			b.solid.roof(Vector3(-0.2, 0.85, -0.1), Vector3(2.0, 0.5, 1.1), Palette.SLATE, 0.3)
			b.panes(-0.95, 0.2, 0.29, 4, 1, Vector2(0.4, 1), Vector2(0.24, 0.46))
			b.solid.box(Vector3(-0.2, 0.7, 0.55), Vector3(2.0, 0.06, 0.55), Palette.PAPER)
			b.solid.box(Vector3(0.95, 0, 0), Vector3(0.42, 2.1, 0.42), Color("b7553a"), Vector2(0.88, 0.88))
			b.solid.roof(Vector3(0.95, 2.1, 0), Vector3(0.55, 0.42, 0.55), Palette.SLATE, 0.27)
			b.solid.frame = Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0.95, 1.75, 0.2))
			b.solid.tube(Vector3.ZERO, 0.17, 0.17, 0.03, Palette.PAPER, 12)
		"mall":
			b.solid.box(Vector3(0.35, 0, -0.1), Vector3(1.6, 1.15, 1.0), Color("ead2a8"))
			b.solid.box(Vector3(0.35, 0.75, 0.42), Vector3(1.5, 0.3, 0.06), Palette.STRIKE)
			b.solid.tube(Vector3(-0.62, 0, 0.1), 0.55, 0.55, 1.25, Palette.TRANSIT, 14)
			b.solid.ball(Vector3(-0.62, 1.25, 0.1), Vector3(0.55, 0.42, 0.55), Palette.PAPER, 14, 6, 3)
			for band: int in 3:
				b.solid.tube(Vector3(-0.62, 0.28 + band * 0.34, 0.1), 0.57, 0.57, 0.05, Palette.PAPER, 14)
		"chemical":
			for column: Vector3 in [Vector3(-0.85, 2.3, -0.2), Vector3(-0.55, 1.7, 0.05), Vector3(-0.25, 2.7, -0.25)]:
				b.solid.tube(Vector3(column.x, 0, column.z), 0.11, 0.1, column.y, Palette.PAPER, 8)
				b.solid.tube(Vector3(column.x, column.y * 0.6, column.z), 0.16, 0.16, 0.06, Palette.STRIKE, 8)
			b.solid.ball(Vector3(0.38, 0.62, 0), Vector3.ONE * 0.45, Palette.PAPER, 12, 8)
			for leg: float in [0.1, 0.66]:
				b.solid.box(Vector3(leg, 0, 0.1), Vector3(0.07, 0.5, 0.07), Palette.INK)
			b.solid.tube(Vector3(0.98, 0, -0.1), 0.26, 0.26, 0.75, Palette.SIGNED, 12)
			b.solid.box(Vector3(0.05, 0.95, 0.02), Vector3(1.9, 0.07, 0.07), Palette.SLATE)
