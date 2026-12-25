class_name SecretParty
extends SecretAct
## The end, which does not end: the nine jump in front of a tunnel made of the city, the name of
## the group falls letter by letter and everybody dances to the song until somebody leaves.

const FROM := 34.0
const CITY := "res://art/stage/sz/city.webp"
const NAME_AT: Array[float] = [34.0, 35.0]
const RIBBON_AT := 36.0
const NEWS := "DLC SECRETA DESBLOQUEADA"
const KEYS_AT := 38.0
## From the left to the right, by the order of the cast. The ones behind stand between those in front.
const BEHIND: Array[int] = [0, 4, 6, 2]
const AHEAD: Array[int] = [1, 5, 8, 3, 7]
## Every so many beats, one of them takes the front.
const SOLO_EVERY := 4.0
const CONFETTI := 110
const PAINTS: Array[Color] = [Color("f4b025"), Color("cc262e"), Color("2149b8"), Color("fff6e4"), Color("66b89e")]

var _tunnel := ColorRect.new()
var _front := Control.new()
var _paint := ShaderMaterial.new()
## Kept here, because a drawing keeps no hold on its texture.
var _city: Texture2D


func _init() -> void:
	super()
	_paint.shader = preload("res://shaders/tunnel.gdshader")
	_tunnel.material = _paint
	_tunnel.set_anchors_preset(PRESET_FULL_RECT)
	_tunnel.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_tunnel)
	_front.mouse_filter = MOUSE_FILTER_IGNORE
	_front.set_anchors_preset(PRESET_FULL_RECT)
	_front.draw.connect(_draw_front)
	add_child(_front)


func _ready() -> void:
	_city = load(CITY) as Texture2D
	for index: int in 3:
		_paint.set_shader_parameter([&"first", &"second", &"third"][index], Places.picture(index % Places.ALL.size()))


## Strong on the beat and gone before the next one.
func _pulse() -> float:
	return 0.0 if Preferences.calm else exp(-fposmod(beat, 1.0) * 4.5)


func _move() -> void:
	_paint.set_shader_parameter(&"area", size)
	_paint.set_shader_parameter(&"pulse", _pulse())
	var rush := 1.6 * (1.0 - exp(-maxf(since(FROM), 0.0) * 2.2))
	_paint.set_shader_parameter(&"time", since(FROM) * (0.05 if Preferences.calm else 0.42) + rush - 0.05 * _pulse())
	_front.queue_redraw()


func _draw_front() -> void:
	if beat < FROM:
		return
	var shake := Vector2.ZERO
	for blow: float in [NAME_AT[0], NAME_AT[1], RIBBON_AT]:
		shake += tremble(since(blow), 22.0 * unit())
	_draw_name(shake)
	_draw_city()
	_draw_confetti()
	for index: int in BEHIND.size():
		_draw_one(BEHIND[index], (index - 1.5) * 0.182, 0.61, 0.895, index * 0.3 + 0.5)
	for index: int in AHEAD.size():
		_draw_one(AHEAD[index], (index - 2.0) * 0.182, 0.69, 1.0, absf(index - 2.0) * 0.3)
	_draw_ribbon(shake)
	var age := since(FROM)
	if age < 0.9 and not Preferences.calm:
		_front.draw_arc(size / 2.0, age * size.x * 1.1, 0.0, TAU, 128, Color(Kit.CREAM, 1.0 - age / 0.9), 70.0 * (1.0 - age / 0.9) * unit() + 1.0, true)
	if age < 0.16 and not Preferences.calm:
		_front.draw_rect(Rect2(Vector2.ZERO, size), Color(Kit.CREAM, 1.0 - age / 0.16))


