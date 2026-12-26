class_name SeasonSky
extends Control
## What goes on in the air of the city on each holiday: snow, fireworks, balloons, kites. Everything
## comes from the time and from its own number, so nothing is kept from one frame to the next.
## With less movement it is a still picture.

enum Way { FALL, RISE, EMBERS, FIREWORKS, KITES }


class Motion:
	var way: Way
	## The pieces of the season that fly, by the start of their name.
	var piece: String
	var count: int
	var tall: float
	## Screens per second.
	var speed: float

	func _init(way_: Way, piece_ := "", count_ := 0, tall_ := 0.0, speed_ := 0.0) -> void:
		way = way_
		piece = piece_
		count = count_
		tall = tall_
		speed = speed_


const STILL_AT := 7.35
## Where the city starts to show behind the slab.
const LEFT := 390.0
const SHELLS := 4
const SHELL_SECONDS := 2.8
const RAYS := 22
const SHELL_COLORS: Array[Color] = [Color("ffd24a"), Color("fffaf0"), Color("7fe0ff"), Color("ff7bb8"), Color("9dff9a")]
const KITES_AT: Array[Vector2] = [Vector2(0.12, 0.3), Vector2(0.4, 0.17), Vector2(0.86, 0.46)]

## Holidays that are not here leave the air alone.
static var _motions: Dictionary[String, Motion] = {
	"natal": Motion.new(Way.FALL, "voa", 50, 19.0, 0.085),
	"ano_novo": Motion.new(Way.FIREWORKS),
	"carnaval": Motion.new(Way.FALL, "solto", 44, 21.0, 0.12),
	"pascoa": Motion.new(Way.FALL, "solto", 9, 30.0, 0.075),
	"aniversario_da_cidade": Motion.new(Way.RISE, "voa", 9, 118.0, 0.05),
	"corpus_christi": Motion.new(Way.FALL, "solto", 20, 25.0, 0.06),
	"festa_junina": Motion.new(Way.EMBERS, "", 34, 5.0, 0.16),
	"independencia": Motion.new(Way.FALL, "solto", 34, 24.0, 0.11),
	"padroeira": Motion.new(Way.KITES, "voa", 3, 176.0),
	"finados": Motion.new(Way.FALL, "solto", 12, 25.0, 0.04),
	"republica": Motion.new(Way.FALL, "solto", 14, 18.0, 0.06),
}

var _time := STILL_AT


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_anchors_preset(PRESET_FULL_RECT)
	resized.connect(queue_redraw)


func _process(delta: float) -> void:
	if not is_visible_in_tree() or Preferences.calm or not _motions.has(Season.shown()):
		return
	_time += delta
	queue_redraw()


func _draw() -> void:
	var motion: Motion = _motions.get(Season.shown())
	if motion == null:
		return
	match motion.way:
		Way.FALL, Way.RISE:
			_drift(motion)
		Way.EMBERS:
			_glow(motion)
		Way.FIREWORKS:
			for shell: int in SHELLS:
				_burst(shell)
		Way.KITES:
			_fly(motion)
	draw_set_transform(Vector2.ZERO)


## A number of its own for each thing, from 0 to 1.
static func _own(index: int, salt: float) -> float:
	return fposmod(sin(index * 12.9898 + salt * 78.233) * 43758.5453, 1.0)


func _place(index: int, motion: Motion) -> Vector2:
	var pace := motion.speed * (0.7 + 0.6 * _own(index, 2.0))
	var share := fposmod(_own(index, 1.0) + _time * pace, 1.0)
	if motion.way != Way.FALL:
		share = 1.0 - share
	var sway := sin(_time * (0.5 + _own(index, 4.0)) + index) * 16.0
	return Vector2(lerpf(LEFT, size.x, _own(index, 3.0)) + sway, lerpf(-motion.tall, size.y + motion.tall, share))


func _drift(motion: Motion) -> void:
	var pieces := Season.pieces(motion.piece)
	if pieces.is_empty():
		return
	for index: int in motion.count:
		var picture := pieces[index % pieces.size()]
		var tall := motion.tall * (0.7 + 0.6 * _own(index, 5.0))
		var box := picture.get_size() * tall / picture.get_height()
		# A balloon only sways; paper and petals turn over.
		var angle := 0.1 * sin(_time * 0.9 + index) if motion.way == Way.RISE else _own(index, 6.0) * TAU + _time * (_own(index, 7.0) - 0.5) * 1.6
		draw_set_transform(_place(index, motion), angle)
		draw_texture_rect(picture, Rect2(box / -2.0, box), false)


func _glow(motion: Motion) -> void:
	for index: int in motion.count:
		var at := _place(index, motion)
		var life := clampf(at.y / size.y, 0.0, 1.0)
		var radius := motion.tall * (0.4 + 0.8 * _own(index, 5.0)) * life
		draw_circle(at, radius + 3.0, Color(Color("ef7f2e"), 0.35 * life), true, -1.0, true)
		draw_circle(at, radius, Color(Color("ffd24a"), 0.4 + 0.6 * life), true, -1.0, true)


func _fly(motion: Motion) -> void:
	var pieces := Season.pieces(motion.piece)
	for index: int in mini(pieces.size(), KITES_AT.size()):
		var box := pieces[index].get_size() * motion.tall * (1.0 - 0.18 * index) / pieces[index].get_height()
		var at := Vector2(lerpf(LEFT + 160.0, size.x, KITES_AT[index].x), size.y * KITES_AT[index].y)
		at += Vector2(sin(_time * 0.6 + index * 2.0) * 22.0, cos(_time * 0.9 + index) * 12.0)
		draw_set_transform(at, 0.3 + 0.16 * sin(_time * 0.8 + index * 1.7))
		draw_texture_rect(pieces[index], Rect2(box / -2.0, box), false)


## One shell after the other, each time in another place and colour.
func _burst(shell: int) -> void:
	var clock := _time / SHELL_SECONDS + float(shell) / SHELLS
	var round_ := int(clock) * SHELLS + shell
	var share := fposmod(clock, 1.0)
	var at := Vector2(lerpf(LEFT + 260.0, size.x - 90.0, _own(round_, 1.0)), size.y * lerpf(0.14, 0.44, _own(round_, 2.0)))
	var color := SHELL_COLORS[round_ % SHELL_COLORS.size()]
	if share < 0.22:
		# The rocket on its way up.
		var climb := share / 0.22
		var head := Vector2(at.x, lerpf(size.y, at.y, 1.0 - (1.0 - climb) * (1.0 - climb)))
		draw_line(head, head + Vector2(0, 46.0 * (1.0 - climb) + 8.0), color, 4.0, true)
		return
	var life := (share - 0.22) / 0.78
	var reach := size.y * (0.14 + 0.09 * _own(round_, 3.0)) * (1.0 - pow(1.0 - life, 3.0))
	var fade := clampf((1.0 - life) * 2.2, 0.0, 1.0)
	for ray: int in RAYS:
		var way := Vector2.from_angle(TAU * ray / RAYS + _own(round_, 4.0)) * (1.0 if ray % 2 == 0 else 0.66)
		var fall := Vector2(0, 46.0 * life * life)
		var tip := at + way * reach + fall
		var tail := at + way * reach * lerpf(0.3, 0.86, life) + fall * 0.7
		draw_line(tail, tip, Color(Palette.INK, 0.5 * fade), 8.0, true)
		draw_line(tail, tip, Color(color if ray % 2 == 0 else color.lightened(0.5), fade), 4.0, true)
		draw_circle(tip, 5.0, Color(color.lightened(0.6), fade), true, -1.0, true)
