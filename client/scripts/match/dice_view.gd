class_name DiceView
extends Control
## Shows the two dice with juicy 2.5D comic bounces, squash-and-stretch, impact ticks, and a
## tilted sum badge. The numbers come from the server; the animation is only for show.

const SIDE := 72.0
const DEPTH := 12.0
const TUMBLE_SECONDS := 0.85
const HOLD_SECONDS := 2.4
const TOTAL_TALL := 62.0
const TOTAL_LETTERS := 56
const WORD_LETTERS := 34
const PIPS: Array[Array] = [
	[Vector2(0, 0)], [Vector2(-1, -1), Vector2(1, 1)], [Vector2(-1, -1), Vector2(0, 0), Vector2(1, 1)],
	[Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)],
	[Vector2(-1, -1), Vector2(1, -1), Vector2(0, 0), Vector2(-1, 1), Vector2(1, 1)],
	[Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 0), Vector2(1, 0), Vector2(-1, 1), Vector2(1, 1)],
]

var _dice: Array[int] = [1, 1]
var _time := INF


func _ready() -> void:
	custom_minimum_size = Vector2(360.0, 224.0)
	size = custom_minimum_size
	mouse_filter = MOUSE_FILTER_IGNORE
	modulate.a = 0.0


func roll(first: int, second: int) -> void:
	_dice = [first, second]
	_time = 0.0
	modulate.a = 1.0
	queue_redraw()


## Leaves at once: something larger is coming.
func dismiss() -> void:
	if _time != INF:
		_time = maxf(_time, TUMBLE_SECONDS + HOLD_SECONDS - 0.18)


func _process(delta: float) -> void:
	if _time == INF:
		return
	_time += delta
	var total := TUMBLE_SECONDS + HOLD_SECONDS
	modulate.a = clampf((total - _time) * 4.5, 0.0, 1.0)
	queue_redraw()
	if _time > total:
		_time = INF


func _draw() -> void:
	if _time == INF:
		return
	var calm := Preferences.calm
	var tumbling := not calm and _time < TUMBLE_SECONDS
	var ground_y := size.y * 0.43
	for index: int in 2:
		var t := 1.0 if calm else clampf(_time / TUMBLE_SECONDS, 0.0, 1.0)
		var delay := float(index) * 0.08
		var local_t := 1.0 if calm else clampf((_time - delay) / (TUMBLE_SECONDS - delay), 0.0, 1.0)
		var target_x := size.x * 0.5 + (float(index) - 0.5) * (SIDE + 36.0)
		var start_x := target_x - 140.0 + float(index) * 28.0
		var x := lerpf(start_x, target_x, _ease_out(local_t))
		var bounce := _bounce_height(local_t)
		var height := bounce * (96.0 if index == 0 else 82.0)
		var spin := (-0.12 if index == 0 else 0.11) + (0.0 if calm else pow(1.0 - local_t, 2.0) * (12.0 if index == 0 else -10.5))
		var squash := 0.0 if calm else _squash(local_t)
		var stretch := Vector2(1.0 + squash, 1.0 - squash * 0.85)
		var face := (int(_time * 26.0) + index * 3) % 6 if tumbling else _dice[index] - 1

		# Detached shadow shrinking and fading with air height.
		var shadow_scale := clampf(1.0 - height / 150.0, 0.45, 1.0)
		var shadow_w := SIDE * 0.56 * shadow_scale
		var shadow_h := 12.0 * shadow_scale
		var shadow_center := Vector2(x + 4.0, ground_y + SIDE * 0.5 + 8.0)
		draw_set_transform(shadow_center, 0.0)
		draw_colored_polygon(_ellipse(shadow_w, shadow_h), Color(Palette.INK, 0.34 * shadow_scale))

		# Impact burst ticks on the big landing bounces.
		if not calm and local_t > 0.35 and local_t < 0.92 and bounce < 0.14:
			draw_set_transform(Vector2(x, ground_y + SIDE * 0.48), 0.0)
			for side_dir: float in [-1.0, 1.0]:
				var tick_a := Vector2(side_dir * (SIDE * 0.55), -2.0)
				var tick_b := Vector2(side_dir * (SIDE * 0.82), -14.0)
				draw_line(tick_a, tick_b, Palette.CLOCK, 4.0, true)
				draw_line(tick_a + Vector2(0.0, 6.0), tick_b + Vector2(side_dir * 4.0, 4.0), Palette.INK, 3.0, true)

		# 2.5D extruded comic die.
		var center := Vector2(x, ground_y - height)
		draw_set_transform(center, spin, stretch)
		var half := Vector2.ONE * SIDE / 2.0
		# Right and bottom bevel faces for chunky 2.5D depth.
		var right_side := PackedVector2Array([
			Vector2(half.x, -half.y),
			Vector2(half.x + DEPTH * 0.7, -half.y + DEPTH * 0.7),
			Vector2(half.x + DEPTH * 0.7, half.y + DEPTH * 0.7),
			Vector2(half.x, half.y),
		])
		var bottom_side := PackedVector2Array([
			Vector2(-half.x, half.y),
			Vector2(half.x, half.y),
			Vector2(half.x + DEPTH * 0.7, half.y + DEPTH * 0.7),
			Vector2(-half.x + DEPTH * 0.7, half.y + DEPTH * 0.7),
		])
		draw_colored_polygon(right_side, Palette.PAPER.darkened(0.24))
		Kit.edge(self, right_side, Palette.INK, 3.5)
		draw_colored_polygon(bottom_side, Palette.PAPER.darkened(0.36))
		Kit.edge(self, bottom_side, Palette.INK, 3.5)
		# Main front face.
		var face_rect := Rect2(-half, Vector2.ONE * SIDE)
		draw_rect(face_rect, Kit.CREAM)
		draw_rect(face_rect.grow(-4.0), Palette.PAPER, false, 2.0)
		draw_rect(face_rect, Palette.INK, false, 4.5)
		for pip: Vector2 in PIPS[face]:
			var pos := pip * SIDE * 0.255
			var pip_color := Palette.STRIKE if face == 0 else Palette.INK
			draw_circle(pos + Vector2(1.0, 1.5), SIDE * 0.095, Color(Palette.INK, 0.22), true, -1.0, true)
			draw_circle(pos, SIDE * 0.095, pip_color, true, -1.0, true)
		# Subtle comic speed trail while flying.
		if tumbling and t < 0.7:
			draw_set_transform(Vector2(x - 42.0, ground_y - height + 10.0), 0.0)
			draw_line(Vector2(-28.0, -6.0), Vector2(4.0, -6.0), Color(Palette.PAPER, 0.65), 3.0, true)
			draw_line(Vector2(-20.0, 6.0), Vector2(6.0, 6.0), Color(Palette.CLOCK, 0.65), 3.0, true)

	draw_set_transform(Vector2.ZERO)

	if not tumbling:
		_draw_total(1.0 if calm else clampf((_time - TUMBLE_SECONDS) / 0.14, 0.0, 1.0))


