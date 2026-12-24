class_name Bust
extends RefCounted
## Draws a character from the chest up with any expression. Used by the close-ups, the portraits
## and the character screen, so everybody sees the same person everywhere.
##
## Space: the origin is the base of the neck, the head is about 260 tall and Y grows down.

const HEAD := Vector2(0, -168)
const MOUTH_INSIDE := Color("5c1730")
const FACES: Array[Array] = [
	[Vector2(0, -122), Vector2(72, -106), Vector2(106, -40), Vector2(104, 36), Vector2(72, 102), Vector2(0, 126)],
	[Vector2(0, -136), Vector2(64, -120), Vector2(94, -46), Vector2(91, 44), Vector2(56, 124), Vector2(0, 150)],
	[Vector2(0, -120), Vector2(80, -110), Vector2(106, -52), Vector2(106, 54), Vector2(80, 118), Vector2(0, 132)],
	[Vector2(0, -124), Vector2(82, -106), Vector2(110, -42), Vector2(94, 40), Vector2(40, 112), Vector2(0, 142)],
	[Vector2(0, -114), Vector2(66, -100), Vector2(96, -46), Vector2(116, 40), Vector2(86, 108), Vector2(0, 126)],
]

var look: Appearance
var color := Palette.NEUTRAL
var face := Mood.new()
## Seconds, for what moves by itself: tears, steam and spirals.
var time := 0.0

var _pen: Pen
var _skin: Color
var _shade: Color
var _hair: Color
var _head := Transform2D.IDENTITY
var _body := Transform2D.IDENTITY


static func create(of: Appearance, person_color: Color) -> Bust:
	var bust := Bust.new()
	bust.look = of
	bust.color = person_color
	return bust


## `at` places the base of the neck and `scale` turns drawing units into pixels.
func draw(on: CanvasItem, at: Vector2, scale: float, weight := 9.0) -> void:
	_take_pen(on, scale, weight)
	var place := Transform2D(0.0, Vector2.ONE * scale, 0.0, at)
	var thin := 1.0 / sqrt(maxf(1.0 + face.stretch, 0.4))
	_body = place * Transform2D(face.lean * 0.35, Vector2(thin, 1.0 + face.stretch * 0.35), 0.0, Vector2.ZERO)
	var lift := Vector2(face.lean * 70.0, -face.stretch * 95.0)
	_head = place * Transform2D(face.lean, Vector2(lerpf(1.0, thin, 0.5), 1.0 + face.stretch * 0.32), 0.0, HEAD + lift)

	_pen.frame = _head
	_draw_hair_back()
	_draw_steam()
	_pen.frame = _body
	_draw_neck(lift)
	_draw_outfit()
	_pen.frame = _head
	_draw_face()
	if face.paper > 0.0:
		_pen.frame = _body
		_draw_paper()


## Only the head, for the figures on the street. `at` is the middle of the face.
func draw_head(on: CanvasItem, at: Vector2, scale: float, weight: float) -> void:
	_take_pen(on, scale, weight)
	_pen.frame = Transform2D(face.lean, Vector2(1.0, 1.0 + face.stretch * 0.25) * scale, 0.0, at)
	_draw_hair_back()
	_draw_steam()
	_draw_face()


func _take_pen(on: CanvasItem, scale: float, weight: float) -> void:
	_pen = Pen.new(on, weight * scale)
	_skin = look.skin()
	_shade = _skin.lerp(Palette.STRIKE.darkened(0.45), 0.34)
	_hair = look.hair_color()


func _draw_face() -> void:
	_draw_head()
	_draw_features()
	_draw_hair_front()
	_draw_extra()
	_draw_feelings()


func _draw_neck(lift: Vector2) -> void:
	var top := HEAD + lift + Vector2(0, 60)
	_pen.cut([Vector2(-42, 30), Vector2(-36, top.y) + Vector2(top.x, 0), Vector2(44, top.y) + Vector2(top.x, 0), Vector2(46, 30)], _shade)


func _shoulders() -> Array[Vector2]:
	var up := -face.shoulders * 62.0
	var left: Array[Vector2] = [Vector2(-52, 0), Vector2(-112, 14 + up * 0.8), Vector2(-160, 40 + up), Vector2(-192, 92 + up * 0.7), Vector2(-206, 170), Vector2(-216, 330)]
	var points := left.duplicate()
	for index: int in range(left.size() - 1, -1, -1):
		points.append(left[index] * Vector2(-1, 1))
	return points


