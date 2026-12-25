class_name Table
extends Node3D
## The only 3D of the game: the board on a wooden table, seen from one side. Purely visual:
## it never delays or changes a result.

signal stepped

const STEP_SECONDS := 0.26
const HURRY_AFTER := 8
## Units of the face that make one unit of the world.
const PRINT := 100.0
const PITCH := 1.06
const LENS := 26.0
## How far the frame goes beyond the printed face, and how thick the board is.
const RIM := 0.2
const THICK := 0.22
const FRAME := Color("3f5568")
## Part of the middle kept for the news, in shares of its half: under the decks and above the
## heads of whoever stands on the lowest row.
const NEWS_FROM := 0.07
const NEWS_TO := 0.64

var circuit: Circuit
var face := BoardFace.new()

## Where the news go, in pixels of the viewport, with the camera at rest.
var news_area := Rect2()

var _paint := SubViewport.new()
var _camera := Camera3D.new()
var _wood := ShaderMaterial.new()
var _built: Node3D
var _marker: Node3D
var _pawns: Dictionary[int, Pawn] = {}
var _spots: Dictionary[int, int] = {}
var _walks: Dictionary[int, Tween] = {}
var _arrivals: Dictionary[int, int] = {}
var _works: Array[Node3D] = []
var _seen: Array[String] = []
var _property_spaces: Array = []
## Where the camera rests, and how it looks at one space when something asks.
var _rest_at := Vector3.ZERO
var _rest_distance := 20.0
var _lean_space := MatchData.NOBODY
var _lean := 0.0
var _at := Vector3.ZERO
var _distance := 20.0
var _kick := 0.0
var _time := 0.0


func _ready() -> void:
	_paint.disable_3d = true
	_paint.size_2d_override_stretch = true
	_paint.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_paint.add_child(face)
	add_child(_paint)
	_camera.fov = LENS
	add_child(_camera)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, -0.55, 0.0)
	sun.light_energy = 0.8
	sun.light_color = Color("fff1d2")
	add_child(sun)
	var air := WorldEnvironment.new()
	air.environment = Environment.new()
	air.environment.background_mode = Environment.BG_COLOR
	air.environment.background_color = Color("6b4020")
	add_child(air)
	_wood.shader = preload("res://shaders/wood.gdshader")
	add_child(_lay_wood())


func _process(delta: float) -> void:
	_time += delta
	_kick = move_toward(_kick, 0.0, delta * 3.2)
	var goal_at := _rest_at
	var goal_distance := _rest_distance
	if _lean_space != MatchData.NOBODY and circuit != null and not Preferences.calm:
		goal_at = _rest_at.lerp(world_of(_lean_space), 0.05 * _lean)
		goal_distance = _rest_distance * (1.0 - 0.02 * _lean)
	var share := 1.0 - exp(-4.0 * delta)
	_at = _at.lerp(goal_at, share)
	_distance = lerpf(_distance, goal_distance, share)
	_place_camera(_at, _distance)
	var blow := _kick * _kick
	_camera.h_offset = blow * 0.18 * sin(_kick * 40.0)
	_camera.v_offset = blow * 0.12 * cos(_kick * 33.0)
	if _marker != null and _marker.visible:
		_marker.position.y = 0.06 + 0.05 * sin(_time * 5.0)


func build(data: MatchData) -> void:
	if _built != null:
		_built.queue_free()
	_pawns.clear()
	_spots.clear()
	_walks.clear()
	_arrivals.clear()
	_works.clear()
	_seen.clear()
	_lean_space = MatchData.NOBODY
	_property_spaces = data.property_spaces
	face.start(data)
	circuit = face.circuit
	_built = Node3D.new()
	add_child(_built)
	_draw_slab()
	_draw_props()
	for property: int in data.property_count():
		var works := Node3D.new()
		works.position = world_of(data.space_of(property)) + Vector3(0, 0, -0.29)
		_built.add_child(works)
		_works.append(works)
		_seen.append("")
	_marker = _draw_marker()
	for player: Dictionary in data.view["players"]:
		var id: int = player["id"]
		var pawn := Pawn.create(data.character(id))
		_built.add_child(pawn)
		_pawns[id] = pawn
		_put(id, player["position"])
	refresh(data, MatchData.NOBODY)
	_repaint()


func refresh(data: MatchData, focus: int) -> void:
	if circuit == null:
		return
	if face.refresh(data, focus):
		_repaint()
	for property: int in _works.size():
		var key := "%d %d" % [data.owner_of(property), data.level(property)]
		if _seen[property] != key:
			var first := _seen[property].is_empty()
			_seen[property] = key
			_build_works(property, data, not first)
	for player: Dictionary in data.view["players"]:
		var id: int = player["id"]
		var pawn := _pawns[id]
		pawn.visible = not player["bankrupt"]
		pawn.set_turn(data.turn() == id)
		if not is_walking(id) and _spots[id] != int(player["position"]):
			_put(id, player["position"])


