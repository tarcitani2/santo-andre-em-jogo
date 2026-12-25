class_name Portrait
extends Control
## A character in a small frame of ink, over the colour of the person.

var character := -1:
	set(value):
		character = value
		queue_redraw()
var pose := Cast.CALM:
	set(value):
		pose = value
		queue_redraw()
## Out of the match, or without a connection.
var faded := false:
	set(value):
		faded = value
		modulate = Color(0.55, 0.52, 0.52, 0.85) if value else Color.WHITE
var border := 3.0
## Above zero the frame leans to the right by this much.
var slant := 0.0


static func create(of: int, side: Vector2) -> Portrait:
	var portrait := Portrait.new()
	portrait.character = of
	portrait.custom_minimum_size = side
	portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return portrait


func _init() -> void:
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	resized.connect(queue_redraw)


func _draw() -> void:
	var area := Rect2(Vector2.ZERO, size)
	var frame := Kit.slab(area, slant)
	Cutout.burst_in(self, frame, area, Cast.color(character))
	if Cast.is_valid(character):
		# The picture is cut by the frame itself, so it may lean or turn with its parent.
		var picture := Cast.face(character, pose)
		var place := Cutout.place(picture, area, true)
		var corners := PackedVector2Array()
		for point: Vector2 in frame:
			corners.append((point - place.position) / place.size)
		draw_colored_polygon(frame, Color.WHITE, corners, picture)
	if border > 0.0:
		Kit.edge(self, Kit.inside(frame, border / 2.0), Palette.INK, border)
