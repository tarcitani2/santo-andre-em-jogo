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
## Breathes, and makes the faces that `feel` asks for.
var is_alive := false:
	set(value):
		is_alive = value
		set_process(value)

var _time := randf() * 9.0
var _since := 9.0
var _left := 0.0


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
	set_process(false)


## Makes a face for some seconds and goes back to calm.
func feel(face: StringName, seconds: float) -> void:
	if not is_alive:
		return
	if face != pose:
		_since = 0.0
	pose = face
	_left = seconds


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_time += delta
	_since += delta
	if _left > 0.0:
		_left -= delta
		if _left <= 0.0 and pose != Cast.CALM:
			pose = Cast.CALM
			_since = 0.0
	if not Preferences.calm:
		queue_redraw()


## How the picture sits inside its frame right now. It only grows, so no edge ever shows.
func _motion() -> Acting.Motion:
	var motion := Acting.Motion.new()
	if not is_alive or Preferences.calm:
		return motion
	motion.grow = 1.05 + 0.014 * sin(_time * 1.8)
	motion.lean = 0.012 * sin(_time * 0.7)
	# A new face arrives with a jump.
	motion.grow += 0.2 * exp(-_since * 6.0) * absf(cos(_since * 15.0))
	match pose:
		&"loss", &"bored":
			# The head weighs more and more.
			motion.lean += 0.05 * sin(_time * 1.1)
			motion.shift.y = size.y * 0.025 * (1.0 + sin(_time * 1.1))
		&"smug":
			motion.lean += 0.045 * sin(_time * 4.2)
		&"laugh":
			motion.shift.y = -size.y * 0.028 * absf(sin(_time * 14.0))
			motion.lean += 0.035 * sin(_time * 7.0)
		&"cheer":
			motion.shift.y = -size.y * 0.036 * absf(sin(_time * 10.5))
			motion.lean += 0.03 * sin(_time * 5.2)
			motion.grow += 0.025
		&"sweat":
			motion.shift = Vector2(sin(_time * 36.0), cos(_time * 28.0)) * size.x * 0.008
		&"rage", &"shock":
			motion.shift = Vector2(sin(_time * 47.0), cos(_time * 39.0)) * size.x * 0.012
			motion.grow += 0.03
		&"wary":
			motion.lean += 0.03 * sin(_time * 1.6)
	return motion


func _draw() -> void:
	var area := Rect2(Vector2.ZERO, size)
	var frame := Kit.slab(area, slant)
	Cutout.burst_in(self, frame, area, Cast.color(character))
	if Cast.is_valid(character):
		# The picture is cut by the frame itself, so it may lean or turn with its parent.
		var picture := Cast.face(character, pose)
		var place := Cutout.place(picture, area, true)
		var motion := _motion()
		var foot := Vector2(place.get_center().x, area.end.y)
		var back := Transform2D(motion.lean, Vector2.ONE * motion.grow, 0.0, foot + motion.shift).affine_inverse()
		var corners := PackedVector2Array()
		for point: Vector2 in frame:
			corners.append((back * point + foot - place.position) / place.size)
		draw_colored_polygon(frame, Color.WHITE, corners, picture)
	if border > 0.0:
		Kit.edge(self, Kit.inside(frame, border / 2.0), Palette.INK, border)
