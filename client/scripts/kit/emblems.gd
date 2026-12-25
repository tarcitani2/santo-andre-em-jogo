class_name Emblems
extends RefCounted
## The coloured drawings that sit on the titles. Units go from 0 to 100.


static func draw(on: CanvasItem, title: StringName, area: Rect2) -> void:
	var pen := Pen.new(on, area)
	match title:
		&"door": _door(pen, false)
		&"new_room": _door(pen, true)
		&"clapper": _clapper(pen)
		&"gear": _gear(pen)
		_: _sign(on, pen, title, area)


## Any of the icons, on a board of its own.
static func _sign(on: CanvasItem, pen: Pen, title: StringName, area: Rect2) -> void:
	pen.plate([Vector2(4, 14), Vector2(56, 0), Vector2(98, 22), Vector2(94, 96), Vector2(6, 100)])
	pen.shape([Vector2(13, 22), Vector2(56, 11), Vector2(88, 28), Vector2(85, 87), Vector2(14, 90)], Palette.CLOCK)
	Icons.draw_solid(on, title, Rect2(area.position + area.size * Vector2(0.24, 0.26), area.size * 0.52), Palette.INK, Palette.CLOCK)


static func _door(pen: Pen, is_new: bool) -> void:
	pen.plate([Vector2(4, 12), Vector2(62, 2), Vector2(98, 34), Vector2(92, 96), Vector2(4, 100)])
	pen.shape([Vector2(28, 20), Vector2(74, 14), Vector2(74, 88), Vector2(28, 90)], Palette.INK)
	pen.shape([Vector2(34, 26), Vector2(68, 21), Vector2(68, 86), Vector2(34, 87)], Color("5c0f1b"))
	pen.shape([Vector2(14, 14), Vector2(46, 26), Vector2(46, 96), Vector2(14, 92)], Palette.CLOCK)
	pen.shape([Vector2(20, 24), Vector2(40, 31), Vector2(40, 54), Vector2(20, 51)], Kit.GOLD_LIGHT, 1.6)
	pen.shape([Vector2(20, 58), Vector2(40, 61), Vector2(40, 87), Vector2(20, 84)], Kit.GOLD_LIGHT, 1.6)
	pen.dot(Vector2(42.5, 60), 2.6)
	if is_new:
		pen.shape([Vector2(64, 40), Vector2(78, 39), Vector2(78, 52), Vector2(91, 51), Vector2(91, 65), Vector2(78, 66), Vector2(78, 79), Vector2(64, 80), Vector2(64, 67), Vector2(51, 68), Vector2(51, 54), Vector2(64, 53)], Palette.CLOCK)
	else:
		pen.shape([Vector2(52, 53), Vector2(74, 51), Vector2(74, 40), Vector2(97, 58), Vector2(76, 79), Vector2(75, 68), Vector2(52, 69)], Palette.CLOCK)


static func _gear(pen: Pen) -> void:
	var teeth: Array[Vector2] = []
	var hole: Array[Vector2] = []
	for tooth: int in 8:
		for step: Vector2 in [Vector2(-0.27, 35), Vector2(-0.17, 49), Vector2(0.17, 49), Vector2(0.27, 35)]:
			teeth.append(Vector2(50, 50) + Vector2.from_angle(TAU * tooth / 8.0 + step.x) * step.y)
	for step: int in 24:
		hole.append(Vector2(50, 50) + Vector2.from_angle(TAU * step / 24.0) * 16.0)
	pen.plate(teeth)
	pen.shape(teeth, Palette.CLOCK)
	pen.shape(hole, Color("5c0f1b"))


static func _clapper(pen: Pen) -> void:
	pen.plate([Vector2(0, 16), Vector2(82, -14), Vector2(92, 8), Vector2(96, 98), Vector2(6, 102)])
	pen.shape([Vector2(8, 22), Vector2(80, -4), Vector2(86, 12), Vector2(14, 38)], Palette.INK)
	for stripe: int in 3:
		var x := 16.0 + stripe * 23.0
		var y := 23.0 - stripe * 8.3
		pen.shape([Vector2(x, y), Vector2(x + 11, y - 4), Vector2(x + 17, y + 6), Vector2(x + 6, y + 10)], Kit.CREAM, 0.0)
	pen.shape([Vector2(14, 42), Vector2(88, 40), Vector2(88, 92), Vector2(14, 94)], Palette.CLOCK)
	pen.shape([Vector2(20, 48), Vector2(82, 47), Vector2(82, 86), Vector2(20, 88)], Palette.INK)
	var star: Array[Vector2] = []
	for tip: int in 10:
		star.append(Vector2(51, 68) + Vector2.from_angle(-PI / 2.0 + PI * tip / 5.0) * (17.0 if tip % 2 == 0 else 7.0))
	pen.shape(star, Palette.CLOCK, 0.0)


## Draws in units of the emblem, whatever its size.
class Pen:
	var _on: CanvasItem
	var _place: Transform2D

	func _init(on: CanvasItem, area: Rect2) -> void:
		_on = on
		_place = Transform2D(0.0, area.size / 100.0, 0.0, area.position)

	func shape(points: Array[Vector2], color: Color, line := 3.0) -> void:
		var placed := _place * PackedVector2Array(points)
		_on.draw_colored_polygon(placed, color)
		if line > 0.0:
			Kit.edge(_on, placed, Palette.INK, line)

	## Cream and gold backing, so the drawing stands out of any colour.
	func plate(points: Array[Vector2]) -> void:
		var placed := _place * PackedVector2Array(points)
		for layer: Array in [[Palette.INK, 11.0], [Palette.PAPER, 8.0], [Palette.INK, 4.0], [Palette.DEBT, 1.0]]:
			_on.draw_colored_polygon(Geometry2D.offset_polygon(placed, layer[1], Geometry2D.JOIN_MITER)[0], layer[0])

	func dot(at: Vector2, radius: float) -> void:
		_on.draw_circle(_place * at, radius * _place.x.x, Palette.INK, true, -1.0, true)