func _draw_name(shake: Vector2) -> void:
	var letters := minf(272.0 * unit(), size.x * 0.212)
	var words: Array[String] = ["SZ", "BOYS"]
	var gap := letters * 0.24
	var wides: Array[float] = [Kit.wide(Kit.LETTERS, words[0], int(letters)), Kit.wide(Kit.LETTERS, words[1], int(letters))]
	var left := (size.x - wides[0] - wides[1] - gap) / 2.0
	for index: int in 2:
		var age := since(NAME_AT[index])
		if age < 0.0:
			break
		var grow := 1.0 + 2.6 * exp(-age * 13.0) + 0.02 * _pulse()
		var at := Vector2(left + wides[index] / 2.0 + index * (wides[0] + gap), size.y * 0.2 + 5.0 * sin(beat * PI / 4.0 + index) * unit()) + shake
		shout(_front, words[index], at, letters, -0.045, grow, Palette.CLOCK if index == 0 else Kit.CREAM, Palette.STRIKE, 0.075)


## The skyline comes up from under the ground.
func _draw_city() -> void:
	var rise := land(share(FROM + 0.4, FROM + 1.6))
	var wide := maxf(size.x * 1.06, 1.0)
	var tall := wide * _city.get_height() / _city.get_width()
	_front.draw_texture_rect(_city, Rect2((size.x - wide) / 2.0, size.y - tall * 0.92 * rise + 20.0 * unit(), wide, tall), false)


## `at` is the distance from the middle, `tall` the height and `foot` the ground, all in shares
## of the screen.
func _draw_one(index: int, at: float, tall: float, foot: float, late: float) -> void:
	var character := Cast.open_count() + index
	var picture := Cast.body(character, true)
	var comes := share(FROM + late, FROM + late + 1.1)
	if comes <= 0.0:
		return
	var high := size.y * tall
	var side := Vector2(high * picture.get_width() / picture.get_height(), high)
	# Half of them goes down while the other half goes up.
	var step := beat + (0.5 if index % 2 == 0 else 0.0)
	var hop := absf(sin(step * PI)) * 0.022 if not Preferences.calm else 0.0
	var lean := 0.035 * sin(step * PI) if not Preferences.calm else 0.0
	var squash := 0.045 * exp(-fposmod(step, 1.0) * 6.0) if not Preferences.calm else 0.0
	if index == _soloist():
		var part := _solo_share()
		hop += 0.13 * sin(PI * clampf(part * 2.2, 0.0, 1.0))
		lean += 0.14 * sin(part * TAU * 2.0) * (1.0 - part)
	var span := minf(size.x, size.y * 2.0)
	var ground := Vector2(size.x / 2.0 + at * span, size.y * (foot + (1.0 - land(comes)) * 1.2 - hop))
	_front.draw_set_transform(ground, lean, Vector2(1.0 + squash, 1.0 - squash))
	_front.draw_texture_rect(picture, Rect2(-side.x / 2.0, -side.y, side.x, side.y), false)
	_front.draw_set_transform(Vector2.ZERO)


## How many have jumped before the one of now, or less than zero while nobody has.
func _solo_count() -> int:
	return floori((beat - KEYS_AT - 2.0) / SOLO_EVERY)


## The first is the last of the cast, and nobody repeats before everybody has had a turn.
func _soloist() -> int:
	return -1 if beat < KEYS_AT + 2.0 else (_solo_count() * 5 + 8) % NINE


func _solo_share() -> float:
	return fposmod(beat - KEYS_AT - 2.0, SOLO_EVERY) / SOLO_EVERY


