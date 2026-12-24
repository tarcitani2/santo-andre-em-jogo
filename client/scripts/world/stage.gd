class_name Stage
extends Node3D
## The city and the camera. Every screen looks through the same window; only the shot changes.
##
## A strong event moves the camera once and then it rests, because a joke needs a still frame.

enum Shot { TOUR, FOLLOW, LOT, DEAL, WIDE }

const DISTRICT_WIDTH := 4.0
const RAIL_Z := 12.6
const DAY_SECONDS := 540.0
const TOUR_SECONDS := 8.0
const CUT_DISTANCE := 9.0
const PEOPLE_IN_DEAL := 3
## Scenery before any match exists, by the space in the middle of each neighbourhood.
const DEFAULT_DISTRICTS: Dictionary[int, String] = {
	2: "paranapiacaba", 6: "vila_luzita", 10: "capuava", 16: "utinga",
	22: "santa_teresinha", 26: "centro", 30: "vila_assuncao", 36: "jardim",
}


## Colours of one hour. The paper of the interface never changes with them.
class Hour:
	var top: Color
	var middle: Color
	var low: Color
	var disc: Color
	var cloud: Color
	var sun: Color
	var energy: float
	var shade: Color
	var night: float
	var height: float

	func _init(top_: String, middle_: String, low_: String, disc_: String, cloud_: String, sun_: String, energy_: float, shade_: String, night_: float, height_: float) -> void:
		top = Color(top_)
		middle = Color(middle_)
		low = Color(low_)
		disc = Color(disc_)
		cloud = Color(cloud_)
		sun = Color(sun_)
		energy = energy_
		shade = Color(shade_)
		night = night_
		height = height_

	func toward(other: Hour, share: float) -> Hour:
		var mix := Hour.new("000", "000", "000", "000", "000", "000", 0, "000", 0, 0)
		for field: StringName in [&"top", &"middle", &"low", &"disc", &"cloud", &"sun", &"energy", &"shade", &"night", &"height"]:
			mix.set(field, lerp(get(field), other.get(field), share))
		return mix


## A place for the camera, in the frame of whatever it looks at.
class View:
	var focus := Vector3.ZERO
	var yaw := 0.0
	var side := 0.0
	var up := 2.6
	var back := 6.2
	var aim := 1.4
	var ahead := 1.2
	var lens := 44.0
	var roll := 0.0


static var _hours: Array[Hour] = [
	Hour.new("2f86cc", "8fd6e8", "ffeebc", "fff6dc", "fff7df", "fff1d2", 0.4, "6f7cae", 0.0, 0.5),
	Hour.new("2a7cc6", "86cfe6", "ffeebc", "fff6dc", "fff7df", "fff6e2", 0.41, "7380b4", 0.0, 0.62),
	Hour.new("6f4a93", "e8697a", "ffc27a", "ffe08a", "ffc79b", "ffb27a", 0.42, "7a6192", 0.3, 0.24),
	Hour.new("1d1536", "4a2f63", "a05a86", "eaf1ff", "3a2350", "9fb0ff", 0.27, "56599a", 1.0, 0.55),
]
static var _hot := Hour.new("5c0f25", "d8332a", "ff8a4a", "fff0d4", "240f20", "ffb08a", 0.44, "7d4a6a", 0.7, 0.36)

var _shot := Shot.TOUR
var _hour := 0.1
var _heat := 0.0
var _heat_goal := 0.0
var _weather := "clear"
var _view := View.new()
var _goal := View.new()
var _speed := 2.6
var _kick := 0.0
var _time := 0.0
var _tour_left := 0.0
var _tour_stop := -1
var _followed := MatchData.NOBODY
var _signature := ""
var _actors: Dictionary[int, Figure] = {}
var _districts: Dictionary[int, String] = {}

@onready var street: Street = %Street
@onready var camera: Camera3D = %Camera
@onready var _city: Node3D = %City
@onready var _crew: Node3D = %Crew
@onready var _heavens: Heavens = %Heavens
@onready var _sun: DirectionalLight3D = %Sun
@onready var _rain: CPUParticles3D = %Rain
@onready var _environment: Environment = (%World as WorldEnvironment).environment


func _ready() -> void:
	_raise_city(Circuit.new(13, 9), DEFAULT_DISTRICTS)
	_paint_light()
	tour()


