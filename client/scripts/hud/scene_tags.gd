class_name SceneTags
extends Control
## What is written over the window: the place on the left, the match on the right and the last
## thing that happened under it.

const STRONG: Font = preload("res://fonts/sinalizacao_negrito.tres")
const TEXT: Font = preload("res://fonts/sinalizacao.tres")
const LETTERS: Font = preload("res://fonts/trilho.ttf")
const NEWS_SECONDS := 6.0
const LAST_MINUTE_MS := 60_000

var _place := ""
var _district := ""
var _round := 0
var _goal := ""
var _events: Array = []
var _notice := ""
var _notice_grave := false
var _news := ""
var _news_left := 0.0
var _time_left_ms := -1.0
var _running := true


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


## Another match has other news.
func clear() -> void:
	_news_left = 0.0
	_notice = ""
	queue_redraw()


func refresh(data: MatchData, space: int, running: bool) -> void:
	var item: Dictionary = data.spaces()[space]
	_place = item["name"]
	_district = data.neighborhood(item["neighborhood"])["name"] if item["kind"] == "street" else "Santo André"
	_round = data.view.get("round", 0)
	_goal = GoalsText.reminder(data.room["goals"])
	_events = data.city().get("events", [])
	var left: Variant = data.view.get("time_left_ms")
	_time_left_ms = -1.0 if left == null else float(left)
	_running = running
	queue_redraw()


## Stays until something replaces it: a pause, or why a command was refused.
func notice(text: String, grave := false) -> void:
	_notice = text
	_notice_grave = grave
	queue_redraw()


func tell(text: String) -> void:
	if not text.is_empty():
		_news = text
		_news_left = NEWS_SECONDS
		queue_redraw()


func _process(delta: float) -> void:
	if _time_left_ms > 0.0 and _running:
		var before := ceili(_time_left_ms / 1000.0)
		_time_left_ms = maxf(0.0, _time_left_ms - delta * 1000.0)
		if ceili(_time_left_ms / 1000.0) != before:
			queue_redraw()
	if _news_left > 0.0:
		_news_left -= delta
		if _news_left < 0.4:
			queue_redraw()


func _draw() -> void:
	_draw_place()
	_draw_match()
	if not _notice.is_empty():
		_draw_strip(_notice, size.y * 0.5 - 20.0, Palette.DEBT if _notice_grave else Palette.INK, 1.0)
	elif _news_left > 0.0:
		_draw_strip(_news, size.y - 118.0, Palette.INK, clampf(_news_left / 0.4, 0.0, 1.0))


func _draw_place() -> void:
	var letters := 25
	var width := maxf(LETTERS.get_string_size(_place, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x, STRONG.get_string_size(_district, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x) + 38.0
	draw_colored_polygon(PackedVector2Array([Vector2(0, 12), Vector2(width, 12), Vector2(width - 12, 66), Vector2(0, 66)]), Palette.INK)
	draw_rect(Rect2(0, 12, 6, 54), Palette.STRIKE)
	draw_string(STRONG, Vector2(18, 31), _district, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("c9cbe0"))
	draw_string(LETTERS, Vector2(18, 58), _place, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, Palette.PAPER)


func _draw_match() -> void:
	var lines: Array[String] = ["Rodada %d" % _round]
	if not _goal.is_empty():
		lines.append(_goal)
	for event: Dictionary in _events:
		var rounds: int = event.get("rounds_left", 0)
		lines.append("%s, mais %s" % [Cards.title(event["code"]), "1 rodada" if rounds == 1 else "%d rodadas" % rounds])
	var clock := GoalsText.clock(int(_time_left_ms)) if _time_left_ms >= 0.0 else ""
	var width := 0.0
	for line: String in lines:
		width = maxf(width, STRONG.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x)
	width += 34.0 + (66.0 if not clock.is_empty() else 0.0)
	var left := size.x - width
	var height := 14.0 + lines.size() * 19.0
	draw_colored_polygon(PackedVector2Array([Vector2(left - 10, 12), Vector2(size.x, 12), Vector2(size.x, 12 + height), Vector2(left + 2, 12 + height)]), Palette.INK)
	for index: int in lines.size():
		draw_string(STRONG, Vector2(left + 12, 31 + index * 19), lines[index], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Palette.PAPER if index == 0 else (Color("c9cbe0") if index == 1 and not _goal.is_empty() else Palette.CLOCK))
	if not clock.is_empty():
		draw_string(LETTERS, Vector2(size.x - 78, 34), clock, HORIZONTAL_ALIGNMENT_RIGHT, 68, 22, Palette.STRIKE if _time_left_ms <= LAST_MINUTE_MS else Palette.CLOCK)


func _draw_strip(text: String, top: float, color: Color, share: float) -> void:
	var letters := 18
	var room := size.x - 60.0
	var width := minf(STRONG.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x, room) + 44.0
	var left := (size.x - width) / 2.0
	draw_colored_polygon(PackedVector2Array([Vector2(left + 8, top), Vector2(left + width + 8, top), Vector2(left + width - 4, top + 34), Vector2(left - 4, top + 34)]), Color(color, 0.95 * share))
	draw_string(STRONG, Vector2(left + 22, top + 23), text, HORIZONTAL_ALIGNMENT_LEFT, room, letters, Color(Palette.PAPER, share))
