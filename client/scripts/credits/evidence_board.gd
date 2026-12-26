class_name EvidenceBoard
extends Control
## The wall behind the case: cork in a wooden frame. What is pinned on it are its children, and the
## strings go behind the papers, so they never cross a word, and the pins over everything.

const CORK := Color("c08a4e")
const GRAINS := 900
const WOOD := Color("5a3219")
const FRAME := 16.0
const THREAD := Color("d3222c")

## Pairs of pinned things, each one with a `pin`.
var ties: Array[Array] = []
var strings := Control.new()
var pins := Control.new()
## How much of each string is already there, from 0 to as many as they are.
var tied := 0.0:
	set(value):
		tied = value
		strings.queue_redraw()

## Kept here, because what is drawn does not keep its picture.
var _lamp := FestiveLights.disc([Color(Palette.INK, 0.0), Color(Palette.INK, 0.05), Color(Palette.INK, 0.55)], [0.0, 0.5, 1.0], 256, Vector2.ONE)


func _init() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	set_anchors_preset(PRESET_FULL_RECT)
	strings.mouse_filter = MOUSE_FILTER_IGNORE
	strings.draw.connect(_tie)
	pins.mouse_filter = MOUSE_FILTER_IGNORE
	pins.draw.connect(_pin)
	resized.connect(queue_redraw)


static func pin_of(piece: Control) -> Vector2:
	return piece.get_transform() * (piece.get("pin") as Vector2)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), CORK)
	var hand := RandomNumberGenerator.new()
	hand.seed = 1553
	for grain: int in GRAINS:
		var at := Vector2(hand.randf() * size.x, hand.randf() * size.y)
		var color := Color("8a5a2b") if grain % 3 else Color("e2b678")
		draw_circle(at, hand.randf_range(1.0, 3.6), Color(color, hand.randf_range(0.25, 0.6)))
	# Light from a lamp in the middle.
	draw_texture_rect(_lamp, Rect2(Vector2.ZERO, size), false)
	for edge: Rect2 in [Rect2(0, 0, size.x, FRAME), Rect2(0, size.y - FRAME, size.x, FRAME), Rect2(0, 0, FRAME, size.y), Rect2(size.x - FRAME, 0, FRAME, size.y)]:
		draw_rect(edge, WOOD)
	draw_rect(Rect2(FRAME, FRAME, size.x - FRAME * 2.0, size.y - FRAME * 2.0), Palette.INK, false, 4.0)
	draw_rect(Rect2(Vector2.ZERO, size), Palette.INK, false, 4.0)


## Red string between the pins, a little loose.
func _tie() -> void:
	for index: int in ties.size():
		var share := clampf(tied - index, 0.0, 1.0)
		if share <= 0.0:
			break
		var from := pin_of(ties[index][0])
		var to := pin_of(ties[index][1])
		var line := PackedVector2Array()
		for step: int in 17:
			var at := share * step / 16.0
			line.append(from.lerp(to, at) + Vector2(0, 14.0 * 4.0 * at * (1.0 - at)))
		strings.draw_polyline(Transform2D(0.0, Vector2(2, 4)) * line, Color(Palette.INK, 0.35), 3.0, true)
		strings.draw_polyline(line, THREAD, 2.6, true)


func _process(_delta: float) -> void:
	# The papers move under the mouse and the pins go with them.
	pins.queue_redraw()


func _pin() -> void:
	for piece: Node in pins.get_parent().get_children():
		if piece.get("pin") != null and (piece as Control).visible and (piece as Control).modulate.a > 0.5:
			var at := pin_of(piece)
			pins.draw_circle(at + Vector2(2, 3), 6.5, Color(Palette.INK, 0.45), true, -1.0, true)
			pins.draw_circle(at, 6.5, Palette.INK, true, -1.0, true)
			pins.draw_circle(at, 5.0, Palette.CLOCK, true, -1.0, true)
			pins.draw_circle(at - Vector2(1.6, 1.8), 1.7, Color.WHITE, true, -1.0, true)