func _process(delta: float) -> void:
	_time += delta
	if not Preferences.calm:
		_hour = fposmod(_hour + delta / DAY_SECONDS, 1.0)
	_heat = move_toward(_heat, _heat_goal, delta * 2.4)
	_paint_light()
	match _shot:
		Shot.TOUR:
			_run_tour(delta)
		Shot.FOLLOW:
			_aim_at_person()
	# Far away means a cut, never a flight over the city.
	if _view.focus.distance_to(_goal.focus) > CUT_DISTANCE and _shot != Shot.WIDE:
		_blend(1.0)
	_kick = move_toward(_kick, 0.0, delta * 3.2)
	_blend(1.0 - exp(-_speed * delta))
	_place_camera()


## Name of the neighbourhood on the screen during the tour of the menu.
func tour_stop() -> String:
	return _districts.get(_tour_stop, "")


func tour() -> void:
	_shot = Shot.TOUR
	_clear_crew()
	street.clear()
	_heat_goal = 0.0
	_weather = "clear"
	_tour_left = 0.0


func show_match(data: MatchData) -> void:
	street.build(data)
	var districts: Dictionary[int, String] = {}
	for item: Dictionary in data.board["neighborhoods"]:
		var streets := data.streets_of_neighborhood(item["id"])
		districts[data.space_of(streets[1])] = item["id"]
	_raise_city(street.circuit, districts)
	_clear_crew()
	follow(data.turn())
	_jump()


## Walks beside one person, from inside the loop, so the neighbourhood is always behind.
func follow(player: int) -> void:
	_clear_crew()
	_heat_goal = 0.0
	if _shot != Shot.FOLLOW or _followed != player:
		_speed = 3.2
	_shot = Shot.FOLLOW
	_followed = player


## Closer to one lot: a purchase, works, a plate to read.
func look_at_lot(space: int, closeness := 0.5) -> void:
	_clear_crew()
	_heat_goal = 0.0
	_shot = Shot.LOT
	_speed = 4.0
	var here := street.frame_of(space)
	_goal = View.new()
	_goal.focus = here.origin
	_goal.yaw = here.basis.get_euler().y
	_goal.back = lerpf(6.2, 3.9, closeness)
	_goal.up = lerpf(2.5, 1.7, closeness)
	_goal.side = -0.5
	_goal.aim = 1.25
	_goal.lens = 42.0


