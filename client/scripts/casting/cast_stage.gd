class_name CastStage
extends Control
## The scene where a character shows off. Everything is a layer: scenery, light, person, name and
## balloon, and each one moves on its own.
##
## Arriving: a diagonal cut brings the new scenery, the person runs in from the left with the name,
## leaving a trail, both land with a blow and the balloon bursts. Chosen: a jump with a burst
## behind. Waiting: the person breathes and the layers follow the mouse, each one at its depth.
##
## The name and the person are carried by the same piece, `_runner`: in the pictures the body under
## the name is only a stain, so the two can never be apart, not even for one frame.

## Size of the pictures. The feet of everybody stand on the same point.
const PICTURE := Vector2(800, 756)
const FEET := Vector2(378, 716)
const LIGHT := Vector2(378, 300)
const CUT_SECONDS := 0.3
const RUN_SECONDS := 0.4
const JUMP_SECONDS := 0.42
## When whoever runs in stops.
const BLOW := 0.32
const SLANT := 190.0
## Where the run starts, in widths of the stage to the left.
const RUN_FROM := 1.05
const DEPTH_BACK := -7.0
const DEPTH_PERSON := 9.0

var _who := -1
var _before := -1
## Chosen, but still on the way from the disk.
var _next := -1
## Seconds since the person arrived and since it was chosen.
var _time := 0.0
var _chosen_for := 100.0
var _look := Vector2.ZERO
var _marquee := Marquee.new()
var _bubble := Bubble.new()
## Runs in and jumps, with the person drawn on it and the name as its child.
var _runner := Control.new()


func _init() -> void:
	clip_contents = true
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_runner.mouse_filter = MOUSE_FILTER_IGNORE
	_runner.draw.connect(_draw_person)
	add_child(_runner)
	_runner.add_child(_marquee)
	add_child(_bubble)
	resized.connect(_lay_out)


func present(character: int) -> void:
	_next = -1
	if character == _who:
		return
	Cast.prepare_stage(character)
	if _who >= 0 and not Cast.is_stage_ready(character):
		_next = character
		return
	_before = _who
	_who = character
	_time = 0.0
	_chosen_for = 100.0
	_marquee.write(Cast.title(character), Cast.tag(character))
	_bubble.say(Cast.says(character))
	_step(0.0)


## The person was picked: it jumps and says something about it.
func celebrate() -> void:
	_chosen_for = 0.0
	_time = maxf(_time, RUN_SECONDS)
	_bubble.say(" ".join(Lines.pick(&"buys", _who, Preferences.language, randi())))


## Nobody was here before: the next one arrives from nothing.
func clear() -> void:
	_who = -1
	_before = -1
	_next = -1


func _lay_out() -> void:
	var unit := _unit()
	# Inside a control that clips, one without size vanishes as soon as its corner leaves.
	_runner.size = size
	_marquee.size = Vector2(492.0 * unit, 150.0)
	_marquee.pivot_offset = _marquee.size / 2.0
	_bubble.size = Vector2(212, 118) * unit
	_bubble.position = _spot(Vector2(494, 56))
	_bubble.pivot_offset = Vector2(0, _bubble.size.y * 1.2)


## Units of the interface for each pixel of the picture.
func _unit() -> float:
	return size.y / PICTURE.y


func _spot(point: Vector2) -> Vector2:
	var unit := _unit()
	return Vector2((size.x - PICTURE.x * unit) / 2.0, 0) + point * unit


## The slab leans around its middle, so this is where its box goes before leaning.
func _name_at() -> Vector2:
	var middle := _spot(Vector2(366, 512 + Cast.name_drop(_who)))
	return middle - Vector2(_marquee.size.x / 2.0, Marquee.TALL / 2.0)


## How far the person has come, from 0, out of the scene, to 1.
func _arrival(at: float) -> float:
	return 1.0 if Preferences.calm else _overshoot(clampf((at - 0.05) / RUN_SECONDS, 0.0, 1.0))


func _process(delta: float) -> void:
	if _next >= 0 and Cast.is_stage_ready(_next):
		present(_next)
	if is_visible_in_tree() and _who >= 0:
		_step(minf(delta, 0.05))


