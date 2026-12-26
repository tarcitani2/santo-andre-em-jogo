class_name TrainShow
extends Node3D
## The Christmas train over the board, as it is in one moment of its song. Nothing here runs by
## itself: `play(beat)` puts every piece in its place, so any moment looks always the same and may
## be photographed. The beats are the ones of tools/music/trem.py.
##
##     0 to 4    the lights go out          16 to 20   looking at it from the front
##     4 to 8    a lamp in the dark         20 to 24   from the sky, with the presents falling
##     8 to 12   behind it                  24 to 27.5 it leaves the ground, straight at the eye
##     12 to 16  from the ground            28 to 32   the lights are back

const CARS := 4
## Where the track goes: this much inside the ring of spaces.
const INSIDE := 0.84
const BEND := 0.72
const RAIL := 0.2
const LAMP_AT := 4.0
const START := 8.0
const LIFT := 24.0
const GONE := 27.5
const FINALE := 28.0
const LENGTH := 32.0
## When the engine gets to the eye.
const CROSSES := 27.3
## Beats that a present is in the air.
const TOSS := 1.5
const FLAKES := 220
const PUFFS := 44
const SPARKS := 24
const TOWERS := 64
## Whoever is watching, when it leaves the table.
const EYE := Vector3(0.0, 3.1, 10.4)
const BULBS: Array[Color] = [Color("ff4b3e"), Color("ffd24a"), Color("52d273"), Color("5ab6ff"), Color("ff7ad1")]
## When it comes back only to take the rest, it does not stop to be admired.
const BACK_START := 1.0
const BACK_LIFT := 7.5
const BACK_LENGTH := 10.0

var table: Table
## The spaces that get a present, and the golden one among them.
var gifts: Array[int] = []
var golden := MatchData.NOBODY
## The space where the engine waits in the dark.
var station := 0
## Comes back for what is left instead of bringing it.
var is_leaving := false

var _track := Curve3D.new()
var _flight := Curve3D.new()
## Where on the track the engine is before it starts.
var _origin := 0.0
var _lap := 0.0
var _cars: Array[Node3D] = []
var _rails := MultiMeshInstance3D.new()
var _bulbs := MultiMeshInstance3D.new()
var _halos := MultiMeshInstance3D.new()
var _smoke := MultiMeshInstance3D.new()
var _snow := MultiMeshInstance3D.new()
var _town := Node3D.new()
var _driver := Sprite3D.new()
## Beat at which each present leaves the train.
var _tosses: Dictionary[int, float] = {}
var _halo_count := 0
## Where the camera is now.
var _eye := Vector3(0, 30, 12)
## How fast it gets faster in the air, in units of track.
var _push := 0.0


func _ready() -> void:
	_lay_track()
	_origin = _track.get_closest_offset(table.world_of(station))
	for index: int in CARS + 1:
		var car := TrainModel.engine() if index == 0 else TrainModel.car(index - 1)
		_cars.append(car)
		add_child(car)
	_seat_driver()
	_build_lights()
	_build_town()
	_plan_tosses()
	table.gifts.is_filmed = true
	play(0.0)


func _exit_tree() -> void:
	table.gifts.is_filmed = false
	table.film(Vector3.ZERO, Vector3.ZERO, 30.0, 0.0, 0.0)
	table.set_night(0.0)
	if is_leaving:
		table.gifts.clear()
	for space: int in table.gifts.spaces():
		_put_gift(space, 9.0)


static func find_station(circuit: Circuit, data: MatchData) -> int:
	for space: int in circuit.count:
		if data.spaces()[space].get("sector", "") == "rail":
			return space
	return 0


# --- What is built once ---

func _lay_track() -> void:
	var half := Vector2(absf(table.world_of(0).x), absf(table.world_of(0).z)) - Vector2.ONE * INSIDE
	var corners: Array[Vector2] = [Vector2(half.x, -half.y), half, Vector2(-half.x, half.y), -half]
	# Clockwise, as people walk. Each bend is a quarter of a circle.
	var ways: Array[Vector2] = [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP]
	var pull := BEND * 0.5523
	for index: int in 4:
		var way := ways[index]
		var next := ways[(index + 1) % 4]
		_add_point(corners[index] - way * BEND, Vector2.ZERO if index == 0 else -way * 0.01, way * pull)
		_add_point(corners[index] + next * BEND, -next * pull, next * 0.01)
	_add_point(corners[0] - ways[0] * BEND, -ways[0] * 0.01, Vector2.ZERO)
	_track.bake_interval = 0.05
	_lap = _track.get_baked_length()


