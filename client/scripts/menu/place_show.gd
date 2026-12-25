class_name PlaceShow
extends Control
## The places of the city, one after the other, filling the window. The picture drifts slowly
## and melts into the next one.

signal place_changed(title: String)

const STAY_SECONDS := 16.0
const MELT_SECONDS := 1.4
const DRIFT := 0.045

var _index := 0
var _now: Texture2D
var _before: Texture2D
var _time := 0.0
var _time_before := 0.0


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _ready() -> void:
	resized.connect(queue_redraw)
	# Every visit starts somewhere else. Automated runs always see the first one.
	show_place(0 if Preferences.frozen else randi() % Places.ALL.size())


func title() -> String:
	return Places.title(_index)


func next() -> void:
	show_place((_index + 1) % Places.ALL.size())


func show_place(index: int) -> void:
	_before = _now
	_time_before = _time
	_index = index
	_now = Places.picture(index)
	_time = 0.0
	queue_redraw()
	place_changed.emit(title())


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_time += delta
	if _time > STAY_SECONDS and not Preferences.calm:
		next()
	if not Preferences.calm or _time < MELT_SECONDS + 0.1:
		queue_redraw()


func _draw() -> void:
	var share := clampf(_time / MELT_SECONDS, 0.0, 1.0)
	if _before != null and share < 1.0:
		_paint(_before, _time_before + _time, 1.0)
	_paint(_now, _time, share if _before != null else 1.0)


## Covers the window whatever its shape, growing toward the subject on the right.
func _paint(picture: Texture2D, time: float, opacity: float) -> void:
	var side := picture.get_size()
	var drift := 0.0 if Preferences.calm else DRIFT * time / STAY_SECONDS
	var zoom := maxf(size.x / side.x, size.y / side.y) * (1.0 + drift)
	var room := side * zoom - size
	draw_texture_rect(picture, Rect2(-room * Vector2(0.7, 0.45), side * zoom), false, Color(1, 1, 1, opacity))
