class_name Stage
extends Node3D
## The world behind every screen: city, light, camera and the people on it.

enum Shot { MENU, LOBBY, MATCH }

const DAY_SECONDS := 600.0
## Without a board the civic square takes the whole centre.
const NO_BOARD := Vector2(4.4, 4.4)
const CAMERA_SPEED := 2.0
## The offers on the right are wider than the players on the left.
const HUD_SHIFT := 0.4
## Light through the day, evenly spaced: morning, noon, late afternoon, night.
const SUN_COLORS: Array[Color] = [Color("ffe9c9"), Color("fff8ec"), Color("ffc58a"), Color("9db7ff")]
const SUN_ENERGY: Array[float] = [0.52, 0.56, 0.52, 0.2]
const AMBIENT: Array[Color] = [Color("b4c8dc"), Color("bccbdb"), Color("b9aec6"), Color("6f82bd")]
const AMBIENT_ENERGY: Array[float] = [0.36, 0.36, 0.36, 0.42]
const SKY: Array[Color] = [Color("a9cbe0"), Color("93c4e4"), Color("eeb68c"), Color("1f2f61")]
const WINDOWS: Array[float] = [0.0, 0.0, 0.35, 1.5]

var _shot := Shot.MENU
var _time := 0.0
var _hour := 0.12
var _focus := Vector3.ZERO
var _closeness := 0.0
var _look_at := Vector3.ZERO
var _ring := Vector2.ZERO
var _crowd: Dictionary[int, Figure] = {}

@onready var board: BoardView = %Board
@onready var camera: Camera3D = %Camera
@onready var _town: Town = %Town
@onready var _sun: DirectionalLight3D = %Sun
@onready var _environment: Environment = (%World as WorldEnvironment).environment


func _ready() -> void:
	_fit_ring(NO_BOARD)
	_light()
	_place_camera(1.0)


func _process(delta: float) -> void:
	_time += delta
	if not Preferences.calm:
		_hour = fposmod(_hour + delta / DAY_SECONDS, 1.0)
		_light()
	_place_camera(1.0 - exp(-CAMERA_SPEED * delta))


func show_menu() -> void:
	_shot = Shot.MENU
	_clear_crowd()
	board.clear()
	_fit_ring(NO_BOARD)


## People waiting for the match stand on the pavement, in the order they arrived.
func show_lobby(data: MatchData) -> void:
	_shot = Shot.LOBBY
	board.clear()
	_fit_ring(NO_BOARD)
	var members := data.members()
	var known := _crowd.keys()
	for index: int in members.size():
		var member: Dictionary = members[index]
		var id: int = member["id"]
		known.erase(id)
		var avatar: int = member["avatar"]
		if _crowd.has(id) and _crowd[id].get_meta(&"avatar") != avatar:
			_crowd[id].queue_free()
			_crowd.erase(id)
		if not _crowd.has(id):
			var figure := Figure.create(avatar)
			figure.set_meta(&"avatar", avatar)
			add_child(figure)
			figure.scale = Vector3.ONE * 1.5
			figure.react(Figure.Pose.CHEER, 0.8)
			_crowd[id] = figure
		var spot := Vector3((index - (members.size() - 1) / 2.0) * 1.12 - 0.85, 0.0, _ring.y + 4.3 + (index % 2) * 0.45)
		_crowd[id].position = spot
		_crowd[id].mood = Figure.Pose.WAVE if member["ready"] else Figure.Pose.IDLE
	for id: int in known:
		_crowd[id].queue_free()
		_crowd.erase(id)


func show_match(data: MatchData) -> void:
	_shot = Shot.MATCH
	_clear_crowd()
	board.build(data)
	_fit_ring(board.ring())


## Where each person of the waiting room appears on the screen, just above the head.
func crowd_tips() -> Dictionary[int, Vector2]:
	var tips: Dictionary[int, Vector2] = {}
	for id: int in _crowd:
		tips[id] = camera.unproject_position(_crowd[id].position + Vector3(0, 2.05, 0))
	return tips


## Looks at one place of the board. `closeness` goes from 0 (whole board) to 1.
func look(at: Vector3, closeness: float) -> void:
	_focus = at
	_closeness = 0.0 if Preferences.calm else closeness


func _fit_ring(ring: Vector2) -> void:
	if not ring.is_equal_approx(_ring):
		_ring = ring
		_town.build(ring.x, ring.y)


func _clear_crowd() -> void:
	for figure: Figure in _crowd.values():
		figure.queue_free()
	_crowd.clear()


func _place_camera(blend: float) -> void:
	var eye := Vector3.ZERO
	var target := Vector3.ZERO
	var lens := 38.0
	match _shot:
		Shot.MENU:
			var sway := 0.0 if Preferences.calm else sin(_time * 0.09)
			eye = Vector3(-9.5 + sway * 2.5, 6.2, 15.5)
			target = Vector3(-5.2 + sway * 1.0, 1.6, -4.0)
		Shot.LOBBY:
			eye = Vector3(1.7, 1.75, _ring.y + 14.2)
			target = Vector3(1.7, 1.95, _ring.y)
		Shot.MATCH:
			var size := _ring.y / NO_BOARD.y
			var pull := lerpf(1.0, 0.62, _closeness)
			target = _focus * lerpf(0.22, 0.8, _closeness) + Vector3(HUD_SHIFT, 0, 0.35)
			eye = target + Vector3(0, 13.4, 12.3) * size * pull
	camera.position = camera.position.lerp(eye, blend)
	_look_at = _look_at.lerp(target, blend)
	camera.look_at(_look_at)
	camera.fov = lerpf(camera.fov, lens, blend)


func _light() -> void:
	var at := _hour * SUN_COLORS.size()
	var from := int(at) % SUN_COLORS.size()
	var to := (from + 1) % SUN_COLORS.size()
	# Stays most of the time in each light and changes quickly between them.
	var share := smoothstep(0.55, 1.0, at - floorf(at))
	_sun.light_color = SUN_COLORS[from].lerp(SUN_COLORS[to], share)
	_sun.light_energy = lerpf(SUN_ENERGY[from], SUN_ENERGY[to], share)
	_environment.ambient_light_color = AMBIENT[from].lerp(AMBIENT[to], share)
	_environment.ambient_light_energy = lerpf(AMBIENT_ENERGY[from], AMBIENT_ENERGY[to], share)
	var sky := SKY[from].lerp(SKY[to], share)
	_environment.background_color = sky
	_environment.fog_light_color = sky
	MeshKit.glow().emission_energy_multiplier = lerpf(WINDOWS[from], WINDOWS[to], share)
