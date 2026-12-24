class_name Portrait
extends Control
## A character in a small frame of ink, over the colour of the person.

var look: Appearance:
	set(value):
		look = value
		_repaint()
var color := Palette.NEUTRAL:
	set(value):
		color = value
		_repaint()
var mood := Mood.new():
	set(value):
		mood = value
		_repaint()
## Out of the match, or without a connection.
var faded := false:
	set(value):
		faded = value
		modulate = Color(0.6, 0.62, 0.72, 0.85) if value else Color.WHITE
var border := 3.0

var _stamp := Stamp.create(_paint)


static func create(person: Dictionary, side: Vector2) -> Portrait:
	var portrait := Portrait.new()
	portrait.look = person["look"]
	portrait.color = person["color"]
	portrait.custom_minimum_size = side
	portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return portrait


func _init() -> void:
	clip_contents = true
	add_child(_stamp)
	resized.connect(_repaint)


func _ready() -> void:
	_repaint()


func _repaint() -> void:
	if is_inside_tree() and size.y >= 1.0:
		_stamp.refresh(size)
		queue_redraw()


func _draw() -> void:
	_stamp.draw_on(self)


func _paint(on: Control) -> void:
	on.draw_rect(Rect2(Vector2.ZERO, size), color)
	# Three bars behind everybody, the mark of the game.
	for bar: int in 3:
		var x := size.x * (0.1 + bar * 0.34)
		var wide := size.x * 0.15
		var lean := size.y * 0.32
		on.draw_colored_polygon(PackedVector2Array([Vector2(x + lean, 0), Vector2(x + lean + wide, 0), Vector2(x + wide, size.y), Vector2(x, size.y)]), color.lightened(0.22))
	if look != null:
		var bust := Bust.create(look, color)
		bust.face = mood
		var scale_to_fit := size.y / 330.0
		bust.draw(on, Vector2(size.x * 0.5, size.y * 0.94), scale_to_fit, maxf(9.0, 1.7 / scale_to_fit))
	if border > 0.0:
		on.draw_rect(Rect2(Vector2.ONE * border / 2.0, size - Vector2.ONE * border), Palette.INK, false, border)