func _draw_outfit() -> void:
	var dark := color.darkened(0.32)
	var chest := _shoulders()
	match look.outfit():
		Appearance.Outfit.JACKET:
			_pen.cut(chest, color)
			_pen.cut([Vector2(-50, 4), Vector2(-74, 330), Vector2(74, 330), Vector2(50, 4), Vector2(0, 46)], Palette.PAPER)
			_pen.cut([Vector2(-52, -4), Vector2(-128, 60), Vector2(-94, 128), Vector2(-104, 150), Vector2(-56, 330), Vector2(-40, 330), Vector2(-44, 90)], dark)
			_pen.cut([Vector2(52, -4), Vector2(128, 60), Vector2(94, 128), Vector2(104, 150), Vector2(56, 330), Vector2(40, 330), Vector2(44, 90)], dark)
		Appearance.Outfit.SUIT:
			_pen.cut(chest, color.darkened(0.45))
			_pen.cut([Vector2(-50, 0), Vector2(-20, 330), Vector2(20, 330), Vector2(50, 0), Vector2(0, 40)], Palette.PAPER)
			_pen.cut([Vector2(-15, 34), Vector2(15, 34), Vector2(9, 62), Vector2(26, 250), Vector2(0, 290), Vector2(-26, 250), Vector2(-9, 62)], color)
			_pen.cut([Vector2(-54, -8), Vector2(-112, 70), Vector2(-76, 122), Vector2(-88, 140), Vector2(-22, 330), Vector2(-16, 330)], color.darkened(0.3))
			_pen.cut([Vector2(54, -8), Vector2(112, 70), Vector2(76, 122), Vector2(88, 140), Vector2(22, 330), Vector2(16, 330)], color.darkened(0.3))
		Appearance.Outfit.TEAM:
			_pen.cut(chest, color)
			for x: float in [-128.0, 0.0, 128.0]:
				_pen.cut([Vector2(x - 26, 40 if absf(x) > 1.0 else 30), Vector2(x - 26, 330), Vector2(x + 26, 330), Vector2(x + 26, 40 if absf(x) > 1.0 else 30)], Palette.PAPER, 0.0)
			_pen.cut([Vector2(-58, -6), Vector2(0, 78), Vector2(58, -6), Vector2(40, -12), Vector2(0, 46), Vector2(-40, -12)], Palette.INK, 0.4)
		Appearance.Outfit.OVERALLS:
			_pen.cut(chest, Palette.PAPER.darkened(0.06))
			_pen.cut([Vector2(-96, 128), Vector2(-108, 330), Vector2(108, 330), Vector2(96, 128)], color)
			for side: float in [-1.0, 1.0]:
				_pen.cut([Vector2(76 * side, 12), Vector2(116 * side, 24), Vector2(94 * side, 150), Vector2(58 * side, 150)], color)
				_pen.oval(Vector2(76 * side, 148), Vector2(12, 12), Palette.CLOCK, 0.5)
			_pen.cut([Vector2(-46, 196), Vector2(-40, 262), Vector2(40, 262), Vector2(46, 196)], dark, 0.6)
		Appearance.Outfit.TANK:
			_pen.cut(chest, _skin)
			_pen.cut([Vector2(-104, 22), Vector2(-120, 118), Vector2(-152, 330), Vector2(152, 330), Vector2(120, 118), Vector2(104, 22), Vector2(62, 10), Vector2(38, 70), Vector2(0, 92), Vector2(-38, 70), Vector2(-62, 10)], color)
		Appearance.Outfit.HOODIE:
			_pen.blob([Vector2(-60, -64), Vector2(-122, -10), Vector2(-92, 62), Vector2(0, 84), Vector2(92, 62), Vector2(122, -10), Vector2(60, -64), Vector2(0, -30)], dark)
			_pen.cut(chest, color)
			_pen.cut([Vector2(-64, -2), Vector2(-26, 70), Vector2(0, 88), Vector2(26, 70), Vector2(64, -2), Vector2(0, 26)], dark)
			for side: float in [-1.0, 1.0]:
				_pen.stroke([Vector2(26 * side, 74), Vector2(34 * side, 126), Vector2(28 * side, 176)], Palette.PAPER, 0.8)