func set_hover(space: int) -> void:
	if circuit != null and face.set_hover(space):
		_repaint()


## Goes space by space, hopping. Returns how long it takes, in seconds.
func walk(player: int, from: int, to: int, backwards := false) -> float:
	var pawn := _pawns[player]
	if _walks.has(player):
		_walks[player].kill()
	_put(player, from)
	# Bound to the pawn, so leaving the match in the middle of a walk ends both.
	var tween := pawn.create_tween()
	_walks[player] = tween
	var steps := posmod(from - to if backwards else to - from, circuit.count)
	if steps == 0:
		steps = circuit.count
	var pace := STEP_SECONDS * (1.0 if steps <= HURRY_AFTER else float(HURRY_AFTER) / steps)
	var here := pawn.position
	for step: int in range(1, steps + 1):
		var space := posmod(from - step if backwards else from + step, circuit.count)
		var target := _spot(player, space)
		tween.tween_method(_hop.bind(pawn, here, target), 0.0, 1.0, pace)
		tween.tween_callback(stepped.emit)
		here = target
	_spots[player] = to
	_arrivals[player] = Time.get_ticks_msec() + int(steps * pace * 1000.0)
	return steps * pace


## People talk about a place only after getting there.
func seconds_until_arrival() -> float:
	var latest := 0
	for moment: int in _arrivals.values():
		latest = maxi(latest, moment)
	return maxf(0.0, (latest - Time.get_ticks_msec()) / 1000.0)


func is_walking(player: int) -> bool:
	return _walks.has(player) and _walks[player].is_running()


## A little jump for whoever is being talked about.
func cheer(player: int) -> void:
	if not _pawns.has(player) or is_walking(player) or Preferences.calm:
		return
	var pawn := _pawns[player]
	var from := pawn.position
	from.y = 0.0
	var tween := pawn.create_tween()
	for jump: int in 2:
		tween.tween_method(_hop.bind(pawn, from, from), 0.0, 1.0, 0.24)


## The camera leans toward one space, or back to the whole table with NOBODY. `closeness` goes
## from 0 to 1.
func lean_to(space: int, closeness: float) -> void:
	_lean_space = space
	_lean = closeness


## Frames the space under dispute, or nothing.
func mark(space: int) -> void:
	if _marker == null:
		return
	_marker.visible = space != MatchData.NOBODY
	if _marker.visible:
		_marker.position = world_of(space)


func punch(strength := 1.0) -> void:
	if not Preferences.calm:
		_kick = strength


## Makes the whole board fill `area`, in pixels of the viewport this node is in.
func fit(area: Rect2) -> void:
	if circuit == null or area.size.x < 10.0 or area.size.y < 10.0:
		return
	var half := face.area() / PRINT / 2.0 + Vector2.ONE * (RIM + 0.04)
	var corners: Array[Vector3] = [
		Vector3(-half.x, 0, -half.y), Vector3(half.x, 0, -half.y), Vector3(half.x, -THICK, half.y), Vector3(-half.x, -THICK, half.y)]
	var target := Vector3.ZERO
	var distance := 24.0
	for attempt: int in 8:
		_place_camera(target, distance)
		var bounds := Rect2(_camera.unproject_position(corners[0]), Vector2.ZERO)
		for corner: Vector3 in corners:
			bounds = bounds.expand(_camera.unproject_position(corner))
		target += _ground(bounds.get_center()) - _ground(area.get_center())
		distance *= maxf(bounds.size.x / area.size.x, bounds.size.y / area.size.y)
	_rest_at = target
	_rest_distance = distance
	_at = target
	_distance = distance
	_place_camera(target, distance)
	var inner := face.middle().size / PRINT / 2.0
	news_area = Rect2(_camera.unproject_position(Vector3(-inner.x, 0, inner.y * NEWS_FROM)), Vector2.ZERO)
	news_area = news_area.expand(_camera.unproject_position(Vector3(inner.x, 0, inner.y * NEWS_FROM)))
	news_area.end.y = _camera.unproject_position(Vector3(0, 0, inner.y * NEWS_TO)).y
	# The face is painted at about the pixels it takes on the screen.
	var shown := _camera.unproject_position(corners[2]).x - _camera.unproject_position(corners[3]).x
	var zoom := clampf(shown / face.area().x * 1.25, 1.0, 3.0)
	_paint.size_2d_override = Vector2i(face.area())
	_paint.size = Vector2i(face.area() * zoom)
	_repaint()


