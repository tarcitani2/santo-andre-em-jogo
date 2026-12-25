class_name News
extends Control
## Translucent chat-style log of recent public events tucked in the bottom-left corner so it stays
## readable without competing with the board or action buttons.

const MAX_ENTRIES := 6
const FONT_SIZE := 12
const LINE_STEP := 15.0
const PAD_X := 10.0
const PAD_Y := 8.0
const ENTER_SECONDS := 0.24

var _entries: Array[Dictionary] = []
var _entered := 1.0


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true


## Another match has other news.
func clear() -> void:
	_entries.clear()
	queue_redraw()


func tell(text: String, kind := "") -> void:
	if text.is_empty():
		return
	_entries.append({"text": text, "kind": kind})
	while _entries.size() > MAX_ENTRIES:
		_entries.pop_front()
	_entered = 1.0 if Preferences.calm else 0.0
	queue_redraw()


## Something larger is on the screen: softly dim the log while the cutscene plays.
func step_aside(is_aside: bool, delta: float) -> void:
	modulate.a = move_toward(modulate.a, 0.14 if is_aside else 1.0, delta * 7.0)


func _process(delta: float) -> void:
	if _entered < 1.0:
		_entered = minf(1.0, _entered + delta / ENTER_SECONDS)
		queue_redraw()


func _draw() -> void:
	if _entries.is_empty() or size.x < 60.0 or size.y < 30.0:
		return
	var rect := Rect2(Vector2.ZERO, size)
	draw_rect(rect, Color(Palette.INK, 0.44))
	draw_rect(rect, Color(Palette.PAPER, 0.18), false, 1.5)

	var text_w := size.x - PAD_X * 2.0
	var push := pow(1.0 - _entered, 3.0) * 14.0
	# Measure wrapped lines from newest (bottom) upward so the latest event is always visible.
	var blocks: Array[Dictionary] = []
	for index: int in _entries.size():
		var rev := _entries.size() - 1 - index
		var entry := _entries[rev]
		var wrapped := _wrap(String(entry["text"]), text_w)
		blocks.append({"lines": wrapped, "age": index})

	var cursor_y := size.y - PAD_Y + push
	for block: Dictionary in blocks:
		var lines: Array[String] = block["lines"]
		var age: int = block["age"]
		var alpha := clampf(0.95 - float(age) * 0.14, 0.35, 0.95)
		var color := Color(Palette.PAPER if age == 0 else Palette.PAPER.darkened(0.08), alpha)
		var font := Kit.STRONG if age == 0 else Kit.TEXT
		cursor_y -= float(lines.size()) * LINE_STEP
		if cursor_y < PAD_Y - LINE_STEP:
			break
		for line_index: int in lines.size():
			var y := cursor_y + float(line_index) * LINE_STEP + 11.0
			draw_string(font, Vector2(PAD_X, y), lines[line_index], HORIZONTAL_ALIGNMENT_LEFT, text_w, FONT_SIZE, color)
		cursor_y -= 4.0


func _wrap(text: String, max_width: float) -> Array[String]:
	var words := text.split(" ", false)
	var out: Array[String] = []
	var current := ""
	for word: String in words:
		var trial := word if current.is_empty() else current + " " + word
		if not current.is_empty() and Kit.wide(Kit.TEXT, trial, FONT_SIZE) > max_width:
			out.append(current)
			current = word
			if out.size() >= 2:
				break
		else:
			current = trial
	if not current.is_empty() and out.size() < 2:
		out.append(current)
	return out