func _outline() -> Array[Vector2]:
	var half: Array = FACES[look.values["face"]]
	var drop := face.mouth * 26.0
	var points: Array[Vector2] = []
	for point: Vector2 in half:
		points.append(point + Vector2(0, drop * clampf(point.y / 120.0, 0.0, 1.0)))
	for index: int in range(half.size() - 2, 0, -1):
		points.append(points[index] * Vector2(-1, 1))
	return points


func _draw_head() -> void:
	_pen.blob([Vector2(96, -22), Vector2(126, -30), Vector2(132, 6), Vector2(108, 40), Vector2(94, 28)], _skin)
	_pen.stroke([Vector2(108, -12), Vector2(120, -2), Vector2(108, 16)], _shade, 0.7)
	_pen.blob(_outline(), _skin)
	# One hard shadow on the side away from the light.
	var edge := _outline()
	_pen.blob([edge[1] * Vector2(0.86, 0.8), edge[2] * 0.95, edge[3] * 0.95, edge[4] * 0.95, edge[5] * 0.96, Vector2(38, edge[4].y * 0.78), Vector2(64, 24), Vector2(70, -40)], _shade, 0.0)
	if face.blush > 0.0:
		for x: float in [-66.0, 54.0]:
			_pen.oval(Vector2(x, 44), Vector2(22, 11), Color(Palette.STRIKE, 0.55 * face.blush), 0.0)


## The face looks a little to the left, so the far eye is narrower.
func _draw_features() -> void:
	_draw_beard()
	_draw_mouth()
	var shade_glasses := look.extra() == Appearance.Extra.SHADES and face.eyes < 1.5
	_pen.stroke([Vector2(-16, -6), Vector2(-30, 26), Vector2(-10, 31)], Palette.INK, 0.72, false)
	for side: int in 2:
		if not shade_glasses:
			_draw_eye(Vector2(-58, -16) if side == 0 else Vector2(34, -20), 0.84 if side == 0 else 1.0, -1.0 if side == 0 else 1.0)
	if look.extra() == Appearance.Extra.GLASSES or shade_glasses:
		_draw_glasses(shade_glasses)
	for side: int in 2:
		_draw_brow(Vector2(-58, -54) if side == 0 else Vector2(36, -60), 0.84 if side == 0 else 1.0, -1.0 if side == 0 else 1.0)


func _draw_eye(center: Vector2, width: float, side: float) -> void:
	var open := face.eyes
	if open < 0.12:
		_pen.stroke([center + Vector2(-24 * width, 2), center + Vector2(0, 10), center + Vector2(24 * width, 2)], Palette.INK, 0.85)
		return
	var big := maxf(open - 1.0, 0.0)
	var half := Vector2((25.0 + big * 19.0) * width, minf(open, 1.0) * 17.0 + big * 33.0)
	center.y -= big * 10.0
	center.x += side * big * 5.0
	if big > 0.25:
		_pen.oval(center, half, Palette.PAPER)
	else:
		_pen.cut([
			center + Vector2(-half.x, 1), center + Vector2(-half.x * 0.5, -half.y), center + Vector2(half.x * 0.62, -half.y),
			center + Vector2(half.x, -2), center + Vector2(half.x * 0.5, half.y * 0.8), center + Vector2(-half.x * 0.55, half.y * 0.8)], Palette.PAPER, 0.75)
		_pen.stroke([center + Vector2(-half.x * 1.12, 0), center + Vector2(-half.x * 0.45, -half.y * 1.05), center + Vector2(half.x * 0.68, -half.y * 1.05), center + Vector2(half.x * 1.2, -4)], Palette.INK, 1.05, false)
	if face.spirals > 0.4:
		var curl: Array[Vector2] = []
		for step: int in 22:
			curl.append(center + Vector2.from_angle(step * 0.72 + time * 5.0 * side) * step * half.y / 25.0)
		_pen.stroke(curl, Palette.INK, 0.62)
		return
	var iris := maxf(10.5 * face.pupils, 3.0)
	var look_at := center + Vector2(face.gaze.x * (half.x - iris), face.gaze.y * maxf(half.y - iris, 0.0)) + Vector2(-3, 1)
	_pen.oval(look_at, Vector2(iris, minf(iris * 1.15, half.y * 0.95)), Palette.INK, 0.0)
	if iris > 7.0:
		_pen.oval(look_at + Vector2(-3, -4), Vector2(3, 3), Palette.PAPER, 0.0)


