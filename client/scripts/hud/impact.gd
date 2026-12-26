class_name Impact
extends Control
## The blow: a dramatic comic cut-in with diagonal lightning-slash framing, portrait,
## speed lines, and centered shout text inside a burst balloon. Major events slash across
## the full screen; minor events stay brief and compact. Never takes the mouse and never
## stops a clock.

const LETTERS: Font = preload("res://fonts/trilho_inclinado.tres")
const RAYS := 40
const WORD_TILT := -0.055
const SMALL_SECONDS := 1.35
## The small strip stays over the foot of the board, clear of everything to read or press.
const SMALL_TALL := 0.25
const SMALL_GAP := 12.0
## A second person waits at most this long. Older news is not worth a scene.
const QUEUE := 2
## The far shoulder falls in a slant instead of ending in a straight wall.
const SHOULDER := Vector2(0.2, 0.24)
const STALE_MS := 2600
## Safe interior inside `_draw_burst`'s polygon (body spans x ~0.06..0.98, y ~0.04..0.96).
const BURST_SAFE_CENTER := Vector2(0.52, 0.50)
const BURST_SAFE_SIZE := Vector2(0.84, 0.78)


class Cue:
	var scene: Acting.Scene
	var title := ""
	var big := true
	var asked_at_ms := 0


## Where the board is, for the small strip.
var board := Rect2()

var _queue: Array[Cue] = []
var _now: Cue
var _time := 0.0
## Seconds left of something that has the board to itself.
var _held := 0.0
var _panel := Control.new()
var _scene := Control.new()
var _words := Control.new()


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_panel.clip_children = CLIP_CHILDREN_AND_DRAW
	_scene.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_scene.texture_repeat = TEXTURE_REPEAT_ENABLED
	add_child(_panel)
	_panel.add_child(_scene)
	add_child(_words)
	for part: Control in [_panel, _scene, _words]:
		part.mouse_filter = MOUSE_FILTER_IGNORE
		part.set_anchors_preset(PRESET_FULL_RECT)
	_panel.draw.connect(_draw_panel)
	_scene.draw.connect(_draw_scene)
	_words.draw.connect(_draw_shout)
	hide()


func play(cue: Cue) -> void:
	cue.asked_at_ms = Time.get_ticks_msec()
	# A turning point does not wait for small talk.
	if cue.big:
		_queue = _queue.filter(func(waiting: Cue) -> bool: return waiting.big)
	if _held > 0.0:
		_queue.append(cue)
		while _queue.size() > QUEUE:
			_queue.pop_front()
	elif _now == null or (cue.big and not _now.big):
		_begin(cue)
	elif _queue.size() < QUEUE:
		_queue.append(cue)


## For results, drops and leaving: whatever was being told is over.
func clear() -> void:
	_queue.clear()
	_held = 0.0
	_now = null
	hide()


## Nobody shows up during this time. Whoever comes waits for the end of it.
func wait(seconds: float) -> void:
	_held = seconds


## What had the board to itself is over.
func release() -> void:
	_held = minf(_held, 0.05)


func is_busy() -> bool:
	return _now != null


## Whether what is playing takes the whole screen.
func is_large() -> bool:
	return _now != null and _now.big


func _begin(cue: Cue) -> void:
	_now = cue
	_time = 0.0
	show()
	_redraw()


func _process(delta: float) -> void:
	if _held > 0.0:
		_held -= delta
		if _held <= 0.0 and not _queue.is_empty():
			# They were kept waiting on purpose, so none of them is old news.
			for cue: Cue in _queue:
				cue.asked_at_ms = Time.get_ticks_msec()
			_begin(_queue.pop_front())
		return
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
	_redraw()


func _redraw() -> void:
	queue_redraw()
	for part: Control in [_panel, _scene, _words]:
		part.queue_redraw()


func _length() -> float:
	return Acting.SECONDS if _now.big else SMALL_SECONDS


## From 0, closed, to 1. The panel slashes open fast and snaps shut even faster.
func _open() -> float:
	if Preferences.calm:
		return 1.0
	return minf(_ease(clampf(_time / 0.14, 0.0, 1.0)), clampf((_length() - _time) / 0.12, 0.0, 1.0))


## From 0 to 1 when the words land, and how much they still shake.
func _blow() -> Vector2:
	if Preferences.calm:
		return Vector2(1.0, 0.0)
	var since := _time - Acting.DELAYS[Cast.temper(_now.scene.character)]
	return Vector2(clampf(since / 0.09, 0.0, 1.0) * clampf((_length() - _time) / 0.18, 0.0, 1.0), maxf(0.0, 1.0 - since * 5.8))


