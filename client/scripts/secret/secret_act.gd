class_name SecretAct
extends Control
## One part of the secret show. Everything on it is a drawing of one moment, `beat`, so the show
## may jump to any point and always looks the same there.

const BEAT := 60.0 / 130.0
const NINE := 9

var beat := 0.0


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_FULL_RECT)
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	texture_repeat = TEXTURE_REPEAT_ENABLED


## Goes to a moment of the song, in beats.
func play(now: float) -> void:
	beat = now
	_move()
	queue_redraw()


## For what is not a drawing.
func _move() -> void:
	pass


## Pixels of this window for each one of a window 720 tall.
func unit() -> float:
	return size.y / 720.0


## Seconds since a moment of the song.
func since(when: float) -> float:
	return (beat - when) * BEAT


## From 0 to 1 between two moments of the song.
func share(from: float, to: float) -> float:
	return clampf((beat - from) / (to - from), 0.0, 1.0)


## Arrives fast and goes a little past the point before resting.
static func land(part: float) -> float:
	var left := 1.0 - part
	return 1.0 - left * left * (1.0 - 1.9 * part)


## A blow that shakes everything and dies out.
static func tremble(time: float, strength: float, speed := 1.0) -> Vector2:
	if time < 0.0 or Preferences.calm:
		return Vector2.ZERO
	return Vector2(sin(time * 91.0 * speed), cos(time * 77.0 * speed)) * strength * exp(-time * 6.5)


## Huge letters with a body behind them, centred on a point.
func shout(on: CanvasItem, text: String, at: Vector2, letters: float, lean: float, grow: float, face: Color, side: Color, depth := 0.07) -> void:
	var tall := maxi(8, int(letters))
	var wide := Kit.wide(Kit.LETTERS, text, tall)
	on.draw_set_transform(at, lean, Vector2.ONE * grow)
	var base := Vector2(-wide / 2.0, tall * 0.36)
	var ink := maxi(6, int(tall * 0.13))
	var steps := 7
	var deep := Vector2(tall * depth, tall * depth * 1.15)
	on.draw_string_outline(Kit.LETTERS, base + deep, text, HORIZONTAL_ALIGNMENT_LEFT, -1, tall, ink, Palette.INK)
	for step: int in steps:
		on.draw_string_outline(Kit.LETTERS, base + deep * (1.0 - float(step) / steps), text, HORIZONTAL_ALIGNMENT_LEFT, -1, tall, ink, Palette.INK)
	for step: int in steps:
		on.draw_string(Kit.LETTERS, base + deep * (1.0 - float(step) / steps), text, HORIZONTAL_ALIGNMENT_LEFT, -1, tall, side)
	on.draw_string_outline(Kit.LETTERS, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, tall, ink / 2, Palette.INK)
	on.draw_string(Kit.LETTERS, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, tall, face)
	on.draw_set_transform(Vector2.ZERO)


## A star of torn paper.
func star(on: CanvasItem, at: Vector2, far: float, tips: int, turn: float, color: Color, inner := 0.6) -> void:
	if far < 2.0:
		return
	var shape := PackedVector2Array()
	for tip: int in tips * 2:
		var reach := far * ((1.0 + 0.22 * sin(tip * 4.7)) if tip % 2 == 0 else inner)
		shape.append(at + Vector2.from_angle(TAU * tip / (tips * 2.0) + turn) * reach)
	on.draw_colored_polygon(shape, color)


## A house key lying on its side, with the ring at the origin and the teeth to the right.
func draw_key(on: CanvasItem, place: Transform2D, long: float) -> void:
	var ring := PackedVector2Array()
	var hole := PackedVector2Array()
	for step: int in 28:
		var way := Vector2.from_angle(TAU * step / 28.0)
		ring.append(way * long * 0.24)
		hole.append(way * long * 0.12)
	var stem := PackedVector2Array([Vector2(0.18, -0.055), Vector2(0.98, -0.055), Vector2(1.03, 0.0), Vector2(0.98, 0.055), Vector2(0.95, 0.055), Vector2(0.95, 0.2), Vector2(0.87, 0.2),
		Vector2(0.87, 0.13), Vector2(0.81, 0.13), Vector2(0.81, 0.22), Vector2(0.72, 0.22), Vector2(0.72, 0.055), Vector2(0.18, 0.055)])
	stem = Transform2D(0.0, Vector2.ONE * long, 0.0, Vector2.ZERO) * stem
	on.draw_set_transform_matrix(place)
	for part: PackedVector2Array in [stem, ring]:
		Kit.edge(on, part, Palette.INK, long * 0.085)
	on.draw_colored_polygon(stem, Palette.CLOCK)
	on.draw_colored_polygon(ring, Palette.CLOCK)
	on.draw_line(Vector2(long * 0.24, -long * 0.022), Vector2(long * 0.95, -long * 0.022), Kit.GOLD_LIGHT, long * 0.03, true)
	on.draw_arc(Vector2.ZERO, long * 0.19, PI * 0.95, PI * 1.6, 14, Color.WHITE, long * 0.03, true)
	on.draw_colored_polygon(hole, Palette.INK)
	on.draw_set_transform(Vector2.ZERO)
