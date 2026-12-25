class_name TableDecor
extends Control
## The rim of the wooden table: over the 3D and under every piece of the HUD. A soft vignette all
## year long and, at the end of it, strings of lights out of focus. Still, and never in the way.

const CORD := Color("1f2b22")
const DARK := Color("1a0f0a")
const CHRISTMAS: Array[Color] = [Color("e8483f"), Color("f6bf45"), Color("4fae62"), Color("5aa9dc")]
const NEW_YEAR: Array[Color] = [Color("f6bf45"), Color("fbeecb")]
## How long each loop of the string is, and how far it hangs into the table.
const LOOP := 168.0
const SAG := 20.0
const BULBS := 4
const SIDES := 12

var _vignette := _round([Color(DARK, 0.0), Color(DARK, 0.0), Color(DARK, 0.22), Color(DARK, 0.62)], [0.0, 0.58, 0.8, 1.0], 256, Vector2.ONE)
## The same light three times: nearly sharp, out of focus, and only its glow.
var _bulb := _round([Color.WHITE, Color.WHITE, Color(Color.WHITE, 0.0)], [0.0, 0.5, 1.0])
var _blurred := _round([Color.WHITE, Color(Color.WHITE, 0.85), Color(Color.WHITE, 0.0)], [0.0, 0.45, 1.0])
var _glow := _round([Color(Color.WHITE, 0.6), Color(Color.WHITE, 0.18), Color(Color.WHITE, 0.0)], [0.0, 0.45, 1.0])


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_FULL_RECT)
	resized.connect(queue_redraw)


func _draw() -> void:
	draw_texture_rect(_vignette, Rect2(Vector2.ZERO, size), false)
	match Season.now():
		Season.Party.CHRISTMAS:
			_hang(CHRISTMAS)
		Season.Party.NEW_YEAR:
			_hang(NEW_YEAR)


func _hang(colors: Array[Color]) -> void:
	var corners: Array[Vector2] = [Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]
	# What is behind first: large, faint and quite out of focus.
	for side: int in 4:
		_string(corners[side], corners[(side + 1) % 4], colors, true, side)
	for side: int in 4:
		_string(corners[side], corners[(side + 1) % 4], colors, false, side)


func _string(from: Vector2, to: Vector2, colors: Array[Color], is_behind: bool, first: int) -> void:
	var loops := maxi(1, roundi(from.distance_to(to) / LOOP))
	var along := (to - from) / loops
	var inward := along.normalized().orthogonal() * -1.0
	var shift := 0.5 if is_behind else 0.0
	var sag := SAG * (1.5 if is_behind else 1.0)
	var points := PackedVector2Array()
	for step: int in loops * SIDES + 1:
		var at := float(step) / SIDES
		points.append(from + along * at + inward * (sag * absf(sin(PI * (at + shift))) - 2.0))
	if not is_behind:
		# Wide and faint under narrow and strong: a soft edge without a shader.
		for line: Vector2 in [Vector2(8.0, 0.16), Vector2(5.0, 0.28), Vector2(2.5, 0.6)]:
			draw_polyline(points, Color(CORD, line.y), line.x, true)
	for index: int in loops * BULBS:
		var at := (index + 0.5) / BULBS
		var deep := absf(sin(PI * (at + shift)))
		var center := from + along * at + inward * (sag * deep + 6.0)
		var color := colors[(index + first) % colors.size()]
		if is_behind:
			if index % 2 == 0:
				_light(_blurred, center, 17.0, Color(color, 0.3))
			continue
		_light(_glow, center, 34.0, Color(color, 0.55))
		# Every other one is further from the eye.
		if index % 2 == 0:
			_light(_blurred, center, 13.0, Color(color, 0.8))
		else:
			_light(_bulb, center, 9.0, color)
			_light(_glow, center, 7.0, Color(Color.WHITE, 0.7))


func _light(picture: Texture2D, center: Vector2, radius: float, color: Color) -> void:
	draw_texture_rect(picture, Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), false, color)


## A disc from its middle to `reach` of the way to the corner of the picture.
static func _round(colors: Array[Color], stops: Array[float], side := 64, reach := Vector2(1.0, 0.5)) -> GradientTexture2D:
	var picture := GradientTexture2D.new()
	picture.gradient = Gradient.new()
	picture.gradient.colors = PackedColorArray(colors)
	picture.gradient.offsets = PackedFloat32Array(stops)
	picture.width = side
	picture.height = side
	picture.fill = GradientTexture2D.FILL_RADIAL
	picture.fill_from = Vector2(0.5, 0.5)
	picture.fill_to = reach
	return picture