func _room() -> Rect2:
	if _now.big:
		return Rect2(Vector2(-24.0, size.y * 0.14), Vector2(size.x + 48.0, size.y * 0.72))
	var tall := size.y * SMALL_TALL
	return Rect2(board.position.x + SMALL_GAP, board.end.y - tall - SMALL_GAP, board.size.x - SMALL_GAP * 2.0, tall)


func _slant() -> float:
	return size.y * (0.06 if _now.big else 0.025)


## Exact Y of the panel's top (or bottom) slanted border at a given X.
func _edge_y(x: float, is_top: bool, open := 1.0) -> float:
	var room := _room()
	var middle := room.get_center().y
	var tall := room.size.y * open / 2.0
	var slant := _slant()
	var t := clampf((x - room.position.x) / maxf(room.size.x, 1.0), 0.0, 1.0)
	return (middle - tall if is_top else middle + tall) + lerpf(slant, -slant, t)


## A dramatic diagonal slash strip opening from its center line.
func _outline(grow := 0.0) -> PackedVector2Array:
	var room := _room().grow(grow)
	var middle := room.get_center().y
	var tall := room.size.y * _open() / 2.0
	var slant := _slant()
	return PackedVector2Array([
		Vector2(room.position.x, middle - tall + slant),
		Vector2(room.end.x, middle - tall - slant),
		Vector2(room.end.x, middle + tall - slant),
		Vector2(room.position.x, middle + tall + slant),
	])


## Backdrop, flash, frame and lightning slash streaks.
func _draw() -> void:
	if _now == null or size.x < 10.0:
		return
	var open := _open()
	modulate.a = clampf(minf(_time / 0.13, (_length() - _time) / 0.2), 0.0, 1.0) if Preferences.calm else 1.0
	if _now.big:
		draw_rect(Rect2(Vector2.ZERO, size), Color(Palette.INK, 0.54 * open))
	if not Preferences.calm and _now.big and _time < 0.13:
		var flash := (1.0 - _time / 0.13) * 0.68
		draw_rect(Rect2(Vector2.ZERO, size), Color(Kit.CREAM, flash))
	draw_colored_polygon(Kit.moved(_outline(10.0), Vector2(0, 10)), Color(Palette.INK, 0.7))
	draw_colored_polygon(_outline(10.0), Palette.INK)
	draw_colored_polygon(_outline(6.0), Kit.CREAM)
	draw_colored_polygon(_outline(3.0), Palette.INK)
	if _now.big and not Preferences.calm and _time < 0.34:
		_draw_lightning_edges(open)


func _draw_lightning_edges(open: float) -> void:
	var slant := _slant()
	var room := _room()
	var middle := room.get_center().y
	var tall := room.size.y * open / 2.0
	var fade := clampf(1.0 - _time / 0.34, 0.0, 1.0)
	var bolt_color := Color(Palette.CLOCK, fade)
	var edge_color := Color(Kit.CREAM, fade * 0.9)
	for side: float in [-1.0, 1.0]:
		var pts := PackedVector2Array()
		var steps := 14
		for index: int in steps + 1:
			var t := float(index) / float(steps)
			var x := lerpf(0.0, size.x, t)
			var base_y := middle + side * tall + lerpf(slant, -slant, t)
			var jitter := sin(_time * 80.0 + float(index) * 3.7 + side * 2.1) * 18.0 * fade
			pts.append(Vector2(x, base_y + jitter))
		draw_polyline(pts, bolt_color, 7.0, true)
		draw_polyline(pts, edge_color, 2.5, true)


func _draw_panel() -> void:
	if _now != null:
		_panel.draw_colored_polygon(_outline(), Cast.color(_now.scene.character))