func _add_point(at: Vector2, before: Vector2, after: Vector2) -> void:
	_track.add_point(Vector3(at.x, 0, at.y), Vector3(before.x, 0, before.y), Vector3(after.x, 0, after.y))


func _seat_driver() -> void:
	var tonho := Cast.PEOPLE.find_custom(func(person: Dictionary) -> bool: return person["slug"] == "tonho")
	_driver.texture = Cast.body(maxi(tonho, 0), true)
	_driver.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	# Head and shoulders, behind the slanted glass.
	var whole := _driver.texture.get_size()
	_driver.region_enabled = true
	_driver.region_rect = Rect2(whole * Vector2(0.2, 0.0), whole * Vector2(0.6, 0.27))
	_driver.pixel_size = 0.155 / _driver.region_rect.size.y
	_driver.transform = Transform3D(Basis(Vector3.FORWARD, Vector3(-0.535, 0.845, 0), Vector3(0.845, 0.535, 0)), TrainModel.DRIVER)
	_cars[0].add_child(_driver)


func _build_lights() -> void:
	var pieces := ceili(_lap / RAIL)
	_fill(_rails, TrainModel.rail(_lap / pieces), pieces)
	for index: int in pieces:
		var along := _origin + index * _lap / pieces
		_rails.multimesh.set_instance_transform(index, _on_track(along))
	var ball := SphereMesh.new()
	ball.radius = 0.026
	ball.height = 0.052
	ball.radial_segments = 8
	ball.rings = 4
	ball.material = TrainModel.glow()
	_fill(_bulbs, ball, (CARS + 1) * 14, true)
	_fill(_halos, _sheet(_paper(FestiveLights.disc([Color(Color.WHITE, 0.75), Color(Color.WHITE, 0.2), Color(Color.WHITE, 0.0)], [0.0, 0.35, 1.0]), true)), (CARS + 1) * 14 + SPARKS + 30, true)
	_fill(_smoke, _sheet(_paper(FestiveLights.disc([Color(Kit.CREAM, 1.0), Color(Kit.CREAM, 1.0), Color(Palette.INK, 1.0), Color(Palette.INK, 1.0), Color(Palette.INK, 0.0)], [0.0, 0.8, 0.84, 0.94, 0.98], 128), false)), PUFFS, true)
	_fill(_snow, _sheet(_paper(FestiveLights.disc([Color.WHITE, Color.WHITE, Color(Color.WHITE, 0.0)], [0.0, 0.6, 1.0]), false)), FLAKES, true)


func _fill(holder: MultiMeshInstance3D, mesh: Mesh, count: int, has_colors := false) -> void:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = has_colors
	many.mesh = mesh
	many.instance_count = count
	many.visible_instance_count = 0
	holder.multimesh = many
	# They are all over the table: there is nothing to gain in looking for who is out of sight.
	holder.custom_aabb = AABB(Vector3(-60, -10, -60), Vector3(120, 80, 120))
	add_child(holder)


static func _sheet(material: Material) -> QuadMesh:
	var quad := QuadMesh.new()
	quad.material = material
	return quad


## Paper that always faces the eye.
static func _paper(picture: Texture2D, shines: bool) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if shines else BaseMaterial3D.BLEND_MODE_MIX
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.billboard_keep_scale = true
	material.vertex_color_use_as_albedo = true
	material.albedo_texture = picture
	return material