## First the news and then, each time somebody jumps, the name and what that one says. It turns
## over like a card.
func _draw_ribbon(shake: Vector2) -> void:
	var age := since(RIBBON_AT)
	if age < 0.0:
		return
	var comes := 1.0 - pow(1.0 - clampf(age / 0.2, 0.0, 1.0), 3.0)
	var index := _soloist()
	var words := NEWS
	var paint := Palette.STRIKE
	var turn := 1.0
	if index >= 0:
		var part := _solo_share()
		turn = minf(land(clampf(part / 0.1, 0.0, 1.0)), clampf((1.0 - part) / 0.05, 0.0, 1.0))
		if _solo_count() % 4 != 3:
			var character := Cast.open_count() + index
			words = "%s: %s" % [Cast.short_title(character).to_upper(), Cast.says(character).to_upper()]
			paint = Cast.color(character).darkened(0.25)
	var letters := Kit.fit(Kit.LETTERS, words, int(60 * unit()), size.x * 0.7)
	var wide := Kit.wide(Kit.LETTERS, words, letters) + 96.0 * unit()
	var tall := 80.0 * unit()
	var at := Vector2(size.x / 2.0 - (1.0 - comes) * size.x, size.y * 0.795) + shake
	_front.draw_set_transform(at, -0.03, Vector2(1.0, maxf(turn, 0.02)))
	var slab := Kit.slab(Rect2(-wide / 2.0, -tall / 2.0, wide, tall), 24.0 * unit())
	_front.draw_colored_polygon(Kit.moved(slab, Vector2(-18, 8) * unit()), Kit.CREAM)
	Kit.plate(_front, slab, paint, 7.0 * unit(), Vector2(10, 12) * unit())
	_front.draw_string_outline(Kit.LETTERS, Vector2(-wide / 2.0, letters * 0.36), words, HORIZONTAL_ALIGNMENT_CENTER, wide, letters, int(12 * unit()), Palette.INK)
	_front.draw_string(Kit.LETTERS, Vector2(-wide / 2.0, letters * 0.36), words, HORIZONTAL_ALIGNMENT_CENTER, wide, letters, Kit.CREAM)
	_front.draw_set_transform(Vector2.ZERO)


## Money, dice and paper, always behind the nine. Each piece knows its own way down.
func _draw_confetti() -> void:
	if Preferences.calm:
		return
	var time := since(KEYS_AT - 3.5)
	if time < 0.0:
		return
	for piece: int in CONFETTI:
		var is_near := piece % 5 == 2
		var luck := Vector2(fposmod(piece * 0.618034, 1.0), fposmod(piece * 0.414214, 1.0))
		var speed := lerpf(0.16, 0.34, luck.y) * (1.35 if is_near else 1.0)
		var fallen := time * speed - luck.y * 1.3
		if fallen < 0.0:
			continue
		var at := Vector2(luck.x + 0.03 * sin(time * 2.0 + piece), fposmod(fallen, 1.25) - 0.12) * size
		var turn := time * lerpf(-4.0, 4.0, luck.x) + piece
		var big := (15.0 if is_near else 9.0) * lerpf(0.8, 1.4, luck.y) * unit()
		_front.draw_set_transform(at, turn, Vector2(1.0, 0.25 + 0.75 * absf(cos(time * 3.0 + piece))) * big)
		match piece % 5:
			0:
				_front.draw_colored_polygon(Kit.box(Rect2(-1.5, -0.8, 3.0, 1.6)), Palette.INK)
				_front.draw_colored_polygon(Kit.box(Rect2(-1.3, -0.6, 2.6, 1.2)), Color("5fae6a"))
				_front.draw_circle(Vector2.ZERO, 0.38, Kit.CREAM)
			1:
				_front.draw_colored_polygon(Kit.box(Rect2(-1.1, -1.1, 2.2, 2.2)), Palette.INK)
				_front.draw_colored_polygon(Kit.box(Rect2(-0.9, -0.9, 1.8, 1.8)), Kit.CREAM)
				for spot: Vector2 in [Vector2(-0.4, -0.4), Vector2.ZERO, Vector2(0.4, 0.4)]:
					_front.draw_circle(spot, 0.19, Palette.STRIKE)
			_:
				_front.draw_colored_polygon(Kit.box(Rect2(-1.0, -0.5, 2.0, 1.0)), PAINTS[piece % PAINTS.size()])
	_front.draw_set_transform(Vector2.ZERO)
