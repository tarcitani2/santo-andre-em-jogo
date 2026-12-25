class_name Countdown
extends Control
## What is left of the ten seconds. The official deadline belongs to the server, so this only
## reads it: it stops with the table during a pause and never starts over.

signal last_seconds(second: int)

const URGENT := 3

var _deadline_ms := 0
var _total_ms := 1
var _paused_at_ms := 0
var _second := -1
var _caption := ""


func _init() -> void:
	custom_minimum_size = Vector2(262, 58)
	mouse_filter = MOUSE_FILTER_IGNORE


func start(remaining_ms: int, total_ms: int, paused: bool, caption: String) -> void:
	_deadline_ms = Time.get_ticks_msec() + remaining_ms
	_total_ms = maxi(total_ms, remaining_ms)
	_paused_at_ms = Time.get_ticks_msec() if paused else 0
	_caption = caption
	show()


## Stops or resumes with what is left.
func hold(paused: bool) -> void:
	if paused and _paused_at_ms == 0:
		_paused_at_ms = Time.get_ticks_msec()
	elif not paused and _paused_at_ms > 0:
		_deadline_ms += Time.get_ticks_msec() - _paused_at_ms
		_paused_at_ms = 0


func _process(_delta: float) -> void:
	if not visible:
		return
	queue_redraw()
	var second := ceili(_left_ms() / 1000.0)
	if second != _second:
		_second = second
		if _paused_at_ms == 0 and second > 0 and second <= URGENT:
			last_seconds.emit(second)


func _left_ms() -> int:
	return maxi(0, _deadline_ms - (_paused_at_ms if _paused_at_ms > 0 else Time.get_ticks_msec()))


## Digits have one width and never move. Only the colour gets urgent.
func _draw() -> void:
	var left := _left_ms()
	var urgent := ceili(left / 1000.0) <= URGENT
	var color := Palette.STRIKE if urgent else Palette.CLOCK
	Kit.plate(self, Kit.slab(Rect2(Vector2.ZERO, size - Vector2(4, 5)), 11.0), Palette.INK, 2.0, Vector2(4, 5))
	draw_string(Kit.STRONG, Vector2(24, 27), "Relógio parado" if _paused_at_ms > 0 else _caption, HORIZONTAL_ALIGNMENT_LEFT, size.x - 100, 16, Kit.CREAM)
	draw_string(Kit.UPRIGHT, Vector2(size.x - 92, 31), "%d,%d" % [left / 1000, left % 1000 / 100], HORIZONTAL_ALIGNMENT_RIGHT, 70, 28, color)
	var rail := Rect2(19, 38, size.x - 46.0, 8)
	draw_rect(rail, Palette.SLATE)
	draw_rect(Rect2(rail.position, Vector2(rail.size.x * clampf(float(left) / _total_ms, 0.0, 1.0), rail.size.y)), color)