## Santo André around the table: dark towers with some windows still on, and the stars.
func _build_town() -> void:
	var walls := MeshKit.new()
	var windows := MeshKit.new()
	var sky := MeshKit.new()
	for index: int in TOWERS:
		var angle := TAU * index / TOWERS + _noise(index, 1.0) * 0.05
		var far := 15.0 + _noise(index, 2.0) * 7.0
		var tall := 1.6 + pow(_noise(index, 3.0), 2.0) * 6.5
		var wide := 1.1 + _noise(index, 4.0) * 1.1
		var frame := Transform3D(Basis(Vector3.UP, -angle - PI / 2.0), Vector3(cos(angle) * far, -0.3, sin(angle) * far))
		walls.frame = frame
		var shade := Color("18204a").lerp(Color("0d1230"), _noise(index, 5.0))
		walls.box(Vector3.ZERO, Vector3(wide, tall, wide * 0.8), shade)
		if index % 3 == 0:
			walls.box(Vector3(0, tall, 0), Vector3(wide * 0.4, 0.35, wide * 0.3), shade)
		windows.frame = frame
		var floors := int(tall / 0.42)
		for level: int in floors:
			for column: int in 3:
				if _noise(index * 31 + level * 7 + column, 6.0) > 0.62:
					windows.box(Vector3((column - 1) * wide * 0.28, 0.2 + level * 0.42, wide * 0.4), Vector3(wide * 0.15, 0.2, 0.03), TrainModel.LIT if _noise(level + index, 7.0) > 0.3 else Color("9fd0ff"))
	for star: int in 130:
		var around := _noise(star, 8.0) * TAU
		var high := 0.12 + _noise(star, 9.0) * 0.9
		sky.box(Vector3(cos(around) * cos(high), sin(high), sin(around) * cos(high)) * 42.0, Vector3.ONE * (0.09 + _noise(star, 10.0) * 0.12), Color("dfe8ff"))
	for part: MeshKit in [walls, windows, sky]:
		_town.add_child(part.node(TrainModel.glow()))
	add_child(_town)


static func _noise(index: float, salt: float) -> float:
	return fposmod(sin(index * 127.1 + salt * 311.7) * 43758.5453, 1.0)


# --- The way of the train ---

## How far the engine went, in units of track, since it started.
func _run(beat: float) -> float:
	var from := BACK_START if is_leaving else START
	var until := BACK_LIFT if is_leaving else LIFT
	var part := (beat - from) / (until - from)
	if part <= 0.0:
		return 0.0
	# It starts heavy and never slows down.
	if part < 1.0:
		return (0.3 * part * part + 0.7 * part) * _lap
	var in_air := beat - until
	return _lap + 1.3 * _lap / (until - from) * in_air + _push * in_air * in_air


func _on_track(along: float) -> Transform3D:
	var at := _track.sample_baked(fposmod(along, _lap), true)
	var ahead := _track.sample_baked(fposmod(along + 0.06, _lap), true)
	return _facing(at, ahead - at)


static func _facing(at: Vector3, way: Vector3) -> Transform3D:
	var forward := way.normalized()
	var side := forward.cross(Vector3.UP).normalized()
	return Transform3D(Basis(forward, side.cross(forward), side), at)


## Where a point of the train is when it went `far`, on the ground or already in the air.
func _point(far: float) -> Vector3:
	if far <= _lap:
		return _track.sample_baked(fposmod(_origin + far, _lap), true)
	return _flight.sample_baked(minf(far - _lap, _flight.get_baked_length() - 0.01), true)


## The end of the lap is a ramp to the eye of whoever is watching.
func _plan_flight() -> void:
	if _flight.point_count > 0:
		return
	var from := _on_track(_origin)
	var way := from.basis.x
	_flight.bake_interval = 0.08
	if is_leaving or Preferences.calm:
		_flight.add_point(from.origin, Vector3.ZERO, way * 2.0)
		_flight.add_point(from.origin + way * 5.0 + Vector3(0, 5.0, -6.0), Vector3(0, -2.0, 3.0), Vector3(0, 6.0, -9.0))
		_flight.add_point(from.origin + way * 6.0 + Vector3(0, 26.0, -30.0), Vector3(0, -8.0, 8.0))
		return
	_flight.add_point(from.origin, Vector3.ZERO, way * 1.6)
	_flight.add_point(Vector3(2.7, 1.35, 1.5), Vector3(1.1, -0.75, -0.9), Vector3(-1.3, 0.7, 0.7))
	_flight.add_point(Vector3(-1.3, 2.55, 0.9), Vector3(1.5, -0.25, 0.5), Vector3(-1.3, 0.2, -0.2))
	_flight.add_point(Vector3(-2.2, 2.9, 3.0), Vector3(-0.7, -0.1, -1.0), Vector3(0.7, 0.05, 1.1))
	_flight.add_point(Vector3(-0.1, 2.95, 8.0), Vector3(-0.6, 0.0, -1.8), Vector3(0.1, 0.0, 1.5))
	_flight.add_point(Vector3(0.15, 2.95, 20.0), Vector3(0, 0, -3.0))
	# Fast enough to be on the eye exactly on time.
	var time := CROSSES - LIFT
	_push = (_flight.get_closest_offset(EYE) - 1.3 * _lap / (LIFT - START) * time) / (time * time)