func _draw_brow(center: Vector2, width: float, side: float) -> void:
	var lift := -face.brow * 26.0 - maxf(face.eyes - 1.0, 0.0) * 36.0
	var slope := face.tilt * 17.0
	var inner := center + Vector2(-side * 27 * width, lift - slope)
	var outer := center + Vector2(side * 30 * width, lift + slope * 0.7 + 4)
	var bush := Vector2(0, 13)
	var ink := _hair.darkened(0.25) if look.hair() != Appearance.Hair.BALD else Palette.INK
	_pen.cut([inner - bush * 0.6, outer - bush * 0.2, outer + bush * 0.35, inner + bush * 0.7], ink, 0.45)


func _draw_mouth() -> void:
	var center := Vector2(-14, 72)
	var half := 36.0 * face.wide
	var corner := -face.smile * 18.0
	if face.mouth < 0.08:
		_pen.stroke([center + Vector2(-half, corner), center + Vector2(-half * 0.3, 6 + face.smile * 5), center + Vector2(half * 0.4, 5 + face.smile * 4), center + Vector2(half, corner - 3)], Palette.INK, 0.95)
		return
	var drop := face.mouth * 62.0
	var lip := center + Vector2(0, -8 - face.mouth * 14.0)
	_pen.blob([
		lip + Vector2(-half * 1.05, corner), lip + Vector2(0, 2), lip + Vector2(half * 1.12, corner - 5),
		lip + Vector2(half * 0.98, drop * 0.72), lip + Vector2(0, drop + 14), lip + Vector2(-half * 0.92, drop * 0.72)], MOUTH_INSIDE)
	_pen.cut([lip + Vector2(-half * 0.82, corner * 0.6 + 5), lip + Vector2(half * 0.88, corner * 0.6 + 2), lip + Vector2(half * 0.7, 17), lip + Vector2(-half * 0.66, 18)], Palette.PAPER, 0.0)
	if face.mouth > 0.4:
		_pen.blob([lip + Vector2(-half * 0.5, drop * 0.72), lip + Vector2(0, drop * 0.55), lip + Vector2(half * 0.55, drop * 0.7), lip + Vector2(0, drop + 6)], Palette.STRIKE, 0.0)


func _draw_beard() -> void:
	if look.beard() == Appearance.Beard.NONE:
		return
	var edge := _outline()
	var chin := edge[5].y
	match look.beard():
		Appearance.Beard.MOUSTACHE:
			_pen.blob([Vector2(-64, 66), Vector2(-40, 40), Vector2(-14, 46), Vector2(14, 38), Vector2(42, 62), Vector2(16, 60), Vector2(-14, 62), Vector2(-42, 64)], _hair, 0.6)
		Appearance.Beard.GOATEE:
			_pen.blob([Vector2(-44, 90), Vector2(-14, 100), Vector2(20, 88), Vector2(24, chin), Vector2(-8, chin + 26), Vector2(-40, chin)], _hair, 0.7)
		Appearance.Beard.FULL:
			_pen.blob([
				Vector2(-98, 10), Vector2(-70, 46), Vector2(-14, 42), Vector2(52, 42), Vector2(100, 4), Vector2(104, 60),
				Vector2(74, chin - 6), Vector2(0, chin + 24), Vector2(-74, chin - 6), Vector2(-100, 60)], _hair, 0.8)
		Appearance.Beard.SIDEBURNS:
			_pen.cut([Vector2(-104, -34), Vector2(-86, -30), Vector2(-74, 44), Vector2(-94, 62)], _hair, 0.6)
			_pen.cut([Vector2(106, -34), Vector2(84, -30), Vector2(64, 46), Vector2(92, 64)], _hair, 0.6)