func _step(delta: float) -> void:
	_time += delta
	_chosen_for += delta
	var wanted := Vector2.ZERO
	if not Preferences.calm:
		wanted = ((get_local_mouse_position() - size / 2.0) / size).clamp(-Vector2.ONE, Vector2.ONE)
	_look = _look.lerp(wanted, 1.0 - exp(-6.0 * delta))
	if Preferences.calm:
		_time = 10.0
	_marquee.strip_in = _slam(_time - 0.34)
	var hit := _time - BLOW
	_marquee.scale = Vector2.ONE * (1.0 + (0.13 * exp(-hit * 9.0) * cos(hit * 15.0) if hit > 0.0 else 0.13) + 0.05 * _jump())
	_marquee.position = _name_at() + _look * Vector2(DEPTH_PERSON, 3.0) + _shake() + Vector2(0, -_jump() * 20.0 * _unit())
	_runner.position = Vector2((_arrival(_time) - 1.0) * size.x * RUN_FROM, -_jump() * 54.0 * _unit())
	var burst := _elastic((_time - 0.38) / 0.45) if _chosen_for > 5.0 else _elastic(_chosen_for / 0.4)
	_bubble.scale = Vector2.ONE * burst
	_bubble.position = _spot(Vector2(494, 56)) + _look * 13.0 + Vector2(0, sin(_time * 1.7) * 2.0)
	queue_redraw()
	_runner.queue_redraw()


func _draw() -> void:
	if _who < 0:
		return
	var cut := clampf(_time / CUT_SECONDS, 0.0, 1.0)
	if _before >= 0 and cut < 1.0:
		_draw_scenery(_before, PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]), 1.02)
	var edge := lerpf(-SLANT, size.x + SLANT, 1.0 - pow(1.0 - cut, 2.0)) if _before >= 0 else size.x + SLANT
	var shown := PackedVector2Array([Vector2.ZERO, Vector2(edge + SLANT * 0.5, 0), Vector2(edge - SLANT * 0.5, size.y), Vector2(0, size.y)])
	for part: PackedVector2Array in Geometry2D.intersect_polygons(shown, PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)])):
		_draw_scenery(_who, part, 1.02 + 0.13 * pow(1.0 - clampf(_time / 0.55, 0.0, 1.0), 3.0) + 0.02 * _jump())
	_draw_light()
	if cut < 1.0 and _before >= 0:
		for band: Array in [[0.0, 26.0, Palette.INK], [26.0, 16.0, Palette.CLOCK], [42.0, 9.0, Kit.CREAM]]:
			var from := edge + float(band[0])
			draw_colored_polygon(PackedVector2Array([Vector2(from + SLANT * 0.5, 0), Vector2(from + band[1] + SLANT * 0.5, 0), Vector2(from + band[1] - SLANT * 0.5, size.y), Vector2(from - SLANT * 0.5, size.y)]), band[2])
	_draw_burst()


func _draw_scenery(who: int, area: PackedVector2Array, zoom: float) -> void:
	var unit := _unit()
	# In wide windows only the scenery grows: the person always fits whole.
	zoom *= maxf(1.0, size.x / (PICTURE.x * unit) * 1.05) if size.x > PICTURE.x * unit + 4.0 else 1.0
	var side := PICTURE * unit * zoom
	var middle := _spot(LIGHT)
	var at := middle - LIGHT * unit * zoom + _look * DEPTH_BACK + _shake() * 0.5
	var places := PackedVector2Array()
	for point: Vector2 in area:
		places.append((point - at) / side)
	if Geometry2D.triangulate_polygon(area).is_empty():
		return
	draw_polygon(area, PackedColorArray([Color.WHITE]), places, Cast.scenery(who))


## Rays that turn slowly behind the person, so the air is never still.
func _draw_light() -> void:
	if Preferences.calm:
		return
	var middle := _spot(LIGHT)
	for ray: int in 9:
		var angle := TAU * ray / 9.0 + _time * 0.09
		var wide := 0.05 + 0.03 * sin(_time * 1.3 + ray * 2.1)
		var reach := size.length()
		draw_polygon(PackedVector2Array([middle, middle + Vector2.from_angle(angle - wide) * reach, middle + Vector2.from_angle(angle + wide) * reach]),
			PackedColorArray([Color(1, 0.96, 0.8, 0.0), Color(1, 0.96, 0.8, 0.13), Color(1, 0.96, 0.8, 0.13)]))