func _place_cars(beat: float) -> void:
	_plan_flight()
	var far := _run(beat)
	for index: int in _cars.size():
		var middle := far - index * TrainModel.GAP
		var front := _point(middle + 0.3)
		var rear := _point(middle - 0.3)
		var car := _cars[index]
		car.transform = _facing((front + rear) / 2.0, front - rear)
		# The weight of each car, a little after the one in front.
		if not Preferences.calm:
			var rock := clampf(far / 2.0, 0.0, 1.0)
			car.position.y += absf(sin(beat * PI + index * 0.9)) * 0.022 * rock
			car.rotate_object_local(Vector3.RIGHT, sin(beat * PI * 0.5 + index * 1.3) * 0.045 * rock)


# --- One moment ---

func play(beat: float) -> void:
	_place_cars(beat)
	_halo_count = 0
	var is_dark := _darkness(beat)
	var lamp := Vector4.ZERO
	var engine := _cars[0]
	var shines := beat >= (0.4 if is_leaving else LAMP_AT)
	if shines:
		var ahead := engine.transform * Vector3(1.0, 0.45, 0.0)
		var flicker := 1.0 if is_leaving or beat > LAMP_AT + 0.75 or fmod(beat * 6.0, 1.0) > 0.4 else 0.3
		lamp = Vector4(ahead.x, ahead.y, ahead.z, 3.6 * flicker)
		for side: float in [-1.0, 1.0]:
			_halo(engine.transform * (TrainModel.LAMP + Vector3(0.05, 0.0, side * TrainModel.LAMP_WIDE)), 1.0 * flicker, Color("ffe6a0"))
		_play_wire(beat)
	var is_seen := is_leaving or (beat < FINALE + 0.2 and beat >= LAMP_AT)
	for car: Node3D in _cars:
		car.visible = is_seen
	_driver.modulate = Color.WHITE.lerp(Color(0.72, 0.68, 0.85), is_dark)
	_rails.multimesh.visible_instance_count = _rails_shown(beat)
	_town.visible = _film_share(beat) > 0.0
	_play_bulbs(beat, shines and is_seen)
	_play_smoke(beat, shines and is_seen)
	_play_sparks(beat)
	_play_snow(beat)
	_play_gifts(beat)
	_halos.multimesh.visible_instance_count = _halo_count
	_aim(beat)
	table.set_night(is_dark, lamp)
	table.gifts.visible = true


## The lights go out in steps, one for each of the first beats, and come back all at once.
func _darkness(beat: float) -> float:
	if is_leaving:
		return 0.55 * smoothstep(0.0, 0.8, beat) * (1.0 - smoothstep(BACK_LENGTH - 2.0, BACK_LENGTH - 1.0, beat))
	if beat < 4.0:
		var step := floorf(beat)
		return minf(1.0, (step + smoothstep(0.0, 0.25, beat - step)) / 4.0)
	# From the sky there is more to see than what the lamp shows.
	return 1.0 - 0.24 * smoothstep(19.8, 20.6, beat) if beat < FINALE else 0.0


func _rails_shown(beat: float) -> int:
	var count := _rails.multimesh.instance_count
	if is_leaving:
		return int(count * clampf(beat / 0.9, 0.0, 1.0)) if beat < BACK_LIFT + 1.0 else 0
	if beat >= FINALE:
		return 0
	# They come out of the dark in front of the engine and always ahead of it.
	return int(count * clampf(maxf((beat - 5.5) / 3.5, 0.0), 0.0, 1.0))


func _halo(at: Vector3, side: float, color: Color) -> void:
	var many := _halos.multimesh
	if _halo_count >= many.instance_count:
		return
	many.set_instance_transform(_halo_count, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * side), at))
	many.set_instance_color(_halo_count, color)
	_halo_count += 1