## Owner in the middle, first buyer on the right and rivals coming from the left.
func deal(space: int, people: Array[Dictionary]) -> void:
	var here := street.frame_of(space)
	var wanted: Array[int] = []
	for index: int in mini(people.size(), PEOPLE_IN_DEAL):
		var person := people[index]
		var id: int = person["id"]
		wanted.append(id)
		var spot := [Vector3(0.0, 0.1, 0.35), Vector3(1.35, 0.1, 0.75), Vector3(-1.35, 0.1, 0.85)][index] as Vector3
		if not _actors.has(id):
			var actor := Figure.create(person["look"], person["color"], 320)
			actor.scale = Vector3.ONE * 1.5
			_crew.add_child(actor)
			_actors[id] = actor
			actor.position = here * (spot + Vector3(-2.4 if index == 2 else 0.0, 0, 0.6))
			actor.create_tween().tween_property(actor, "position", here * spot, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			var gaze: Vector3 = here.basis * [Vector3(0.1, 0, 1), Vector3(-0.8, 0, 0.7), Vector3(0.8, 0, 0.7)][index]
			actor.snap_to(gaze)
	for id: int in _actors.keys():
		if id not in wanted:
			_actors[id].queue_free()
			_actors.erase(id)
	street.visible = true
	_shot = Shot.DEAL
	_speed = 6.5
	_heat_goal = 1.0
	_goal = View.new()
	_goal.focus = here.origin
	_goal.yaw = here.basis.get_euler().y
	_goal.back = 4.4
	_goal.up = 0.95
	_goal.side = 0.3
	_goal.aim = 1.5
	_goal.lens = 54.0


func actor_react(player: int, feeling: Acting.Feeling) -> void:
	if _actors.has(player):
		_actors[player].react(feeling)
	else:
		street.react(player, feeling)


## The whole city, for what concerns everybody.
func wide() -> void:
	_clear_crew()
	_heat_goal = 0.0
	_shot = Shot.WIDE
	_speed = 2.0
	_goal = View.new()
	_goal.yaw = 0.25
	_goal.back = 25.0
	_goal.up = 17.0
	_goal.aim = 0.0
	_goal.ahead = 3.0
	_goal.lens = 46.0


## One blow of the camera: leans, widens and settles.
func punch(strength := 1.0) -> void:
	if not Preferences.calm:
		_kick = strength


func set_weather(code: String) -> void:
	_weather = code
	_rain.emitting = code in ["rain", "storm"] and not Preferences.calm


func _clear_crew() -> void:
	for actor: Figure in _actors.values():
		actor.queue_free()
	_actors.clear()


func _aim_at_person() -> void:
	var here := street.person_at(_followed)
	var space := street.space_of(_followed)
	var yaw := street.frame_of(space).basis.get_euler().y
	if street.is_walking(_followed):
		yaw = _yaw_near(here)
	_goal = View.new()
	_goal.focus = here
	_goal.yaw = yaw
	_goal.back = 6.4 if street.is_walking(_followed) else 5.7
	_goal.up = 2.35
	_goal.side = -0.7
	_goal.aim = 1.35
	_goal.ahead = 1.8
	_goal.lens = 47.0


## Turns with the loop, a little before the corner.
func _yaw_near(at: Vector3) -> float:
	var half := street.circuit.half()
	var out := Vector2(at.x / half.x, at.z / half.y)
	var corner := 0.84
	if absf(out.x) > corner and absf(out.y) > corner:
		return atan2(-signf(out.x), -signf(out.y))
	if absf(out.y) >= absf(out.x):
		return 0.0 if out.y < 0.0 else PI
	return -PI / 2.0 if out.x > 0.0 else PI / 2.0


func _run_tour(delta: float) -> void:
	_tour_left -= delta
	if _tour_left <= 0.0:
		_tour_left = TOUR_SECONDS
		var stops := _districts.keys()
		_tour_stop = stops[(stops.find(_tour_stop) + 1) % stops.size()]
		_set_tour_view(0.0)
		_jump()
	_set_tour_view(0.0 if Preferences.calm else 1.0 - _tour_left / TOUR_SECONDS)
	_speed = 8.0


func _set_tour_view(share: float) -> void:
	var here := street.circuit.place(_tour_stop) if street.circuit != null else Circuit.new(13, 9).place(_tour_stop)
	_goal = View.new()
	_goal.focus = here.origin
	_goal.yaw = here.basis.get_euler().y + lerpf(0.16, -0.16, share)
	_goal.side = lerpf(-3.0, 3.0, share)
	_goal.back = 7.4
	_goal.up = 2.1
	_goal.aim = 3.0
	_goal.ahead = 4.0
	_goal.lens = 52.0


func _jump() -> void:
	if _shot == Shot.FOLLOW:
		_aim_at_person()
	_blend(1.0)


func _blend(share: float) -> void:
	_view.focus = _view.focus.lerp(_goal.focus, share)
	_view.yaw = lerp_angle(_view.yaw, _goal.yaw, share)
	for field: StringName in [&"side", &"up", &"back", &"aim", &"ahead", &"lens", &"roll"]:
		_view.set(field, lerpf(_view.get(field), _goal.get(field), share))


func _place_camera() -> void:
	var turn := Basis(Vector3.UP, _view.yaw)
	var blow := _kick * _kick
	var breath := Vector3.ZERO if Preferences.calm else Vector3(sin(_time * 0.5) * 0.06, sin(_time * 0.37) * 0.04, 0)
	camera.position = _view.focus + turn * (Vector3(_view.side, _view.up, _view.back * (1.0 - 0.24 * blow)) + breath)
	camera.look_at(_view.focus + turn * Vector3(_view.side * 0.35, _view.aim, -_view.ahead))
	camera.rotate_object_local(Vector3.BACK, _view.roll - 0.09 * blow * cos(_kick * 9.0))
	camera.fov = _view.lens + 9.0 * blow


func _paint_light() -> void:
	var at := _hour * _hours.size()
	var from := int(at) % _hours.size()
	# Rests in each light and changes quickly between them.
	var now := _hours[from].toward(_hours[(from + 1) % _hours.size()], smoothstep(0.6, 1.0, at - floorf(at)))
	if _weather in ["rain", "storm", "blackout"]:
		now = now.toward(Hour.new("3b4566", "66718f", "98a2b8", "c9d2de", "2c3350", "c9d2e4", 0.3, "656e96", 0.35 if _weather != "blackout" else 0.0, 0.5), 0.75)
	now = now.toward(_hot, _heat)
	_heavens.paint(now.top, now.middle, now.low, now.disc, now.cloud, now.height)
	# The light always comes over the left shoulder of whoever watches, so no place is dull.
	_sun.rotation = Vector3(-0.72, _view.yaw - 0.62, 0.0)
	_sun.light_color = now.sun
	_sun.light_energy = now.energy
	_environment.fog_light_color = now.middle.lerp(now.low, 0.4)
	var misty := _weather == "fog" or _in_the_mist()
	_environment.fog_depth_begin = lerpf(_environment.fog_depth_begin, 6.0 if misty else 24.0, 0.03)
	_environment.fog_depth_end = lerpf(_environment.fog_depth_end, 30.0 if misty else 78.0, 0.03)
	RenderingServer.global_shader_parameter_set(&"shade_color", now.shade)
	RenderingServer.global_shader_parameter_set(&"sky_color", now.middle)
	RenderingServer.global_shader_parameter_set(&"night", now.night)
	_rain.global_position = camera.global_position + Vector3(0, 5, 0) - camera.global_basis.z * 5.0


## Paranapiacaba is never without some.
func _in_the_mist() -> bool:
	for space: int in _districts:
		if _districts[space] == "paranapiacaba":
			var center := Circuit.new(13, 9).place(space).origin if street.circuit == null else street.frame_of(space).origin
			return _view.focus.distance_to(center) < 7.0
	return false


# --- City ---

func _raise_city(circuit: Circuit, districts: Dictionary[int, String]) -> void:
	var signature := "%dx%d%s" % [circuit.columns, circuit.rows, districts]
	if signature == _signature:
		return
	_signature = signature
	_districts = districts
	for child: Node in _city.get_children():
		child.queue_free()
	_city.add_child(_draw_ground(circuit).node())
	for space: int in districts:
		_add(Scenery.district(districts[space], space + 11, circuit.place(space)))
	_fill_gaps(circuit, districts)
	_add(Scenery.park(circuit.half()))
	_city.add_child(_draw_horizon().node())
	var traffic := Traffic.new()
	_city.add_child(traffic)
	traffic.build(circuit, -(circuit.half().y + RAIL_Z))


func _add(builder: Builder) -> void:
	for part: MeshInstance3D in builder.nodes():
		_city.add_child(part)


## Ordinary blocks past the ends of each side, so no corner looks at the void.
func _fill_gaps(circuit: Circuit, districts: Dictionary[int, String]) -> void:
	for side: int in 4:
		var spaces := districts.keys().filter(func(space: int) -> bool: return circuit.side(space) == side)
		if spaces.is_empty():
			continue
		spaces.sort()
		var step := DISTRICT_WIDTH * Circuit.TILE
		var first := circuit.place(spaces[0])
		var last := circuit.place(spaces[-1])
		_add(Scenery.district("", side * 31 + 1, first.translated_local(Vector3(-step, 0, 0))))
		_add(Scenery.district("", side * 31 + 2, last.translated_local(Vector3(step, 0, 0))))


func _draw_ground(circuit: Circuit) -> MeshKit:
	var kit := MeshKit.new()
	var half := circuit.half()
	var slab := func(inset: float, top: float, color: Color) -> void:
		kit.box(Vector3(0, top - 0.3, 0), Vector3((half.x - inset) * 2.0, 0.3, (half.y - inset) * 2.0), color)
	kit.box(Vector3(0, -0.6, 0), Vector3(220, 0.4, 220), Color("a9b98f"))
	slab.call(-2.6, -0.05, Color("cfc6b2"))
	slab.call(1.24, -0.02, Palette.SLATE)
	slab.call(2.95, 0.05, Color("d8cdb5"))
	slab.call(3.6, 0.07, Color("86b56c"))
	var length := circuit.length(2.1)
	for index: int in int(length / 1.6):
		var here := circuit.along(index * 1.6, 2.1)
		var ahead := circuit.along(index * 1.6 + 0.1, 2.1)
		kit.frame = Transform3D(Basis.looking_at(ahead - here, Vector3.UP), here)
		kit.box(Vector3(0, -0.02, 0), Vector3(0.07, 0.012, 0.75), Palette.PAPER)
	kit.frame = Transform3D.IDENTITY
	kit.box(Vector3(0, -0.18, -(half.y + RAIL_Z)), Vector3(110, 0.16, 1.6), Color("8a7a68"))
	for rail: float in [-0.4, 0.4]:
		kit.box(Vector3(0, -0.02, -(half.y + RAIL_Z) + rail), Vector3(110, 0.05, 0.07), Palette.SLATE)
	return kit


## Flat silhouettes far away. Their only job is to close the horizon.
func _draw_horizon() -> MeshKit:
	var kit := MeshKit.new()
	var random := RandomNumberGenerator.new()
	random.seed = 1553
	for index: int in 120:
		var angle := TAU * index / 120.0 + random.randf_range(-0.02, 0.02)
		var reach := random.randf_range(44.0, 60.0)
		kit.frame = Transform3D(Basis(Vector3.UP, -angle), Vector3(cos(angle) * reach, 0, sin(angle) * reach * 0.86))
		kit.box(Vector3.ZERO, Vector3(random.randf_range(2.0, 4.2), random.randf_range(4.0, 15.0), 3.0), Color("6b86a8").lerp(Color("8b8fc0"), random.randf()))
	return kit