func _draw_hair_back() -> void:
	match look.hair():
		Appearance.Hair.AFRO:
			_pen.blob([Vector2(-150, -30), Vector2(-158, -120), Vector2(-96, -206), Vector2(0, -232), Vector2(100, -206), Vector2(162, -116), Vector2(152, -24), Vector2(112, 30), Vector2(-110, 30)], _hair)
		Appearance.Hair.CURLY:
			for step: int in 11:
				_pen.oval(Vector2.from_angle(PI * 0.86 + step * PI * 1.28 / 10.0) * Vector2(122, 122) + Vector2(0, -20), Vector2(43, 43), _hair)
			_pen.oval(Vector2(0, -44), Vector2(116, 104), _hair, 0.0)
		Appearance.Hair.LONG:
			_pen.cut([Vector2(-116, -110), Vector2(-140, 60), Vector2(-172, 190), Vector2(-118, 168), Vector2(-96, 214), Vector2(100, 220), Vector2(126, 172), Vector2(176, 200), Vector2(146, 50), Vector2(118, -112)], _hair)
		Appearance.Hair.BUN:
			_pen.oval(Vector2(34, -172), Vector2(50, 46), _hair)
		Appearance.Hair.BRAIDS:
			for x: float in [-118.0, 118.0]:
				for step: int in 5:
					_pen.oval(Vector2(x + signf(x) * step * 4.0, 6 + step * 40.0), Vector2(23, 26), _hair)
				_pen.oval(Vector2(x + signf(x) * 20.0, 206), Vector2(13, 13), color)
		Appearance.Hair.FRINGE:
			_pen.cut([Vector2(-112, -110), Vector2(-134, 70), Vector2(-92, 96), Vector2(98, 98), Vector2(140, 68), Vector2(118, -108)], _hair)


func _draw_hair_front() -> void:
	var under_hat := look.extra() in [Appearance.Extra.CAP, Appearance.Extra.STRAW_HAT, Appearance.Extra.HELMET, Appearance.Extra.BERET]
	var shine := _hair.lightened(0.28)
	match look.hair():
		Appearance.Hair.SHORT, Appearance.Hair.BUN, Appearance.Hair.BRAIDS, Appearance.Hair.LONG:
			_pen.cut([Vector2(-108, -30), Vector2(-112, -92), Vector2(-64, -138), Vector2(10, -148), Vector2(86, -128), Vector2(118, -72), Vector2(110, -14), Vector2(92, -52), Vector2(66, -92), Vector2(-20, -84), Vector2(-76, -96), Vector2(-94, -56)], _hair)
			if look.hair() == Appearance.Hair.LONG:
				_pen.cut([Vector2(-20, -146), Vector2(-104, -98), Vector2(-122, 24), Vector2(-94, -10), Vector2(-66, -88), Vector2(20, -112)], _hair)
		Appearance.Hair.QUIFF:
			_pen.cut([Vector2(-104, -40), Vector2(-120, -120), Vector2(-150, -170), Vector2(-76, -164), Vector2(-60, -206), Vector2(10, -166), Vector2(66, -190), Vector2(78, -146), Vector2(120, -92), Vector2(110, -14), Vector2(86, -62), Vector2(50, -98), Vector2(-60, -92), Vector2(-90, -76)], _hair)
		Appearance.Hair.AFRO, Appearance.Hair.CURLY:
			_pen.blob([Vector2(-112, -34), Vector2(-104, -104), Vector2(-40, -136), Vector2(40, -138), Vector2(104, -104), Vector2(114, -30), Vector2(84, -78), Vector2(20, -98), Vector2(-50, -94), Vector2(-90, -74)], _hair, 0.0)
		Appearance.Hair.MOHAWK:
			_pen.cut([Vector2(-36, -108), Vector2(-76, -186), Vector2(-28, -172), Vector2(-24, -236), Vector2(18, -186), Vector2(56, -232), Vector2(56, -176), Vector2(98, -190), Vector2(70, -110), Vector2(20, -98)], _hair)
		Appearance.Hair.FRINGE:
			_pen.cut([Vector2(-118, 10), Vector2(-120, -96), Vector2(-60, -146), Vector2(30, -152), Vector2(104, -118), Vector2(124, -40), Vector2(114, 18), Vector2(94, -46), Vector2(60, -54), Vector2(34, -42), Vector2(4, -56), Vector2(-28, -42), Vector2(-60, -56), Vector2(-92, -44)], _hair)
	if look.hair() not in [Appearance.Hair.BALD, Appearance.Hair.AFRO, Appearance.Hair.CURLY] and not under_hat:
		_pen.stroke([Vector2(-70, -122), Vector2(-20, -132)], shine, 0.8, false)
		_pen.stroke([Vector2(0, -133), Vector2(16, -134)], shine, 0.8, false)