## The star that opens behind whoever was just picked.
func _draw_burst() -> void:
	var share := _chosen_for / 0.55
	if share >= 1.0 or Preferences.calm:
		return
	var open := 1.0 - pow(1.0 - share, 3.0)
	for ring: Array in [[1.0, Palette.INK], [0.95, Palette.CLOCK], [0.72, Kit.CREAM]]:
		var star := PackedVector2Array()
		for tip: int in 32:
			var far := (430.0 if tip % 2 == 0 else 285.0) + 40.0 * sin(tip * 4.1)
			star.append(_spot(LIGHT) + Vector2.from_angle(TAU * tip / 32.0 + share * 0.25) * far * _unit() * open * float(ring[0]))
		draw_colored_polygon(star, Color(ring[1] as Color, 1.0 - pow(share, 3.0)))


func _draw_person() -> void:
	if _who < 0:
		return
	var run := (_time - 0.05) / RUN_SECONDS
	var arrive := _arrival(_time)
	# The trail is the same person, flat, in its own colour.
	if run < 1.25 and not Preferences.calm:
		for ghost: int in [3, 2, 1]:
			var late := _overshoot(clampf(run - ghost * 0.13, 0.0, 1.0))
			_put(late - arrive, 1.0 - late, Vector2.ONE, Color(Cast.color(_who).lightened(0.25), 0.34 * clampf(1.25 - run, 0.0, 1.0)))
	var pose := Vector2.ONE
	# Lands squashed and springs back.
	var landed := _time - 0.05 - RUN_SECONDS * 0.72
	if landed > 0.0:
		var spring := 0.075 * exp(-landed * 7.5) * cos(landed * 21.0)
		pose = Vector2(1.0 + spring, 1.0 - spring)
	var jump := _chosen_for / JUMP_SECONDS
	if jump < 2.4:
		var bend := -0.09 * sin(PI * clampf(jump, 0.0, 1.0)) if jump < 1.0 else 0.1 * exp(-(jump - 1.0) * 4.0) * cos((jump - 1.0) * 9.0)
		pose += Vector2(bend, -bend)
	var breath := 0.0065 * sin(_time * 2.1)
	pose += Vector2(-breath * 0.5, breath)
	if Preferences.calm:
		pose = Vector2.ONE
	_put(0.0, 1.0 - arrive, pose, Color.WHITE)


## `behind` is the distance from the runner, for the trail, and `hurry` is how much it leans.
func _put(behind: float, hurry: float, pose: Vector2, tint: Color) -> void:
	var unit := _unit()
	var feet := _spot(FEET) + _look * Vector2(DEPTH_PERSON, DEPTH_PERSON * 0.3) + Vector2(behind * size.x * RUN_FROM, 0)
	var lean := hurry * 0.16 + (0.0 if Preferences.calm else 0.004 * sin(_time * 1.1) + _look.x * 0.006)
	_runner.draw_set_transform(feet, lean, pose * unit)
	_runner.draw_texture_rect(Cast.hero(_who), Rect2(-FEET, PICTURE), false, tint)
	_runner.draw_set_transform(Vector2.ZERO)


## How high the jump is now, from 0 to 1.
func _jump() -> float:
	return sin(PI * clampf(_chosen_for / JUMP_SECONDS, 0.0, 1.0)) if not Preferences.calm else 0.0


## The whole scene trembles when the name hits and when the jump lands.
func _shake() -> Vector2:
	if Preferences.calm:
		return Vector2.ZERO
	var strength := 0.0
	for blow: float in [_time - BLOW, _chosen_for - JUMP_SECONDS]:
		if blow > 0.0:
			strength += 7.0 * exp(-blow * 13.0)
	return Vector2(sin(_time * 83.0), cos(_time * 71.0)) * strength


static func _overshoot(share: float) -> float:
	var left := share - 1.0
	return 1.0 + left * left * (2.4 * left + 1.4)


static func _slam(since: float) -> float:
	var share := clampf(since / 0.17, 0.0, 1.0)
	return share * share * share + (0.03 * exp(-(since - 0.17) * 16.0) * sin((since - 0.17) * 40.0) if since > 0.17 else 0.0)


static func _elastic(share: float) -> float:
	if share <= 0.0:
		return 0.001
	return 1.0 if share >= 1.0 else 1.0 - pow(2.0, -9.0 * share) * cos(share * 11.0)
