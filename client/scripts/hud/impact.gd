class_name Impact
extends Control
## The blow: a face, a few huge letters and lines of speed, only inside the window of the city.
## It never takes the mouse, never covers the deal and never stops a clock.

const LETTERS: Font = preload("res://fonts/trilho_inclinado.tres")
const TAG: Font = preload("res://fonts/sinalizacao_negrito.tres")
const RAYS := 34
const WORD_TILT := -0.1
const SMALL_SECONDS := 1.45
## A second person waits at most this long. Older news is not worth a scene.
const QUEUE := 2
const STALE_MS := 2600


class Cue:
	var scene: Acting.Scene
	var title := ""
	var big := true
	var asked_at_ms := 0


var _queue: Array[Cue] = []
var _now: Cue
var _time := 0.0
var _bust: Bust


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true
	hide()


func play(cue: Cue) -> void:
	cue.asked_at_ms = Time.get_ticks_msec()
	# A turning point does not wait for small talk.
	if cue.big:
		_queue = _queue.filter(func(waiting: Cue) -> bool: return waiting.big)
	if _now == null or (cue.big and not _now.big):
		_begin(cue)
	elif _queue.size() < QUEUE:
		_queue.append(cue)


## For results, drops and leaving: whatever was being told is over.
func clear() -> void:
	_queue.clear()
	_now = null
	hide()


func is_busy() -> bool:
	return _now != null


func _begin(cue: Cue) -> void:
	_now = cue
	_time = 0.0
	_bust = Bust.create(cue.scene.look, cue.scene.color)
	show()
	queue_redraw()


func _process(delta: float) -> void:
	if _now == null:
		return
	_time += delta
	if _time >= _length():
		_now = null
		hide()
		while _now == null and not _queue.is_empty():
			var next: Cue = _queue.pop_front()
			if Time.get_ticks_msec() - next.asked_at_ms < STALE_MS:
				_begin(next)
		return
	queue_redraw()


func _length() -> float:
	return Acting.SECONDS if _now.big else SMALL_SECONDS


func _draw() -> void:
	if _now == null or size.x < 10.0:
		return
	var calm := Preferences.calm
	var scene := _now.scene
	var start := Acting.DELAYS[scene.look.temper()]
	var left := _length() - _time
	var arrive := clampf(_time / 0.13, 0.0, 1.0)
	var leave := clampf(left / 0.2, 0.0, 1.0)
	var blow := clampf((_time - start) / 0.09, 0.0, 1.0) * leave
	var settle := maxf(0.0, 1.0 - (_time - start) * 5.5)
	if calm:
		modulate.a = minf(arrive, leave)
		blow = 1.0
		settle = 0.0
		arrive = 1.0
		leave = 1.0
	else:
		modulate.a = 1.0
	var focus := Vector2(size.x * (0.72 if _now.big else 0.82), size.y * 0.42)
	if _now.big:
		_draw_rays(focus, blow, scene.burst)
	_draw_burst(blow, scene.burst)
	_bust.face = Acting.still(scene.look.temper(), scene.feeling) if calm else scene.face_at(_time)
	_bust.time = 0.0 if calm else _time
	var scale_to_fit := size.y / (455.0 if _now.big else 690.0)
	var enter := (1.0 - _ease(arrive)) * size.x * 0.4 + (1.0 - leave) * size.x * 0.45
	_bust.draw(self, Vector2(focus.x + enter, size.y - (size.y * 0.235 if _now.big else size.y * 0.13)), scale_to_fit, 9.5)
	_draw_words(blow, settle)
	_draw_title(minf(arrive, leave))


func _draw_rays(focus: Vector2, blow: float, color: Color) -> void:
	if blow <= 0.0:
		return
	var reach := size.length()
	for index: int in RAYS:
		var angle := TAU * index / RAYS + 0.07 * sin(index * 5.3)
		var inner := size.y * (0.52 + 0.24 * absf(sin(index * 12.7))) / maxf(blow, 0.15)
		var thick := 0.012 + 0.016 * absf(sin(index * 3.1))
		var points := PackedVector2Array([
			focus + Vector2.from_angle(angle) * inner,
			focus + Vector2.from_angle(angle + thick) * reach, focus + Vector2.from_angle(angle - thick) * reach])
		draw_colored_polygon(points, Palette.INK if index % 3 > 0 else color)


