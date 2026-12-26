class_name CityTags
extends Control
## What is happening to the whole city now, one tag for each event, from the top right corner down.

const TALL := 27.0
const LETTERS := 14
const MOST := 3

var _lines: Array[String] = []


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


## Width that the tags take, from the right.
func reach() -> float:
	var most := 0.0
	for line: String in _lines:
		most = maxf(most, minf(Kit.wide(Kit.STRONG, line, LETTERS) + 54.0, size.x))
	return most


func refresh(data: MatchData) -> void:
	_lines.clear()
	for event: Dictionary in data.city().get("events", []):
		var rounds: int = event.get("rounds_left", 0)
		_lines.append("%s · %s" % [Cards.title(event["code"]), "1 rodada" if rounds == 1 else "%d rodadas" % rounds])
	if data.has_train():
		var rounds := data.gift_rounds()
		_lines.append("Presentes no tabuleiro · %s" % ("última rodada" if rounds <= 1 else "%d rodadas" % rounds))
	if _lines.size() > MOST:
		var hidden := _lines.size() - MOST + 1
		_lines.resize(MOST - 1)
		_lines.append("e mais %d" % hidden)
	queue_redraw()


func _draw() -> void:
	for index: int in _lines.size():
		var letters := Kit.fit(Kit.STRONG, _lines[index], LETTERS, size.x - 54.0)
		var wide := Kit.wide(Kit.STRONG, _lines[index], letters) + 48.0
		var top := index * (TALL + 6.0)
		var tag := Kit.slab(Rect2(size.x - wide - 6.0, top, wide, TALL), 7.0)
		Kit.plate(self, tag, Palette.CLOCK, 2.5, Vector2(3, 4))
		Icons.draw_solid(self, "city_event", Rect2(size.x - wide + 5.0, top + 5, 17, 17), Palette.STRIKE, Palette.CLOCK)
		draw_string(Kit.STRONG, Vector2(size.x - wide + 26.0, top + 19), _lines[index], HORIZONTAL_ALIGNMENT_LEFT, -1, letters, Palette.INK)