## A string of lights on each side of every car, two colours at a time.
func _play_bulbs(beat: float, shines: bool) -> void:
	var many := _bulbs.multimesh
	many.visible_instance_count = many.instance_count if shines else 0
	if not shines:
		return
	var from := 0.4 if is_leaving else LAMP_AT + 2.0
	var index := 0
	for car: int in _cars.size():
		for side: float in [-1.0, 1.0]:
			for bulb: int in 7:
				var part := bulb / 6.0
				var sag := sin(part * PI * 2.0) * sin(part * PI * 2.0) * 0.045
				var at := _cars[car].transform * Vector3(lerpf(-0.42, 0.42 if car > 0 else 0.2, part), 0.44 - sag, side * 0.198)
				var is_on := beat > from + car * 0.25 and (int(beat * 2.0) + bulb) % 3 != 0
				var color := BULBS[(bulb + car) % BULBS.size()]
				many.set_instance_transform(index, Transform3D(Basis.IDENTITY, at))
				many.set_instance_color(index, color if is_on else color.darkened(0.7))
				if is_on:
					_halo(at, 0.3, color)
				index += 1


## The pantograph bites the wire: blue light, always at the same moments.
func _play_wire(beat: float) -> void:
	var tick := floorf(beat * 4.0)
	if Preferences.calm or _run(beat) <= 0.0 or _noise(tick, 9.0) < 0.62:
		return
	var fade := 1.0 - fposmod(beat * 4.0, 1.0)
	_halo(_cars[0].transform * TrainModel.PANTOGRAPH, 0.9 * fade, Color("8fd0ff"))
	_halo(_cars[0].transform * (TrainModel.PANTOGRAPH + Vector3(-0.1, 0.05, 0.1 - 0.2 * _noise(tick, 3.0))), 0.35 * fade, Color("e6f6ff"))


## The snow that the last car throws up. Each puff stays where it was born, grows and is gone.
func _play_smoke(beat: float, shines: bool) -> void:
	var many := _smoke.multimesh
	many.visible_instance_count = PUFFS if shines else 0
	if not shines:
		return
	var every := 0.125
	var last := floorf(beat / every) * every
	for index: int in PUFFS:
		var born := last - index * every
		var age := (beat - born) / (PUFFS * every)
		if born < (0.5 if is_leaving else LAMP_AT + 0.5) or born > (BACK_LENGTH if is_leaving else GONE):
			many.set_instance_transform(index, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.001), Vector3(0, -5, 0)))
			continue
		var last_car := _run(born) - CARS * TrainModel.GAP
		if last_car <= -CARS * TrainModel.GAP + 0.05:
			many.set_instance_transform(index, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.001), Vector3(0, -5, 0)))
			continue
		var place := _point(last_car - 0.45) + Vector3(0, 0.12, 0)
		var wander := Vector3(sin(born * 9.0), 0.0, cos(born * 7.0)) * 0.3 * age
		var size := lerpf(0.14, 0.5, sqrt(age)) * (1.0 - smoothstep(0.7, 1.0, age)) * (0.85 + 0.3 * _noise(born * 8.0, 4.0))
		# Not in the eye.
		size *= smoothstep(0.7, 2.4, (place + Vector3(0, age * 0.5, 0)).distance_to(_eye))
		many.set_instance_transform(index, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * maxf(size, 0.001)), place + Vector3(0, age * 0.5, 0) + wander))
		many.set_instance_color(index, Color(0.8, 0.82, 0.95) if not is_leaving else Color.WHITE)


func _engine_at(beat: float) -> Transform3D:
	var far := _run(beat)
	var front := _point(far + 0.3)
	var rear := _point(far - 0.3)
	return _facing((front + rear) / 2.0, front - rear)


## Where the wheels complain: on the bends, and when it leaves the ground.
func _play_sparks(beat: float) -> void:
	if Preferences.calm or is_leaving or beat < START or beat > LIFT + 1.0:
		return
	for index: int in SPARKS:
		var life := 0.7
		var born := (floorf(beat * 12.0) - index) / 12.0
		var age := (beat - born) / life
		if age >= 1.0:
			break
		var here := _engine_at(born)
		var turn := here.basis.x.angle_to(_engine_at(born + 0.12).basis.x)
		if turn < 0.05 and absf(born - LIFT) > 0.4:
			continue
		var side := -1.0 if index % 2 == 0 else 1.0
		var way := here.basis * Vector3(-0.9 - _noise(born * 12.0, 1.0), 0.5 + _noise(born * 12.0, 2.0), side * (0.4 + _noise(born * 12.0, 3.0)))
		_halo(here * Vector3(-0.1, 0.05, side * 0.16) + way * age * 0.55 + Vector3(0, -0.5 * age * age, 0), 0.24 * (1.0 - age), Color("ffc24a"))