## Space under a point of the viewport, or nothing.
func space_at(point: Vector2) -> int:
	if circuit == null:
		return MatchData.NOBODY
	var hit := _ground(point)
	return face.space_at(Vector2(hit.x, hit.z) * PRINT + face.area() / 2.0)


## Middle of one space, on top of the board.
func world_of(space: int) -> Vector3:
	var at := (face.cell_rect(space).get_center() - face.area() / 2.0) / PRINT
	return Vector3(at.x, 0.0, at.y)


func _ground(point: Vector2) -> Vector3:
	var from := _camera.project_ray_origin(point)
	var along := _camera.project_ray_normal(point)
	return from - along * (from.y / along.y) if along.y < -0.001 else Vector3.ZERO


func _place_camera(at: Vector3, distance: float) -> void:
	_camera.position = at + Vector3(0, sin(PITCH), cos(PITCH)) * distance
	_camera.rotation = Vector3(-PITCH, 0, 0)
	_camera.force_update_transform()


func _repaint() -> void:
	_paint.render_target_update_mode = SubViewport.UPDATE_ONCE


func _hop(share: float, pawn: Node3D, from: Vector3, to: Vector3) -> void:
	pawn.position = from.lerp(to, share) + Vector3(0, sin(PI * share) * 0.28, 0)


func _put(player: int, space: int) -> void:
	_spots[player] = space
	_pawns[player].position = _spot(player, space)


## Up to six people share a space: two rows of three, nobody hidden.
func _spot(player: int, space: int) -> Vector3:
	return world_of(space) + Vector3((player % 3 - 1) * 0.22 + (player / 3) * 0.08, 0.0, 0.14 - (player / 3) * 0.3)


func _build_works(property: int, data: MatchData, animated: bool) -> void:
	var works := _works[property]
	for child: Node in works.get_children():
		child.queue_free()
	var holder := data.owner_of(property)
	var level := data.level(property)
	for step: int in level:
		var house := Centerpiece.house(data.player_color(holder) if holder != MatchData.NOBODY else Palette.NEUTRAL).node()
		house.position.x = (step - (level - 1) / 2.0) * 0.21
		works.add_child(house)
	if animated and level > 0:
		works.scale = Vector3(1.4, 0.1, 1.4)
		works.create_tween().tween_property(works, "scale", Vector3.ONE, 0.6).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func _draw_slab() -> void:
	var size := face.area() / PRINT
	_wood.set_shader_parameter(&"board", size / 2.0 + Vector2.ONE * RIM)
	var kit := MeshKit.new()
	kit.ink = 0.035
	kit.box(Vector3(0, -THICK, 0), Vector3(size.x + RIM * 2.0, THICK - 0.005, size.y + RIM * 2.0), FRAME)
	_built.add_child(kit.node())
	var quad := PlaneMesh.new()
	quad.size = size
	var print_ := StandardMaterial3D.new()
	print_.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	print_.albedo_texture = _paint.get_texture()
	quad.material = print_
	var top := MeshInstance3D.new()
	top.mesh = quad
	_built.add_child(top)


func _draw_props() -> void:
	var city := Centerpiece.city().node()
	city.position = Vector3(0, 0, -face.area().y / PRINT * 0.18)
	_built.add_child(city)
	for side: float in [-1.0, 1.0]:
		var is_event := side < 0.0
		var deck := Centerpiece.deck(Palette.STRIKE if is_event else StreetPlate.BLUE, "Evento" if is_event else "Sorte")
		deck.position = Vector3(3.2 * side, 0, -0.85)
		deck.rotation.y = -0.16 * side
		_built.add_child(deck)


func _draw_marker() -> Node3D:
	var kit := MeshKit.new()
	var reach := BoardFace.CELL / PRINT * 0.5
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0, 0, reach.y * side), Vector3(reach.x * 2.0 + 0.09, 0.14, 0.09), Palette.CLOCK)
		kit.box(Vector3(reach.x * side, 0, 0), Vector3(0.09, 0.14, reach.y * 2.0), Palette.CLOCK)
	var marker := kit.node()
	marker.visible = false
	_built.add_child(marker)
	return marker


## The table itself. It only exists to hold the board, so it is one plane.
func _lay_wood() -> MeshInstance3D:
	var plane := PlaneMesh.new()
	plane.size = Vector2(80, 60)
	plane.material = _wood
	var wood := MeshInstance3D.new()
	wood.mesh = plane
	wood.position.y = -THICK
	return wood
