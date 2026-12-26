class_name FestiveLights
extends RefCounted
## A string of lights out of focus, in loops from one point to another. It hangs to the right of the
## way it goes. Drawn twice: first behind, large and faint, and then in front.

const CORD := Color("1f2b22")
## How long each loop of the string is, and how far it hangs.
const LOOP := 168.0
const SAG := 20.0
const BULBS := 4
const SIDES := 12

## The same light three times: nearly sharp, out of focus, and only its glow.
static var _bulb := disc([Color.WHITE, Color.WHITE, Color(Color.WHITE, 0.0)], [0.0, 0.5, 1.0])
static var _blurred := disc([Color.WHITE, Color(Color.WHITE, 0.85), Color(Color.WHITE, 0.0)], [0.0, 0.45, 1.0])
static var _glow := disc([Color(Color.WHITE, 0.6), Color(Color.WHITE, 0.18), Color(Color.WHITE, 0.0)], [0.0, 0.45, 1.0])


static func draw(on: CanvasItem, from: Vector2, to: Vector2, colors: Array, is_behind: bool, first := 0) -> void:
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
			on.draw_polyline(points, Color(CORD, line.y), line.x, true)
	for index: int in loops * BULBS:
		var at := (index + 0.5) / BULBS
		var deep := absf(sin(PI * (at + shift)))
		var center := from + along * at + inward * (sag * deep + 6.0)
		var color: Color = colors[(index + first) % colors.size()]
		if is_behind:
			if index % 2 == 0:
				_light(on, _blurred, center, 17.0, Color(color, 0.3))
			continue
		_light(on, _glow, center, 34.0, Color(color, 0.55))
		# Every other one is further from the eye.
		if index % 2 == 0:
			_light(on, _blurred, center, 13.0, Color(color, 0.8))
		else:
			_light(on, _bulb, center, 9.0, color)
			_light(on, _glow, center, 7.0, Color(Color.WHITE, 0.7))


static func _light(on: CanvasItem, picture: Texture2D, center: Vector2, radius: float, color: Color) -> void:
	on.draw_texture_rect(picture, Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), false, color)


## A disc from its middle to `reach` of the way to the corner of the picture.
static func disc(colors: Array[Color], stops: Array[float], side := 64, reach := Vector2(1.0, 0.5)) -> GradientTexture2D:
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