func _play_snow(beat: float) -> void:
	var many := _snow.multimesh
	var part := smoothstep(2.0, 6.0, beat) if not is_leaving else 1.0 - smoothstep(4.0, 8.0, beat)
	many.visible_instance_count = int(FLAKES * part)
	var filmed := _film_share(beat) > 0.0
	for index: int in many.visible_instance_count:
		var fall := fposmod(_noise(index, 1.0) - beat * (0.05 + 0.03 * _noise(index, 2.0)), 1.0)
		var at := Vector3((_noise(index, 3.0) - 0.5) * 13.0 + sin(beat * 0.6 + index) * 0.2, fall * 5.0, (_noise(index, 4.0) - 0.5) * 10.0)
		many.set_instance_transform(index, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * ((0.05 if filmed else 0.085) * (0.6 + 0.8 * _noise(index, 5.0)))), at))
		many.set_instance_color(index, Color(0.95, 0.97, 1.0, 0.9))
	if not is_leaving:
		Table.set_snow(smoothstep(6.0, 20.0, beat))
	else:
		Table.set_snow(1.0 - smoothstep(4.0, 8.0, beat))


# --- Presents ---

## Each one leaves the train when it goes by, always on a quarter of a beat. The golden one is
## the last, thrown from the air.
func _plan_tosses() -> void:
	for space: int in gifts:
		var off := fposmod(_track.get_closest_offset(table.world_of(space)) - _origin, _lap)
		var beat := BACK_START if is_leaving else START
		var until := BACK_LIFT if is_leaving else LIFT - 0.5
		while beat < until and _run(beat) - TrainModel.GAP * 1.5 < off:
			beat += 0.05
		_tosses[space] = roundf(beat * 4.0) / 4.0
	if not is_leaving and golden != MatchData.NOBODY:
		_tosses[golden] = LIFT + 0.75


## When each present touches the board, or gets into the train on the way back.
func landings() -> Array[float]:
	var beats: Array[float] = []
	for space: int in _tosses:
		beats.append(_tosses[space] + TOSS)
	return beats


func _play_gifts(beat: float) -> void:
	for space: int in gifts:
		var part: float = (beat - _tosses.get(space, 0.0)) / TOSS
		_put_gift(space, 1.0 - part if is_leaving else part)
		if not is_leaving and part > 0.0 and part < 1.9:
			# A trail of light on the way, and a flash where it falls.
			var box := table.gifts.box_of(space)
			var glow := 0.8 if part < 1.0 else 1.9 * exp(-(part - 1.0) * 4.0)
			if box != null:
				_halo(box.position + Vector3(0, 0.16, 0), glow, Color("ffcf5a"))


## `part` goes from zero, still in the car, to one, on its space, and a bit more to settle.
func _put_gift(space: int, part: float) -> void:
	var box := table.gifts.box_of(space)
	if box == null:
		return
	box.visible = part > 0.0
	if part <= 0.0:
		return
	var ground := table.world_of(space) + GiftBoxes.PLACE
	if part >= 1.0:
		var settle := (part - 1.0) * TOSS
		var bounce := absf(sin(settle * PI * 2.0)) * exp(-settle * 4.5) * 0.3 if not is_leaving else 0.0
		box.position = ground + Vector3(0, bounce, 0)
		var squash := exp(-settle * 7.0) * 0.45 if settle < 1.5 and not is_leaving else 0.0
		box.scale = Vector3(1.0 + squash, 1.0 - squash, 1.0 + squash)
		box.rotation.x = 0.0
		return
	var tossed: float = _tosses.get(space, 0.0)
	var from := _car_at(tossed + (TOSS if is_leaving else 0.0), 1 + space % CARS)
	if space == golden and not is_leaving:
		from = _engine_at(tossed).origin
	box.position = from.lerp(ground, part) + Vector3(0, sin(part * PI) * (1.1 if not is_leaving else 0.7), 0)
	box.scale = Vector3.ONE * lerpf(0.6, 1.0, part)
	box.rotation.x = (1.0 - part) * TAU * (0.0 if Preferences.calm else 1.5)