func _draw_scene() -> void:
	if _now == null or size.x < 10.0:
		return
	var calm := Preferences.calm
	var scene := _now.scene
	var temper := Cast.temper(scene.character)
	var room := _room()
	var ground := Cast.color(scene.character)
	var corners := Kit.box(room.grow(24.0))
	_scene.draw_colored_polygon(corners, ground)
	Kit.halftone(_scene, corners, Palette.PAPER, PackedFloat32Array([0.08, 0.38, 0.56, 0.14]), 9.0)

	var focus_x := size.x * 0.20 if _now.big else room.position.x + room.size.x * 0.19
	var zone_w := size.x * 0.33 if _now.big else room.size.x * 0.30
	var local_top := _edge_y(focus_x, true)
	var local_bot := _edge_y(focus_x, false)
	var local_h := maxf(local_bot - local_top, 20.0)
	var top_pad := local_h * (0.05 if _now.big else 0.08)
	var focus := Vector2(focus_x, (local_top + local_bot) * 0.5)

	_draw_rays(focus, _blow().x if _now.big else _open() * 0.7, ground.darkened(0.5))

	var pose := Acting.POSES[scene.feeling] if calm else Acting.pose(temper, scene.feeling, _time)
	var picture := Cast.face(scene.character, pose, true)
	var enter := 0.0 if calm else -(1.0 - _ease(clampf(_time / 0.15, 0.0, 1.0))) * size.x * 0.45
	var is_bust := pose != Acting.POSES[Acting.Feeling.JOY]
	var fit_rect := Rect2(
		Vector2(focus_x - zone_w * 0.5 + enter, local_top + top_pad),
		Vector2(zone_w, local_h - top_pad + (4.0 if is_bust else 0.0))
	)
	var place := Cutout.place(picture, fit_rect, false, Cast.face_room(scene.character, pose))
	if is_bust:
		# Keep bust grounded on the bottom edge of the panel and centered in the left zone.
		place.position.y = local_bot - place.size.y + 4.0
		place.position.x = clampf(place.position.x, (room.position.x + 6.0 if not _now.big else 6.0) + enter, (focus_x + zone_w * 0.5 - place.size.x) + enter) if place.size.x < zone_w else place.position.x
	else:
		# Ensure full-height Joy poses stay completely inside the left zone and clear the top edge.
		place.position.y = maxf(place.position.y, local_top + top_pad)
		place.position.x = clampf(place.position.x, (room.position.x + 6.0 if not _now.big else 6.0) + enter, focus_x + zone_w * 0.5 - place.size.x + enter)
	# Translucent comic afterimage streaking in behind the character during entry.
	if not calm and _now.big and _time < 0.22:
		var trail := place
		trail.position.x -= 48.0 * (1.0 - _time / 0.22)
		Cutout.draw(_scene, picture, trail, null, Color(Kit.CREAM, 0.35 * (1.0 - _time / 0.22)), SHOULDER if is_bust else Vector2.ZERO)
	Cutout.draw(_scene, picture, place, null if calm else Acting.motion(temper, scene.feeling, _time), Color.WHITE, SHOULDER if is_bust else Vector2.ZERO)


func _draw_rays(focus: Vector2, blow: float, color: Color) -> void:
	if blow <= 0.0:
		return
	var reach := size.length()
	for index: int in RAYS:
		var angle := TAU * index / RAYS + 0.07 * sin(index * 5.3)
		var inner := _room().size.y * (0.42 + 0.2 * absf(sin(index * 12.7))) / maxf(blow, 0.2)
		var thick := 0.014 + 0.018 * absf(sin(index * 3.1))
		_scene.draw_colored_polygon(PackedVector2Array([
			focus + Vector2.from_angle(angle) * inner,
			focus + Vector2.from_angle(angle + thick) * reach,
			focus + Vector2.from_angle(angle - thick) * reach,
		]), color)


func _draw_shout() -> void:
	if _now == null or size.x < 10.0:
		return
	var blow := _blow()
	_draw_burst(blow.x, _now.scene.burst)
	_draw_words(blow.x, blow.y)
	_draw_title(_open())


## A torn balloon behind the words, pointing at who is speaking.
func _draw_burst(blow: float, color: Color) -> void:
	if blow <= 0.0:
		return
	var box := _word_box()
	var grow := _ease(blow)
	var shape: Array[Vector2] = [
		Vector2(1.1, 0.2), Vector2(0.98, -0.02), Vector2(0.55, 0.04), Vector2(-0.02, -0.14), Vector2(0.03, 0.26), Vector2(-0.15, 0.44), Vector2(0.02, 0.62), Vector2(-0.08, 1.08),
		Vector2(0.4, 0.99), Vector2(0.62, 1.12), Vector2(0.8, 0.96), Vector2(1.14, 1.0), Vector2(1.02, 0.6),
	]
	var points := PackedVector2Array()
	for point: Vector2 in shape:
		points.append(box.position + Vector2(point.x * grow, 0.5 + (point.y - 0.5) * lerpf(0.4, 1.0, grow)) * box.size)
	_words.draw_colored_polygon(Transform2D(0.0, Vector2(8, 9)) * points, Palette.INK)
	_words.draw_colored_polygon(points, color)
	_words.draw_polyline(points + PackedVector2Array([points[0]]), Palette.INK, 4.5, true)


func _word_box() -> Rect2:
	var room := _room()
	if _now.big:
		return Rect2(Vector2(size.x * 0.47, room.position.y + room.size.y * 0.21), Vector2(size.x * 0.45, room.size.y * 0.56))
	return Rect2(
		Vector2(room.position.x + room.size.x * 0.45, room.position.y + room.size.y * 0.22),
		Vector2(room.size.x * 0.47, room.size.y * 0.54)
	)


