class_name SecretCode
extends Control
## Listens to the keyboard of the menu for up, up, down, down, right, left, space and enter. W, A, S
## and D are arrows too.
##
## The arrows also walk through the menu and nothing gives the secret away until the fifth key.
## From there on each right key lands on the screen as a stamp. The last two would press the
## chosen line of the menu, so in that moment they belong only to the code.

signal typed

const KEYS: Array[Key] = [KEY_UP, KEY_UP, KEY_DOWN, KEY_DOWN, KEY_RIGHT, KEY_LEFT, KEY_SPACE, KEY_ENTER]
## For keyboards without good arrows.
const ALSO: Dictionary[Key, Key] = {KEY_W: KEY_UP, KEY_S: KEY_DOWN, KEY_D: KEY_RIGHT, KEY_A: KEY_LEFT, KEY_KP_ENTER: KEY_ENTER}
## Longer than this without a key and it starts again.
const PATIENCE := 2.5
const SHOWN_FROM := 5
const STAMP := 84.0
const GAP := 14.0

## Says whether the menu is really what is on the screen.
var may_listen := func() -> bool: return true

var _count := 0
var _since := 0.0
## Seconds since the last stamp, and how many are on the screen.
var _landed := 9.0
var _stamps := 0
var _fall := 0.0


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_FULL_RECT)
	hide()


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if not may_listen.call():
		_count = 0
		return
	var code: Key = ALSO.get(key.keycode, key.keycode)
	if code != KEYS[_count]:
		_miss(code)
		return
	_count += 1
	_since = 0.0
	if _count >= SHOWN_FROM:
		if _count > SHOWN_FROM:
			# From the sixth on, nobody else hears the key.
			get_viewport().set_input_as_handled()
		_stamp()
	if _count == KEYS.size():
		_count = 0
		typed.emit()


func _miss(code: Key) -> void:
	# A third "up" still is the second one of a new try.
	_count = 0 if code != KEY_UP else (2 if _count == 2 else 1)
	_since = 0.0
	_fall = maxf(_fall, 0.001) if _stamps > 0 else 0.0


func _stamp() -> void:
	_stamps = _count - SHOWN_FROM + 1
	_landed = 0.0
	_fall = 0.0
	show()
	Sounds.play(&"hit", 0.75 + 0.14 * _stamps, 0.55 + 0.1 * _stamps)


## Leaves nothing behind, for when the show starts.
func clear() -> void:
	_stamps = 0
	_fall = 0.0
	hide()


## How much the screen trembles now, in pixels.
func tremor() -> float:
	return 0.0 if Preferences.calm or _stamps == 0 else (3.0 + 4.0 * _stamps) * exp(-_landed * 9.0)


func _process(delta: float) -> void:
	_since += delta
	_landed += delta
	if _count > 0 and _since > PATIENCE:
		_miss(KEY_NONE)
	if _fall > 0.0:
		_fall += delta
		if _fall > 0.6:
			clear()
	if visible:
		queue_redraw()


func _draw() -> void:
	var total := KEYS.size() - SHOWN_FROM + 1
	var wide := total * STAMP + (total - 1) * GAP
	for index: int in _stamps:
		var age := _landed if index == _stamps - 1 else 9.0
		var grow := 1.0 + 1.6 * exp(-age * 16.0)
		var middle := Vector2((size.x - wide) / 2.0 + index * (STAMP + GAP) + STAMP / 2.0, size.y - 92.0)
		middle += Vector2(0, 900.0 * _fall * _fall * (1.0 + index * 0.3))
		draw_set_transform(middle, 0.09 * sin(index * 2.3 + 0.6) + _fall * (index - 1.5) * 2.0, Vector2.ONE * grow)
		var box := Kit.box(Rect2(-STAMP / 2.0, -STAMP / 2.0, STAMP, STAMP))
		Kit.plate(self, box, Palette.CLOCK if index == total - 1 else Kit.CREAM, 5.0, Vector2(6, 7))
		_draw_sign(KEYS[SHOWN_FROM - 1 + index])
	draw_set_transform(Vector2.ZERO)


func _draw_sign(code: Key) -> void:
	match code:
		KEY_RIGHT, KEY_LEFT:
			var way := 1.0 if code == KEY_RIGHT else -1.0
			draw_colored_polygon(PackedVector2Array([Vector2(26 * way, 0), Vector2(2 * way, -25), Vector2(2 * way, -10), Vector2(-25 * way, -10),
				Vector2(-25 * way, 10), Vector2(2 * way, 10), Vector2(2 * way, 25)]), Palette.INK)
		KEY_SPACE:
			draw_polyline(PackedVector2Array([Vector2(-26, -4), Vector2(-26, 12), Vector2(26, 12), Vector2(26, -4)]), Palette.INK, 9.0, true)
		_:
			draw_polyline(PackedVector2Array([Vector2(24, -20), Vector2(24, 7), Vector2(-10, 7)]), Palette.INK, 9.0, true)
			draw_colored_polygon(PackedVector2Array([Vector2(-27, 7), Vector2(-6, -10), Vector2(-6, 24)]), Palette.INK)
