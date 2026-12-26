class_name RoundPlate
extends Control
## The match at a glance, at the top of the board: the round, the goal if there is one and the time
## left if there is a limit.

const TALL := 44.0
const LETTERS := 25
const GOAL_LETTERS := 13
const LAST_MINUTE_MS := 60_000

var _round := 0
var _goal := ""
var _left_ms := -1.0
var _running := true


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_to_group(Season.GROUP)


## The day changed.
func dress() -> void:
	queue_redraw()


func refresh(data: MatchData, running: bool) -> void:
	_round = data.view.get("round", 0)
	_goal = GoalsText.reminder(data.room["goals"])
	var left: Variant = data.view.get("time_left_ms")
	_left_ms = -1.0 if left == null else float(left)
	_running = running
	queue_redraw()


func reach() -> float:
	return _words_wide() + _time_wide()


func _words_wide() -> float:
	return maxf(Kit.wide(Kit.UPRIGHT, "RODADA %d" % _round, LETTERS), Kit.wide(Kit.STRONG, _goal, GOAL_LETTERS)) + 44.0


func _time_wide() -> float:
	return Kit.wide(Kit.UPRIGHT, "00:00", LETTERS) + 40.0 if _left_ms >= 0.0 else 0.0


func _process(delta: float) -> void:
	if _left_ms <= 0.0 or not _running:
		return
	var before := ceili(_left_ms / 1000.0)
	_left_ms = maxf(0.0, _left_ms - delta * 1000.0)
	if ceili(_left_ms / 1000.0) != before:
		queue_redraw()


func _draw() -> void:
	var title := "RODADA %d" % _round
	var clock := GoalsText.clock(int(_left_ms)) if _left_ms >= 0.0 else ""
	var words := _words_wide()
	var time := _time_wide()
	var tall := TALL + (14.0 if not _goal.is_empty() else 0.0)
	var left := (size.x - words - time) / 2.0
	var whole := Rect2(left, 0, words + time, tall)
	# Cut corners at the top right and at the bottom left.
	Kit.plate(self, PackedVector2Array([
		whole.position + Vector2(12, 0), Vector2(whole.end.x - 8, 0), Vector2(whole.end.x, 9), Vector2(whole.end.x - 12, tall),
		Vector2(whole.position.x + 8, tall), Vector2(whole.position.x, tall - 9)]), Kit.CREAM)
	SeasonTrim.draw(self, left + 11.0, whole.end.x - 8.0, 0.0, 0.42)
	draw_string(Kit.UPRIGHT, Vector2(left, 32), title, HORIZONTAL_ALIGNMENT_CENTER, words, LETTERS, Palette.INK)
	if not _goal.is_empty():
		draw_string(Kit.STRONG, Vector2(left, 49), _goal, HORIZONTAL_ALIGNMENT_CENTER, words, GOAL_LETTERS, Palette.DEBT)
	if clock.is_empty():
		return
	var from := left + words
	var second := ceili(_left_ms / 1000.0)
	var ground := Palette.INK if _left_ms <= LAST_MINUTE_MS and second % 2 == 0 else Palette.STRIKE
	var slab := PackedVector2Array([Vector2(from + 6, 5), Vector2(whole.end.x - 10, 5), Vector2(whole.end.x - 5, 11), Vector2(whole.end.x - 16, tall - 5), Vector2(from - 6, tall - 5)])
	draw_colored_polygon(slab, ground)
	Kit.edge(self, slab, Palette.INK, 2.0)
	draw_string(Kit.UPRIGHT, Vector2(from - 4, tall / 2.0 + 10.0), clock, HORIZONTAL_ALIGNMENT_CENTER, time, LETTERS, Kit.CREAM)
