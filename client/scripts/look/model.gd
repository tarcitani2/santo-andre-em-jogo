class_name Model
extends Control
## A character alive on the screen: it breathes, blinks and acts when asked, over a burst of
## the colour of the person. Used wherever somebody is the subject of the screen.

signal acted

const RAYS := 18
## A cut-out does not need every frame to breathe. Reactions do.
const IDLE_SECONDS := 1.0 / 12.0

var look: Appearance:
	set(value):
		look = value
		_dress()
var color := Palette.NEUTRAL:
	set(value):
		color = value
		_dress()
## Draws the burst behind the character.
var has_burst := true
## Off the stage for a moment, while somebody else plays the same person in front.
var is_away := false
## Share of the height that the character takes.
var fill := 1.0

var _bust: Bust
var _time := 0.0
var _feeling := Acting.Feeling.JOY
var _acting := -1.0
var _next_drawing := randf() * IDLE_SECONDS


func _init() -> void:
	clip_contents = true
	mouse_filter = MOUSE_FILTER_IGNORE


func act(feeling: Acting.Feeling) -> void:
	_feeling = feeling
	_acting = 0.0


func _dress() -> void:
	if look != null:
		_bust = Bust.create(look, color)
	queue_redraw()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_time += delta
	if _acting >= 0.0:
		_acting += delta
		if _acting > Acting.SECONDS:
			_acting = -1.0
			acted.emit()
	_next_drawing -= delta
	if _acting >= 0.0 or _next_drawing <= 0.0:
		_next_drawing = IDLE_SECONDS
		queue_redraw()


func _draw() -> void:
	# Before the first layout there is no room, and a stroke for no room would be infinite.
	if size.y < 1.0:
		return
	if has_burst:
		_draw_burst()
	if _bust == null or is_away:
		return
	if _acting >= 0.0:
		_bust.face = Acting.still(look.temper(), _feeling) if Preferences.calm else Acting.perform(look.temper(), _feeling, _acting)
	else:
		_bust.face = Mood.of(_rest())
	_bust.time = 0.0 if Preferences.calm else _time
	# Tall and narrow places are ruled by the shoulders.
	var scale_to_fit := minf(size.y / 400.0, size.x / 270.0) * fill
	_bust.draw(self, Vector2(size.x * 0.5, size.y - 60.0 * scale_to_fit), scale_to_fit, maxf(8.0, 2.6 / scale_to_fit))


## Nobody stands perfectly still, but it never asks for attention.
func _rest() -> Dictionary:
	if Preferences.calm:
		return {&"smile": 0.35}
	var blink := fposmod(_time, 3.7) < 0.12
	return {
		&"smile": 0.35, &"eyes": 0.05 if blink else 1.0, &"stretch": 0.025 * sin(_time * 1.9), &"lean": 0.018 * sin(_time * 0.8),
		&"gaze": Vector2(0.7 * signf(sin(_time * 0.63)) if absf(sin(_time * 0.63)) > 0.8 else 0.0, 0.0)}


func _draw_burst() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), color)
	var middle := Vector2(size.x * 0.5, size.y * 0.56)
	var reach := size.length()
	var turn := 0.0 if Preferences.calm else _time * 0.03
	for ray: int in RAYS:
		var angle := TAU * ray / RAYS + turn
		draw_colored_polygon(PackedVector2Array([middle, middle + Vector2.from_angle(angle) * reach, middle + Vector2.from_angle(angle + 0.17) * reach]), color.lightened(0.2))
