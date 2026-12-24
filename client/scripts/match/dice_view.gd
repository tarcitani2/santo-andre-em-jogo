class_name DiceView
extends Control
## Shows the two dice for a moment. The numbers come from the server; the tumble is only for show.

const SIDE := 58.0
const TUMBLE_SECONDS := 0.45
const HOLD_SECONDS := 2.0
const PIPS: Array[Array] = [
	[Vector2(0, 0)], [Vector2(-1, -1), Vector2(1, 1)], [Vector2(-1, -1), Vector2(0, 0), Vector2(1, 1)],
	[Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)],
	[Vector2(-1, -1), Vector2(1, -1), Vector2(0, 0), Vector2(-1, 1), Vector2(1, 1)],
	[Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 0), Vector2(1, 0), Vector2(-1, 1), Vector2(1, 1)],
]

var _dice: Array[int] = [1, 1]
var _time := INF


func _ready() -> void:
	custom_minimum_size = Vector2(SIDE * 2.0 + 40.0, SIDE + 24.0)
	mouse_filter = MOUSE_FILTER_IGNORE
	modulate.a = 0.0


func roll(first: int, second: int) -> void:
	_dice = [first, second]
	_time = 0.0


func _process(delta: float) -> void:
	if _time == INF:
		return
	_time += delta
	modulate.a = clampf((TUMBLE_SECONDS + HOLD_SECONDS - _time) * 4.0, 0.0, 1.0)
	queue_redraw()
	if _time > TUMBLE_SECONDS + HOLD_SECONDS:
		_time = INF


func _draw() -> void:
	var tumbling := _time < TUMBLE_SECONDS
	for index: int in 2:
		var left := maxf(0.0, 1.0 - _time / TUMBLE_SECONDS)
		var spin := (-0.1 if index == 0 else 0.08) + left * (7.0 if index == 0 else -6.0)
		var center := Vector2(size.x / 2.0 + (index - 0.5) * (SIDE + 16.0), size.y / 2.0 - sin(left * PI) * 26.0)
		draw_set_transform(center + Vector2(3, 5), spin)
		_draw_face(Color(Palette.ASPHALT, 0.4))
		draw_set_transform(center, spin)
		_draw_face(Palette.ENAMEL)
		var face := (int(_time * 24.0) + index * 2) % 6 if tumbling else _dice[index] - 1
		for pip: Vector2 in PIPS[face]:
			draw_circle(pip * SIDE * 0.26, SIDE * 0.095, Palette.BRUSH if face == 0 else Palette.PLATE, true, -1.0, true)


func _draw_face(color: Color) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(11)
	draw_style_box(box, Rect2(-Vector2.ONE * SIDE / 2.0, Vector2.ONE * SIDE))