## The number everybody is waiting for: large and cream over red, or over ink when it is a double,
## with a thick line of ink so it reads over anything.
func _draw_total(pop: float) -> void:
	var is_double := _dice[0] == _dice[1]
	var number := str(_dice[0] + _dice[1])
	var word := "DUPLA!" if is_double else ""
	var number_wide := Kit.wide(Kit.UPRIGHT, number, TOTAL_LETTERS)
	var word_wide := Kit.wide(Kit.LETTERS, word, WORD_LETTERS) + 16.0 if is_double else 0.0
	var wide := number_wide + word_wide + 64.0
	draw_set_transform(Vector2(size.x * 0.5, size.y * 0.84), -0.05, Vector2.ONE * lerpf(0.55, 1.0, _ease_out_back(pop)))
	var plate := Rect2(-wide / 2.0, -TOTAL_TALL / 2.0, wide, TOTAL_TALL)
	Kit.plate(self, Kit.slab(plate.grow(5.0), 13.0), Palette.CLOCK, 3.5, Vector2(5, 7))
	Kit.plate(self, Kit.slab(plate, 12.0), Palette.INK if is_double else Palette.STRIKE, 3.0, Vector2.ZERO)
	var left := -(number_wide + word_wide) / 2.0
	if is_double:
		draw_string(Kit.LETTERS, Vector2(left, WORD_LETTERS * 0.36), word, HORIZONTAL_ALIGNMENT_LEFT, -1, WORD_LETTERS, Palette.CLOCK)
	var base := Vector2(left + word_wide, TOTAL_LETTERS * 0.36)
	draw_string_outline(Kit.UPRIGHT, base + Vector2(0, 3), number, HORIZONTAL_ALIGNMENT_LEFT, -1, TOTAL_LETTERS, 12, Palette.INK)
	draw_string(Kit.UPRIGHT, base, number, HORIZONTAL_ALIGNMENT_LEFT, -1, TOTAL_LETTERS, Kit.CREAM)
	draw_set_transform(Vector2.ZERO)


## Three damped bounces from 0..1.
func _bounce_height(t: float) -> float:
	if t >= 1.0:
		return 0.0
	if t < 0.44:
		return sin(t / 0.44 * PI)
	if t < 0.74:
		return sin((t - 0.44) / 0.30 * PI) * 0.42
	return sin((t - 0.74) / 0.26 * PI) * 0.16


func _squash(t: float) -> float:
	if t < 0.44 or t >= 1.0:
		return 0.0
	if t < 0.52:
		return (1.0 - (t - 0.44) / 0.08) * 0.2
	if t >= 0.74 and t < 0.82:
		return (1.0 - (t - 0.74) / 0.08) * 0.11
	return 0.0


func _ease_out(t: float) -> float:
	return 1.0 - pow(1.0 - t, 3.0)


func _ease_out_back(t: float) -> float:
	var c := 1.70158
	return 1.0 + (c + 1.0) * pow(t - 1.0, 3.0) + c * pow(t - 1.0, 2.0)


func _ellipse(rx: float, ry: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i: int in 14:
		var a := TAU * float(i) / 14.0
		pts.append(Vector2(cos(a) * rx, sin(a) * ry))
	return pts