## A torn arrow behind the words, pointing at who is speaking.
func _draw_burst(blow: float, color: Color) -> void:
	if blow <= 0.0:
		return
	var box := _word_box()
	var grow := _ease(blow)
	var shape: Array[Vector2] = [
		Vector2(-0.16, 0.26), Vector2(1.06, -0.12), Vector2(0.92, 0.22), Vector2(1.3, 0.3), Vector2(0.88, 0.62), Vector2(1.02, 0.86), Vector2(-0.16, 1.16)]
	var points := PackedVector2Array()
	for point: Vector2 in shape:
		points.append(box.position + Vector2(point.x * grow, 0.5 + (point.y - 0.5) * lerpf(0.4, 1.0, grow)) * box.size)
	draw_colored_polygon(Transform2D(0.0, Vector2(8, 9)) * points, Palette.INK)
	draw_colored_polygon(points, color)
	draw_polyline(points + PackedVector2Array([points[0]]), Palette.INK, 4.0, true)


func _word_box() -> Rect2:
	if _now.big:
		return Rect2(size.x * 0.045, size.y * 0.27, size.x * 0.46, size.y * 0.46)
	return Rect2(size.x * 0.3, size.y * 0.5, size.x * 0.34, size.y * 0.27)


func _draw_words(blow: float, settle: float) -> void:
	if blow <= 0.0:
		return
	var box := _word_box()
	var lines := _now.scene.lines
	# The whole block lands as one rigid plate and shakes once.
	var grow := lerpf(0.72, 1.0, _ease(blow)) * (1.0 + 0.14 * settle * absf(sin(_time * 34.0)))
	draw_set_transform_matrix(Transform2D(WORD_TILT, Vector2.ONE * grow, 0.0, box.get_center()) * Transform2D(0.0, -box.get_center()))
	var heights: PackedFloat32Array = [0.4, 0.6] if lines.size() > 1 else [0.9]
	var top := box.position.y
	for index: int in lines.size():
		var room := box.size.y * heights[index]
		var letters := int(room * 1.02)
		var width := LETTERS.get_string_size(lines[index], HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x
		if width > box.size.x * 1.06:
			letters = int(letters * box.size.x * 1.06 / width)
		var base := Vector2(box.position.x + (0.0 if index == 0 else -box.size.x * 0.02), top + room * 0.5 + letters * 0.36)
		var outline := maxi(10, int(letters * 0.2))
		draw_string_outline(LETTERS, base + Vector2(5, 7), lines[index], HORIZONTAL_ALIGNMENT_LEFT, -1, letters, outline, Palette.INK)
		draw_string_outline(LETTERS, base, lines[index], HORIZONTAL_ALIGNMENT_LEFT, -1, letters, outline, Palette.INK)
		draw_string(LETTERS, base, lines[index], HORIZONTAL_ALIGNMENT_LEFT, -1, letters, Palette.PAPER if index == 0 and lines.size() > 1 else Palette.CLOCK)
		top += room
	draw_set_transform_matrix(Transform2D.IDENTITY)


## Who is speaking and why, always in plain letters.
func _draw_title(share: float) -> void:
	if _now.title.is_empty():
		return
	var letters := 17
	var width := TAG.get_string_size(_now.title, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x + 34.0
	# Under the plate of the place, where nothing else is written.
	var at := Vector2((share - 1.0) * width, 76.0)
	draw_colored_polygon(PackedVector2Array([at, at + Vector2(width + 10, 0), at + Vector2(width, 32), at + Vector2(0, 32)]), Palette.INK)
	draw_rect(Rect2(at, Vector2(6, 32)), _now.scene.color)
	draw_string(TAG, at + Vector2(18, 22), _now.title, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, Palette.PAPER)


func _ease(share: float) -> float:
	return 1.0 - pow(1.0 - share, 3.0)
