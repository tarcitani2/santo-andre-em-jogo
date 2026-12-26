class_name TableDecor
extends Control
## The rim of the wooden table: over the 3D and under every piece of the HUD. A soft vignette all
## year long and, on the holidays, the things of that day (SeasonPieces) or, at Christmas, strings of
## lights out of focus. Still, and never in the way.

const DARK := Color("1a0f0a")

var _vignette := FestiveLights.disc([Color(DARK, 0.0), Color(DARK, 0.0), Color(DARK, 0.22), Color(DARK, 0.62)], [0.0, 0.58, 0.8, 1.0], 256, Vector2.ONE)


## Under the vignette, from the farthest to the nearest.
var _layers: Array[SeasonPieces] = [SeasonPieces.new(true), SeasonPieces.new(false)]

## The board at its largest on a table of this size.
var _board := PackedVector2Array()
var _table_size := Vector2.ZERO

## How many of the four strings still shine, for when the lights go out one by one.
var lit := 4:
	set(value):
		if lit != value:
			lit = value
			queue_redraw()
			_give_way()
## How close the camera is, from 0 to 1. The things on the table never cover the board.
var closeness := 0.0:
	set(value):
		if not is_equal_approx(closeness, value):
			closeness = value
			_give_way()


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_FULL_RECT)
	resized.connect(dress)
	add_to_group(Season.GROUP)
	for layer: SeasonPieces in _layers:
		add_child(layer)


## The day, the season or the size changed.
func dress() -> void:
	queue_redraw()
	for layer: SeasonPieces in _layers:
		layer.queue_redraw()


## The board has these corners. When the drawer opens it shrinks for a while, and nothing moves for that.
func make_room(board: PackedVector2Array) -> void:
	if board.size() < 4:
		return
	var is_same_table := size == _table_size
	if is_same_table and board[2].x - board[3].x <= _board[2].x - _board[3].x + 0.5:
		return
	_table_size = size
	_board = board
	for layer: SeasonPieces in _layers:
		layer.board = board
		layer.queue_redraw()


func _give_way() -> void:
	for layer: SeasonPieces in _layers:
		layer.modulate.a = (1.0 - closeness) * lit / 4.0
		layer.visible = layer.modulate.a > 0.0


func _draw() -> void:
	draw_texture_rect(_vignette, Rect2(Vector2.ZERO, size), false)
	var colors := Season.lights()
	if not colors.is_empty():
		_hang(colors)


func _hang(colors: Array) -> void:
	var corners: Array[Vector2] = [Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]
	# What is behind first: large, faint and quite out of focus.
	for side: int in lit:
		FestiveLights.draw(self, corners[side], corners[(side + 1) % 4], colors, true, side)
	for side: int in lit:
		FestiveLights.draw(self, corners[side], corners[(side + 1) % 4], colors, false, side)
