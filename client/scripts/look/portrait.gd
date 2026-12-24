class_name Portrait
extends Control
## The face of a character, drawn to match the figure on the board.

var avatar := MatchData.NOBODY:
	set(value):
		avatar = value
		queue_redraw()
## Left the match or lost the connection.
var faded := false:
	set(value):
		faded = value
		modulate = Color(0.62, 0.66, 0.74, 0.75) if value else Color.WHITE

var _center := Vector2.ZERO
var _radius := 0.0


static func create(of: int, side: float) -> Portrait:
	var portrait := Portrait.new()
	portrait.avatar = of
	portrait.custom_minimum_size = Vector2(side, side)
	portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return portrait


func _draw() -> void:
	paint(self, Rect2(Vector2.ZERO, size), avatar)


## Also used by controls that draw themselves whole.
static func paint(on: CanvasItem, area: Rect2, of: int) -> void:
	var brush := Portrait.new()
	brush._center = area.get_center()
	brush._radius = minf(area.size.x, area.size.y) / 2.0
	brush._paint_person(on, Cast.person(of))
	brush.free()


func _paint_person(on: CanvasItem, person: Cast.Person) -> void:
	_oval(on, Vector2.ZERO, Vector2.ONE, Palette.ENAMEL)
	_oval(on, Vector2.ZERO, Vector2.ONE * 0.92, person.coat)
	_oval(on, Vector2.ZERO, Vector2.ONE * 0.8, person.coat.lightened(0.62))
	if person.top == Cast.Top.AFRO:
		_oval(on, Vector2(0, -0.12), Vector2(0.62, 0.56), person.hair)
	elif person.top == Cast.Top.BUN:
		_oval(on, Vector2(0, -0.62), Vector2(0.2, 0.18), person.hair)
	# Shoulders follow the edge of the disc.
	var coat := PackedVector2Array()
	for step: int in 13:
		coat.append(_at(Vector2.RIGHT.rotated(lerpf(0.5, PI - 0.5, step / 12.0)) * 0.8))
	coat.append(_at(Vector2(-0.3, 0.32)))
	coat.append(_at(Vector2(0.3, 0.32)))
	on.draw_colored_polygon(coat, person.coat)
	_oval(on, Vector2(0, 0.34), Vector2(0.17, 0.16), person.skin.darkened(0.12))
	_oval(on, Vector2(0, -0.06), Vector2(0.38, 0.43), person.skin)
	if person.beard and person.top != Cast.Top.SHORT:
		_slice(on, Vector2(0, 0.08), Vector2(0.37, 0.33), person.hair, 0.0, PI)
		_oval(on, Vector2(0, 0.17), Vector2(0.12, 0.04), person.skin.darkened(0.35))
	elif person.beard:
		_slice(on, Vector2(0, 0.17), Vector2(0.2, 0.1), person.hair, PI, TAU)
	else:
		_slice(on, Vector2(0, 0.12), Vector2(0.13, 0.1), Palette.ASPHALT, 0.0, PI)
	for side: float in [-1.0, 1.0]:
		if person.glasses:
			_oval(on, Vector2(0.17 * side, -0.05), Vector2(0.16, 0.15), Palette.ASPHALT)
		_oval(on, Vector2(0.165 * side, -0.05), Vector2(0.105, 0.1), Palette.ENAMEL)
		_oval(on, Vector2(0.15 * side, -0.04), Vector2(0.052, 0.062), Palette.ASPHALT)
	_paint_top(on, person)


func _paint_top(on: CanvasItem, person: Cast.Person) -> void:
	match person.top:
		Cast.Top.CAP:
			_slice(on, Vector2(0, -0.2), Vector2(0.42, 0.42), person.coat, PI, TAU)
			_oval(on, Vector2(0, -0.2), Vector2(0.48, 0.07), person.coat.darkened(0.25))
		Cast.Top.AFRO:
			_slice(on, Vector2(0, -0.2), Vector2(0.42, 0.34), person.hair, PI, TAU)
			for side: float in [-1.0, 1.0]:
				_oval(on, Vector2(0.38 * side, 0.14), Vector2(0.06, 0.07), Palette.POSTER)
		Cast.Top.STRAW_HAT:
			_slice(on, Vector2(0, -0.24), Vector2(0.36, 0.42), Color("e9c977"), PI, TAU)
			_oval(on, Vector2(0, -0.24), Vector2(0.68, 0.1), Color("d9b45c"))
			_oval(on, Vector2(0, -0.31), Vector2(0.37, 0.07), person.coat.darkened(0.2))
		Cast.Top.BUN:
			_slice(on, Vector2(0, -0.14), Vector2(0.41, 0.4), person.hair, PI, TAU)
		Cast.Top.HELMET:
			_slice(on, Vector2(0, -0.18), Vector2(0.45, 0.46), Palette.POSTER, PI, TAU)
			_oval(on, Vector2(0, -0.18), Vector2(0.52, 0.06), Palette.POSTER.darkened(0.18))
		Cast.Top.SHORT:
			_slice(on, Vector2(0, -0.2), Vector2(0.39, 0.32), person.hair, PI, TAU)


func _at(place: Vector2) -> Vector2:
	return _center + place * _radius


func _oval(on: CanvasItem, middle: Vector2, half: Vector2, color: Color) -> void:
	_slice(on, middle, half, color, 0.0, TAU)


func _slice(on: CanvasItem, middle: Vector2, half: Vector2, color: Color, from: float, to: float) -> void:
	var points := PackedVector2Array()
	for step: int in 25:
		points.append(_at(middle + Vector2.RIGHT.rotated(lerpf(from, to, step / 24.0)) * half))
	if to - from >= TAU:
		points.remove_at(24)
	on.draw_colored_polygon(points, color)
	on.draw_polyline(points + PackedVector2Array([points[0]]), color, 1.0, true)