func _draw_glasses(dark: bool) -> void:
	var lens := Palette.INK if dark else Color(Palette.PAPER, 0.0)
	for side: int in 2:
		var center := Vector2(-58, -14) if side == 0 else Vector2(36, -18)
		var half := Vector2(34, 28) * (0.88 if side == 0 else 1.0)
		if dark:
			_pen.cut([center + Vector2(-half.x, -half.y * 0.8), center + Vector2(half.x, -half.y * 0.8), center + Vector2(half.x * 0.8, half.y * 0.8), center + Vector2(-half.x * 0.7, half.y)], lens)
			_pen.stroke([center + Vector2(-16, -8), center + Vector2(-4, -12)], Palette.TRANSIT, 0.7, false)
		else:
			var ring: Array[Vector2] = []
			for step: int in 21:
				ring.append(center + Vector2.from_angle(TAU * step / 20.0) * (half + Vector2(3, 5) + Vector2.ONE * maxf(face.eyes - 1.0, 0.0) * 22.0))
			_pen.stroke(ring, Palette.INK, 0.85)
	_pen.stroke([Vector2(-28, -20), Vector2(2, -22)], Palette.INK, 0.8, false)
	_pen.stroke([Vector2(70, -22), Vector2(106, -16)], Palette.INK, 0.8, false)


func _draw_extra() -> void:
	var dark := color.darkened(0.3)
	match look.extra():
		Appearance.Extra.CAP:
			_pen.blob([Vector2(-116, -70), Vector2(-104, -140), Vector2(-30, -176), Vector2(60, -170), Vector2(118, -118), Vector2(118, -62), Vector2(0, -86)], color)
			_pen.cut([Vector2(-196, -74), Vector2(-176, -98), Vector2(-60, -112), Vector2(34, -92), Vector2(28, -72), Vector2(-90, -66)], dark)
			_pen.cut([Vector2(-52, -152), Vector2(-40, -122), Vector2(-28, -122), Vector2(-40, -152)], Palette.PAPER, 0.0)
			_pen.cut([Vector2(-30, -154), Vector2(-18, -124), Vector2(-6, -124), Vector2(-18, -154)], Palette.PAPER, 0.0)
		Appearance.Extra.STRAW_HAT:
			var straw := Color("ecc873")
			_pen.blob([Vector2(-94, -84), Vector2(-84, -176), Vector2(0, -196), Vector2(88, -174), Vector2(100, -82)], straw)
			_pen.cut([Vector2(-96, -112), Vector2(-94, -88), Vector2(100, -86), Vector2(98, -112)], color, 0.6)
			_pen.blob([Vector2(-206, -66), Vector2(-120, -98), Vector2(0, -94), Vector2(124, -98), Vector2(210, -60), Vector2(110, -62), Vector2(0, -70), Vector2(-110, -64)], straw)
		Appearance.Extra.HELMET:
			_pen.blob([Vector2(-124, -68), Vector2(-118, -146), Vector2(-40, -194), Vector2(50, -192), Vector2(126, -142), Vector2(128, -64), Vector2(0, -84)], Palette.CLOCK)
			_pen.cut([Vector2(-26, -196), Vector2(-34, -92), Vector2(28, -92), Vector2(30, -196)], Palette.CLOCK.darkened(0.14), 0.6)
			_pen.cut([Vector2(-150, -78), Vector2(-140, -96), Vector2(132, -92), Vector2(140, -70), Vector2(0, -66)], Palette.CLOCK.darkened(0.1))
		Appearance.Extra.HOOPS:
			var ring: Array[Vector2] = []
			for step: int in 17:
				ring.append(Vector2(120, 62) + Vector2.from_angle(TAU * step / 16.0) * Vector2(20, 25))
			_pen.stroke(ring, Palette.INK, 1.5)
			_pen.stroke(ring, Palette.CLOCK, 0.7)
		Appearance.Extra.HEADPHONES:
			_pen.stroke([Vector2(-112, -30), Vector2(-108, -120), Vector2(0, -172), Vector2(112, -122), Vector2(118, -24)], Palette.INK, 3.2)
			_pen.stroke([Vector2(-112, -30), Vector2(-108, -120), Vector2(0, -172), Vector2(112, -122), Vector2(118, -24)], color, 1.4)
			_pen.blob([Vector2(94, -44), Vector2(138, -46), Vector2(148, 0), Vector2(136, 42), Vector2(94, 38)], color)
		Appearance.Extra.BERET:
			_pen.blob([Vector2(-128, -92), Vector2(-150, -140), Vector2(-60, -192), Vector2(70, -184), Vector2(146, -122), Vector2(120, -76), Vector2(0, -98)], color)
			_pen.stroke([Vector2(6, -188), Vector2(14, -210)], Palette.INK, 1.6, false)


