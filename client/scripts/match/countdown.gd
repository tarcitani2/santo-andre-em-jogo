class_name Countdown
extends Control
## What is left of the ten seconds. The official deadline belongs to the server.

signal last_seconds(second: int)

const LETTERS: Font = preload("res://fonts/cartaz.ttf")
const STRONG: Font = preload("res://fonts/sinalizacao_negrito.tres")
const URGENT := 3

var _deadline_ms := 0
var _total_ms := 1
var _paused_at_ms := 0
var _second := -1


func start(remaining_ms: int, total_ms: int, paused: bool) -> void:
	_deadline_ms = Time.get_ticks_msec() + remaining_ms
	_total_ms = maxi(total_ms, remaining_ms)
	_paused_at_ms = Time.get_ticks_msec() if paused else 0
	custom_minimum_size = Vector2(0, 64)


## Stops or resumes with what is left.
func hold(paused: bool) -> void:
	if paused and _paused_at_ms == 0:
		_paused_at_ms = Time.get_ticks_msec()
	elif not paused and _paused_at_ms > 0:
		_deadline_ms += Time.get_ticks_msec() - _paused_at_ms
		_paused_at_ms = 0


func _process(_delta: float) -> void:
	queue_redraw()
	var second := ceili(_left_ms() / 1000.0)
	if second != _second:
		_second = second
		if _paused_at_ms == 0 and second > 0 and second <= URGENT:
			last_seconds.emit(second)


func _left_ms() -> int:
	return maxi(0, _deadline_ms - (_paused_at_ms if _paused_at_ms > 0 else Time.get_ticks_msec()))


func _draw() -> void:
	var left := _left_ms()
	var second := ceili(left / 1000.0)
	var urgent := second <= URGENT
	var pulse := 1.0 + (0.22 * (left % 1000) / 1000.0 if urgent and _paused_at_ms == 0 else 0.0)
	var number := str(second)
	var letters := int(50 * pulse)
	var width := LETTERS.get_string_size(number, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x
	draw_string(LETTERS, Vector2(32 - width / 2.0, 46), number, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, Palette.POSTER)
	draw_string(STRONG, Vector2(72, 28), "Relógio parado" if _paused_at_ms > 0 else "Alguém paga mais?", HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Palette.ENAMEL)
	var bar := Rect2(72, 40, size.x - 72, 10)
	draw_rect(bar, Color(Palette.ENAMEL, 0.22))
	bar.size.x *= clampf(float(left) / _total_ms, 0.0, 1.0)
	draw_rect(bar, Palette.BRUSH if urgent else Palette.POSTER)
