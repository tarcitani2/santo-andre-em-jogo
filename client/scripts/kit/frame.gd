class_name Frame
extends Control
## The large plate of a window: thick coloured border, paper inside and a title over the edge.
## Whatever the window has goes in `body`. FORM leans like a poster and WIDE is a rectangle with
## cut corners.

signal close_pressed

enum Look { FORM, WIDE }

## Corners as shares of the size.
const OUTLINES: Dictionary[Look, Array] = {
	Look.FORM: [
		Vector2(0.0, 0.095), Vector2(0.054, 0.034), Vector2(0.9, 0.0), Vector2(0.955, 0.0), Vector2(1.0, 0.052),
		Vector2(0.945, 0.94), Vector2(0.895, 1.0), Vector2(0.096, 0.992), Vector2(0.036, 0.93)],
	Look.WIDE: [
		Vector2(0.0, 0.06), Vector2(0.036, 0.0), Vector2(0.97, 0.0), Vector2(1.0, 0.055), Vector2(0.99, 0.93), Vector2(0.95, 1.0), Vector2(0.05, 1.0), Vector2(0.01, 0.93)],
}
## Colour and distance from the edge, from the outside in. The paper comes after the last one.
const BORDERS: Dictionary[Look, Array] = {
	Look.FORM: [[Palette.INK, 0.0], [Palette.CLOCK, 4.0], [Palette.INK, 15.0], [Palette.STRIKE, 18.0]],
	Look.WIDE: [[Palette.INK, 0.0], [Palette.CLOCK, 4.0], [Palette.INK, 9.0], [Palette.STRIKE, 12.0], [Palette.INK, 29.0]],
}
const PAPER_INSET: Dictionary[Look, float] = {Look.FORM: 30.0, Look.WIDE: 32.0}
## Where `body` starts and ends: left, top, right and bottom.
const ROOM: Dictionary[Look, Array] = {Look.FORM: [66.0, 104.0, 72.0, 46.0], Look.WIDE: [48.0, 78.0, 52.0, 48.0]}
## Little towers in the lower corners of the paper: distance from the corner, width and height.
const TOWERS: Array[Vector3] = [Vector3(0, 13, 62), Vector3(13, 9, 40), Vector3(22, 15, 52), Vector3(37, 8, 28), Vector3(45, 14, 36), Vector3(59, 18, 14)]

var look := Look.FORM
var has_towers := true
## A row of red teeth at the foot of the paper.
var has_teeth := false
var body := VBoxContainer.new()
var banner: Banner
var _close_key: SquareKey


static func create(look_: Look, title: String, emblem: StringName, side: Vector2) -> Frame:
	var frame := Frame.new()
	frame.setup(look_, title, emblem, side)
	return frame


func setup(look_: Look, title: String, emblem: StringName, side: Vector2) -> void:
	look = look_
	custom_minimum_size = side
	size = side
	mouse_filter = MOUSE_FILTER_STOP
	texture_repeat = TEXTURE_REPEAT_ENABLED
	var room := ROOM[look]
	body.set_anchors_preset(PRESET_FULL_RECT)
	body.offset_left = room[0]
	body.offset_top = room[1]
	body.offset_right = -room[2]
	body.offset_bottom = -room[3]
	body.add_theme_constant_override(&"separation", 8)
	add_child(body)
	banner = Banner.create(title, emblem)
	add_child(banner)
	_close_key = SquareKey.create(close_pressed.emit)
	add_child(_close_key)
	resized.connect(_place)
	_place()


func set_closable(closable: bool) -> void:
	if _close_key != null:
		_close_key.visible = closable


func _place() -> void:
	if look == Look.FORM:
		banner.position = Vector2(size.x * 0.085, -34.0)
	else:
		banner.position = Vector2(size.x * 0.5 - banner.size.x * 0.62, -72.0)
	_close_key.position = Vector2(size.x - (58.0 if look == Look.FORM else 78.0), -14.0 if look == Look.FORM else -8.0)


## The edge of the plate in pixels.
func outline() -> PackedVector2Array:
	var shape := PackedVector2Array()
	for corner: Vector2 in OUTLINES[look]:
		shape.append(corner * size)
	return shape


## The edge of the paper, for whoever draws on it.
func paper() -> PackedVector2Array:
	return Kit.inside(outline(), PAPER_INSET[look])


func _draw() -> void:
	var shape := outline()
	draw_colored_polygon(Kit.moved(shape, Vector2(9, 11)), Color(Palette.INK, 0.55))
	Kit.layers(self, shape, BORDERS[look])
	var sheet := paper()
	draw_colored_polygon(sheet, Palette.PAPER)
	if has_towers:
		_draw_towers(sheet)
	if has_teeth:
		_draw_teeth(sheet)
	var grain := PackedVector2Array()
	for point: Vector2 in sheet:
		grain.append(point / Grain.TILE)
	draw_polygon(sheet, PackedColorArray([Color(1, 1, 1, 1.0)]), grain, Grain.tile())


func _draw_teeth(sheet: PackedVector2Array) -> void:
	var foot := size.y - PAPER_INSET[look]
	var left := size.x * 0.12
	var count := 26
	var wide := size.x * 0.76 / count
	for tooth: int in count:
		var x := left + wide * tooth
		for part: PackedVector2Array in Geometry2D.intersect_polygons(PackedVector2Array([Vector2(x, foot + 1), Vector2(x + wide / 2.0, foot - 11.0), Vector2(x + wide, foot + 1)]), sheet):
			draw_colored_polygon(part, Palette.STRIKE)


func _draw_towers(sheet: PackedVector2Array) -> void:
	var box := Rect2(sheet[0], Vector2.ZERO)
	for point: Vector2 in sheet:
		box = box.expand(point)
	for tower: Vector3 in TOWERS:
		for mirrored: bool in [false, true]:
			var x := box.end.x - tower.x - tower.y - 14.0 if mirrored else box.position.x + tower.x + 14.0
			var rise := Rect2(x, box.end.y - tower.z - 18.0, tower.y, tower.z + 18.0)
			var block := PackedVector2Array([rise.position, Vector2(rise.end.x, rise.position.y), rise.end, Vector2(rise.position.x, rise.end.y)])
			for part: PackedVector2Array in Geometry2D.intersect_polygons(block, sheet):
				draw_colored_polygon(part, Color(Palette.STRIKE, 0.42))