func _car_at(beat: float, car: int) -> Vector3:
	return _point(_run(beat) - car * TrainModel.GAP) + Vector3(0, 0.7, 0)


# --- The camera ---

## How much the film counts over the usual view of the table.
func _film_share(beat: float) -> float:
	if is_leaving or Preferences.calm or beat >= FINALE:
		return 0.0
	return smoothstep(LAMP_AT + 0.4, START - 0.8, beat)


func _aim(beat: float) -> void:
	var share := _film_share(beat)
	if share <= 0.0:
		table.film(Vector3.ZERO, Vector3.ZERO, 30.0, 0.0, 0.0)
		_eye = Vector3(0, 30, 12)
		return
	var engine := _cars[0].transform
	var far := _run(beat)
	var inward := -engine.basis.z if engine.basis.z.dot(-engine.origin) < 0.0 else engine.basis.z
	var eye := Vector3.ZERO
	var look := engine.origin + Vector3(0, 0.32, 0)
	var lens := 50.0
	var roll := 0.0
	if beat < 12.0:
		# In front of the lamp, and then it leaves and the eye runs after the last car.
		var waiting := engine.origin + engine.basis.x * 2.5 + inward * 0.75 + Vector3(0, 0.36, 0)
		if beat < START + 0.5:
			eye = waiting + engine.basis.x * (START - minf(beat, START)) * 0.12
			lens = 44.0
		else:
			var tail := far - CARS * TrainModel.GAP
			# Over the tower of the station, and then down to the cars.
			eye = _point(tail - 1.5) + Vector3(0, lerpf(2.3, 1.2, smoothstep(8.6, 10.6, beat)), 0) - inward * 0.3
			look = _point(tail + 3.2) + Vector3(0, 0.25, 0)
			lens = 66.0
			roll = 0.05 * sin(beat * 1.3)
	elif beat < 16.0:
		# From the ground, next to the bend where it is about to come.
		var spot := _on_track(_origin + _run(14.4))
		var within := -spot.origin.normalized()
		eye = spot.origin + within * 1.25 + Vector3(0, 0.17, 0)
		lens = 58.0
		roll = -0.09
	elif beat < 20.0:
		# It comes straight at the eye, which runs away from it.
		var lead := lerpf(3.0, 1.75, smoothstep(16.0, 20.0, beat))
		eye = _point(far + lead) + Vector3(0, 0.55, 0) + inward * 0.08
		look = engine.origin + Vector3(0, 0.36, 0)
		lens = 56.0
		roll = 0.07 * sin(beat * 2.0)
	elif beat < LIFT:
		# From the sky, turning with it.
		var around := lerpf(0.5, 1.75, smoothstep(20.0, 25.0, beat))
		eye = Vector3(cos(around) * 7.4, 5.4, sin(around) * 7.9)
		look = Vector3(0, 0.0, 0.2)
		lens = 46.0
	else:
		# It jumps out of the table and goes through whoever is watching.
		var back := smoothstep(LIFT, LIFT + 1.2, beat)
		eye = Vector3(0.0, 5.0, 8.6).lerp(EYE, back)
		look = Vector3(0, 0.6, 0).lerp(engine.origin + Vector3(0, 0.25, 0), back * 0.8)
		lens = 48.0
	var shake := _shake(beat)
	_eye = eye + shake
	table.film(_eye, look + shake * 0.4, lens, roll, share)


func _shake(beat: float) -> Vector3:
	var force := 0.012 * smoothstep(4.0, 8.0, beat)
	if beat > START and beat < LIFT:
		force = 0.018
	if beat > LIFT:
		force = 0.05 * smoothstep(LIFT, GONE, beat)
	# Every cut arrives with a blow.
	for cut: float in [START, 12.0, 16.0, 20.0, LIFT]:
		if beat >= cut:
			force += 0.09 * exp(-(beat - cut) * 5.0)
	return Vector3(sin(beat * 41.0), cos(beat * 37.0), sin(beat * 29.0)) * force