func _draw_words(blow: float, settle: float) -> void:
	if blow <= 0.0:
		return
	var box := _word_box()
	var lines := _now.scene.lines
	var safe_center := box.position + BURST_SAFE_CENTER * box.size
	var safe_w := box.size.x * BURST_SAFE_SIZE.x
	var safe_h := box.size.y * BURST_SAFE_SIZE.y
	var grow := lerpf(0.7, 1.0, _ease(blow)) * (1.0 + 0.14 * settle * absf(sin(_time * 36.0)))
	_words.draw_set_transform_matrix(Transform2D(WORD_TILT, Vector2.ONE * grow, 0.0, safe_center) * Transform2D(0.0, -safe_center))

	var shares: PackedFloat32Array = [0.44, 0.56] if lines.size() > 1 else [0.88]
	var font_sizes: Array[int] = []
	var visual_heights: Array[float] = []
	var total_h := 0.0
	var gap := safe_h * 0.06 if lines.size() > 1 else 0.0

	for index: int in lines.size():
		var band_h := (safe_h - gap) * shares[index]
		var target_size := maxi(16, int(band_h * 1.15))
		var width := LETTERS.get_string_size(lines[index], HORIZONTAL_ALIGNMENT_LEFT, -1, target_size).x
		if width > safe_w:
			target_size = maxi(16, int(float(target_size) * safe_w / width))
		font_sizes.append(target_size)
		var vh := LETTERS.get_ascent(target_size) + LETTERS.get_descent(target_size) * 0.5
		visual_heights.append(vh)
		total_h += vh + (gap if index > 0 else 0.0)

	# Keep multi-line block tightly centered inside safe_h even if tall.
	var fit_scale := minf(1.0, safe_h / maxf(total_h, 1.0))
	if fit_scale < 1.0:
		total_h = 0.0
		for index: int in lines.size():
			font_sizes[index] = maxi(14, int(float(font_sizes[index]) * fit_scale))
			visual_heights[index] = LETTERS.get_ascent(font_sizes[index]) + LETTERS.get_descent(font_sizes[index]) * 0.5
			total_h += visual_heights[index] + (gap if index > 0 else 0.0)

	var cursor_y := safe_center.y - total_h * 0.5
	var draw_x := safe_center.x - safe_w * 0.5
	for index: int in lines.size():
		var letters := font_sizes[index]
		var ascent := LETTERS.get_ascent(letters)
		var base := Vector2(draw_x, cursor_y + ascent)
		var outline := maxi(8, int(letters * 0.2))
		var fill := Palette.PAPER if (index == 0 and lines.size() > 1) or _now.scene.burst == Palette.CLOCK else Palette.CLOCK
		_words.draw_string_outline(LETTERS, base + Vector2(4, 6), lines[index], HORIZONTAL_ALIGNMENT_CENTER, safe_w, letters, outline, Palette.INK)
		_words.draw_string_outline(LETTERS, base, lines[index], HORIZONTAL_ALIGNMENT_CENTER, safe_w, letters, outline, Palette.INK)
		_words.draw_string(LETTERS, base, lines[index], HORIZONTAL_ALIGNMENT_CENTER, safe_w, letters, fill)
		cursor_y += visual_heights[index] + gap
	_words.draw_set_transform_matrix(Transform2D.IDENTITY)


## Who is speaking and why, riding cleanly above the slanted top edge so it never covers the face.
func _draw_title(share: float) -> void:
	if _now.title.is_empty() or share < 0.85:
		return
	var letters := 22 if _now.big else 16
	var title := _now.title.to_upper()
	var wide := Kit.wide(Kit.UPRIGHT, title, letters) + 46.0
	var room := _room()
	var tag_h := 38.0 if _now.big else 28.0
	var tag_x := size.x * 0.04 if _now.big else room.position.x + 18.0
	var top_at_tag := _edge_y(tag_x + wide * 0.5, true)
	var tag_y := maxf(8.0, top_at_tag - tag_h * 0.72)
	var tag := Kit.slab(Rect2(tag_x, tag_y, wide, tag_h), 8.0)
	Kit.plate(_words, tag, Kit.CREAM, 3.0, Vector2(4, 5))
	_words.draw_string(Kit.UPRIGHT, Vector2(tag_x, tag_y + (26.0 if _now.big else 20.0)), title, HORIZONTAL_ALIGNMENT_CENTER, wide, letters, Palette.INK)


func _ease(share: float) -> float:
	return 1.0 - pow(1.0 - share, 3.0)