func _draw_steam() -> void:
	if face.steam < 0.05:
		return
	for side: float in [-1.0, 1.0]:
		for puff: int in 3:
			var life := fposmod(time * 1.5 + puff / 3.0, 1.0)
			_pen.oval(Vector2(side * (130 + life * 110), -20 - life * 70), Vector2.ONE * (18 + life * 26) * face.steam, Palette.PAPER, 0.8)


func _draw_feelings() -> void:
	if face.steam > 0.05:
		for angle: float in [0.0, TAU / 3.0, TAU * 2.0 / 3.0]:
			var mark := Vector2(66, -92)
			_pen.stroke([mark + Vector2.from_angle(angle + 0.45) * 24 * face.steam, mark + Vector2.from_angle(angle + 1.0) * 9, mark + Vector2.from_angle(angle + 1.6) * 24 * face.steam], Palette.STRIKE, 0.9)
	if face.tears > 0.05:
		for side: int in 2:
			var from := Vector2(-62, 6) if side == 0 else Vector2(40, 4)
			var reach := 150.0 * face.tears
			var sway := sin(time * 9.0 + side) * 7.0
			_pen.blob([from + Vector2(-13, 0), from + Vector2(13, 0), from + Vector2(28 + sway, reach * 0.6), from + Vector2(20, reach), from + Vector2(-22, reach), from + Vector2(-26 + sway, reach * 0.55)], Palette.TRANSIT.lightened(0.35), 0.7)
	if face.sweat > 0.05:
		var slide := fposmod(time * 0.35, 1.0) * 26.0
		var drop := Vector2(88, -82 + slide)
		var size := 30.0 * face.sweat
		_pen.blob([drop + Vector2(0, -size * 1.35), drop + Vector2(size * 0.72, size * 0.25), drop + Vector2(0, size), drop + Vector2(-size * 0.72, size * 0.25)], Palette.SIGNED, 0.7)


func _draw_paper() -> void:
	var hide := (1.0 - face.paper) * 380.0
	var place := Transform2D(-0.24 + face.paper_tilt, Vector2(-128, 262 + hide))
	var keep := _pen.frame
	_pen.frame = keep * place
	_pen.cut([Vector2(-104, -132), Vector2(92, -138), Vector2(110, 150), Vector2(-96, 158)], Palette.PAPER)
	for row: int in 4:
		_pen.stroke([Vector2(-74, -98 + row * 30), Vector2(58 - (row % 2) * 40, -101 + row * 30)], Palette.INK, 0.75, false)
	for bar: int in 3:
		_pen.cut([Vector2(20 + bar * 20, 64), Vector2(32 + bar * 20, 64), Vector2(20 + bar * 20, 104), Vector2(8 + bar * 20, 104)], Palette.STRIKE, 0.0)
	# The back of the hand stays outside and four fingers fold over the sheet.
	_pen.blob([Vector2(-104, 8), Vector2(-146, 20), Vector2(-166, 70), Vector2(-152, 130), Vector2(-112, 142), Vector2(-84, 76)], _skin)
	for finger: int in 4:
		var y := 16.0 + finger * 32.0
		var reach := -44.0 - absf(finger - 1.4) * 7.0
		_pen.blob([Vector2(-116, y - 14), Vector2(reach - 10, y - 13), Vector2(reach + 4, y), Vector2(reach - 10, y + 13), Vector2(-116, y + 14)], _skin, 0.8)
	_pen.frame = keep
