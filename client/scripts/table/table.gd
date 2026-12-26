class_name Table
extends Node3D
## The only 3D of the game: the board on a wooden table, seen from one side. Purely visual:
## it never delays or changes a result.

signal stepped

const STEP_SECONDS := 0.26
const HURRY_AFTER := 8
## Units of the face that make one unit of the world.
const PRINT := 100.0
const PITCH := 1.17
## A long lens from far away: the names on the last row are almost as large as on the first one.
const LENS := 13.0
## How far the frame goes beyond the printed face, and how thick the board is.
const RIM := 0.11
const THICK := 0.22
const FRAME := Color("3f5568")
## What is beyond the table, day and night.
const ROOM := Color("6b4020")
const NIGHT := Color("0a0e26")
## The works stand over the drawing of the street, clear of its name.
const WORKS_AT := -0.14
## Width of the board for each unit of its height, as the camera sees it.
const RATIO := 1.567
## The wheel brings the camera this much closer at most, and one notch at a time.
const NEAREST := 1.6
const NOTCH := 1.1
## People side by side in one row of a space.
const SPOTS := 4
## How fast the camera follows, by itself and after the wheel or the interface moved.
const PACE := 4.0
const HURRY := 11.0
const HURRY_SECONDS := 0.6
## So little that the board never touches what is around it.
const LEAN_ASIDE := 0.012
const LEAN_IN := 0.004

var circuit: Circuit
var face := BoardFace.new()
var gifts := GiftBoxes.new()

var _paint := SubViewport.new()
var _camera := Camera3D.new()
var _wood := ShaderMaterial.new()
var _built: Node3D
var _marker: Node3D
var _pawns: Dictionary[int, Pawn] = {}
var _spots: Dictionary[int, int] = {}
var _walks: Dictionary[int, Tween] = {}
var _arrivals: Dictionary[int, int] = {}
## Who stays where they are until a walk that is still to come.
var _on_hold: Dictionary[int, bool] = {}
var _works: Array[Node3D] = []
var _seen: Array[String] = []
var _property_spaces: Array = []
## Where the camera rests, and how it looks at one space when something asks.
var _rest_at := Vector3.ZERO
var _rest_distance := 40.0
## Pixels between the lower corners of the board, seen from there.
var _shown := 0.0
## The corners of the whole board on the screen, seen from there, in pixels of the viewport.
var _outline := PackedVector2Array()
var _lean_space := MatchData.NOBODY
var _lean := 0.0
var _at := Vector3.ZERO
var _distance := 40.0
## What the person did with the wheel: how much closer, and where to look then.
var _closer := 1.0
var _aside := Vector3.ZERO
var _hurry := 0.0
var _kick := 0.0
var _time := 0.0
## Another eye over the table for a while: where it is, its lens and how much it counts.
var _film_eye := Vector3.ZERO
var _film_look := Vector3.ZERO
var _film_lens := LENS
var _film_roll := 0.0
var _film_share := 0.0
var _air := Environment.new()
var _deck_words: Array[Label3D] = []
## When a pawn on its way goes over each space, in milliseconds.
var _passing: Dictionary[int, int] = {}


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
	_air.background_mode = Environment.BG_COLOR
	_air.background_color = ROOM
	air.environment = _air
	add_child(air)
	add_child(gifts)
	_wood.shader = preload("res://shaders/wood.gdshader")
	add_child(_lay_wood())


func _process(delta: float) -> void:
	_time += delta
	_kick = move_toward(_kick, 0.0, delta * 3.2)
	_hurry = maxf(0.0, _hurry - delta)
	var goal_at := _rest_at + _aside
	var goal_distance := _rest_distance / _closer
	if _closer <= 1.0 and _lean_space != MatchData.NOBODY and circuit != null and not Preferences.calm:
		goal_at = _rest_at.lerp(world_of(_lean_space), LEAN_ASIDE * _lean)
		goal_distance = _rest_distance * (1.0 - LEAN_IN * _lean)
	var share := 1.0 - exp(-(HURRY if _hurry > 0.0 else PACE) * delta)
	_at = _at.lerp(goal_at, share)
	_distance = lerpf(_distance, goal_distance, share)
	_place_camera(_at, _distance)
	var blow := _kick * _kick
	_camera.h_offset = blow * 0.18 * sin(_kick * 40.0)
	_camera.v_offset = blow * 0.12 * cos(_kick * 33.0)
	if _marker != null and _marker.visible:
		_marker.position.y = 0.06 + 0.05 * sin(_time * 5.0)
	if _film_share > 0.0:
		# What it looks at moves along with it, so it never turns to the sky on the way.
		var eye := _camera.position.lerp(_film_eye, _film_share)
		_camera.look_at_from_position(eye, _at.lerp(_film_look, _film_share), Vector3.UP)
		_camera.rotate_object_local(Vector3.BACK, _film_roll * _film_share)
		_camera.fov = lerpf(LENS, _film_lens, _film_share)
		_camera.force_update_transform()


func build(data: MatchData) -> void:
	if _built != null:
		_built.queue_free()
	_pawns.clear()
	_spots.clear()
	_walks.clear()
	_arrivals.clear()
	_on_hold.clear()
	_works.clear()
	_seen.clear()
	_lean_space = MatchData.NOBODY
	_closer = 1.0
	_aside = Vector3.ZERO
	_property_spaces = data.property_spaces
	_deck_words.clear()
	gifts.clear()
	face.start(data)
	circuit = face.circuit
	_built = Node3D.new()
	add_child(_built)
	_draw_slab()
	_draw_props()
	for property: int in data.property_count():
		var works := Node3D.new()
		works.position = world_of(data.space_of(property)) + Vector3(0, 0, WORKS_AT)
		_built.add_child(works)
		_works.append(works)
		_seen.append("")
	_marker = _draw_marker()
	refresh(data, MatchData.NOBODY)
	_repaint()


func refresh(data: MatchData, focus: int) -> void:
	if circuit == null:
		return
	if face.refresh(data, focus):
		_repaint()
	for property: int in _works.size():
		var key := "%d %d %s" % [data.owner_of(property), data.level(property), data.title(property).get("building")]
		if _seen[property] != key:
			var first := _seen[property].is_empty()
			_seen[property] = key
			_build_works(property, data, not first)
	gifts.refresh(data, world_of)
	for player: Dictionary in data.view["players"]:
		var id: int = player["id"]
		if not _pawns.has(id):
			# At the beginning, or somebody who arrived in the middle of the match.
			_pawns[id] = Pawn.create(data.character(id))
			_built.add_child(_pawns[id])
			_put(id, player["position"])
		var pawn := _pawns[id]
		pawn.visible = not player["bankrupt"]
		pawn.set_turn(data.turn() == id)
		if not is_walking(id) and not _on_hold.has(id) and _spots[id] != int(player["position"]):
			_put(id, player["position"])


## Looks at the table from somewhere else. `share` goes from zero, as always, to one.
func film(eye: Vector3, look: Vector3, lens: float, roll: float, share: float) -> void:
	_film_eye = eye
	_film_look = look
	_film_lens = lens
	_film_roll = roll
	_film_share = share


## Turns the lights of the room off. `lamp` is the only light then: where it is and how far it goes.
func set_night(night: float, lamp := Vector4.ZERO) -> void:
	RenderingServer.global_shader_parameter_set(&"scene_night", night)
	RenderingServer.global_shader_parameter_set(&"scene_lamp", lamp)
	_air.background_color = ROOM.lerp(NIGHT, night)
	for words: Label3D in _deck_words:
		words.modulate = Palette.PAPER.lerp(Color(0.2, 0.22, 0.4), night)
	for pawn: Pawn in _pawns.values():
		pawn.film(night, _film_share > 0.0)
	for works: Node3D in _works:
		Works.stand(works, _film_share)


static func set_snow(share: float) -> void:
	RenderingServer.global_shader_parameter_set(&"scene_snow", share)


## How long until a pawn on its way goes over this space.
func seconds_until_passing(space: int) -> float:
	return maxf(0.0, (_passing.get(space, 0) - Time.get_ticks_msec()) / 1000.0)


func set_hover(space: int) -> void:
	if circuit != null and face.set_hover(space):
		_repaint()


## Goes space by space, hopping. Returns how long it takes, in seconds.
func walk(player: int, from: int, to: int, backwards := false) -> float:
	_on_hold.erase(player)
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
	_passing.clear()
	for step: int in range(1, steps + 1):
		var space := posmod(from - step if backwards else from + step, circuit.count)
		var target := _spot(player, space)
		tween.tween_method(_hop.bind(pawn, here, target), 0.0, 1.0, pace)
		tween.tween_callback(stepped.emit)
		here = target
		_passing[space] = Time.get_ticks_msec() + int(step * pace * 1000.0)
	_spots[player] = to
	_arrivals[player] = Time.get_ticks_msec() + int(steps * pace * 1000.0)
	return steps * pace


## The next refresh does not move this person: a walk is on its way.
func hold(player: int) -> void:
	_on_hold[player] = true


## People talk about a place only after getting there.
func seconds_until_arrival() -> float:
	var latest := 0
	for moment: int in _arrivals.values():
		latest = maxi(latest, moment)
	return maxf(0.0, (latest - Time.get_ticks_msec()) / 1000.0)


func is_walking(player: int) -> bool:
	return _walks.has(player) and _walks[player].is_running()


## On the way, or about to go.
func is_travelling(player: int) -> bool:
	return is_walking(player) or _on_hold.has(player)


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


## Width that the board would have inside a space of this size.
static func width_in(room: Vector2) -> float:
	return minf(room.x, room.y * RATIO)


## Brings the camera closer, or away with less than zero, keeping what is under `point` there. It
## never goes further than the whole board nor much closer than it.
func zoom(notches: float, point: Vector2) -> void:
	if circuit == null:
		return
	_aim_at_goal()
	var held := _ground(point)
	_closer = clampf(_closer * pow(NOTCH, notches), 1.0, NEAREST)
	_aim_at_goal()
	_look_aside(held - _ground(point))
	_size_paint()


## Where the whole board is on the screen when nobody brings it closer.
func outline() -> PackedVector2Array:
	return _outline


func is_zoomed() -> bool:
	return _closer > 1.001


## Moves what is seen along with the hand, only while it is closer.
func drag(from: Vector2, to: Vector2) -> void:
	if is_zoomed():
		_aim_at_goal()
		_look_aside(_ground(from) - _ground(to))


func _aim_at_goal() -> void:
	_place_camera(_rest_at + _aside, _rest_distance / _closer)


## The view never leaves the board.
func _look_aside(by: Vector3) -> void:
	var reach := face.area() / PRINT / 2.0 * (1.0 - 1.0 / _closer)
	_aside = Vector3(clampf(_aside.x + by.x, -reach.x, reach.x), 0.0, clampf(_aside.z + by.z, -reach.y, reach.y))
	_hurry = HURRY_SECONDS
	_place_camera(_at, _distance)


## Makes the whole board fill `area`, in pixels of the viewport this node is in. The camera goes
## there at once, or glides.
func fit(area: Rect2, glides := false) -> void:
	if circuit == null or area.size.x < 10.0 or area.size.y < 10.0:
		return
	var half := face.area() / PRINT / 2.0 + Vector2.ONE * (RIM + 0.04)
	var corners: Array[Vector3] = [
		Vector3(-half.x, 0, -half.y), Vector3(half.x, 0, -half.y), Vector3(half.x, -THICK, half.y), Vector3(-half.x, -THICK, half.y)]
	var target := Vector3.ZERO
	var distance := 48.0
	for attempt: int in 8:
		_place_camera(target, distance)
		var bounds := Rect2(_camera.unproject_position(corners[0]), Vector2.ZERO)
		for corner: Vector3 in corners:
			bounds = bounds.expand(_camera.unproject_position(corner))
		target += _ground(bounds.get_center()) - _ground(area.get_center())
		distance *= maxf(bounds.size.x / area.size.x, bounds.size.y / area.size.y)
	_rest_at = target
	_rest_distance = distance
	_place_camera(target, distance)
	_outline.clear()
	for corner: Vector3 in corners:
		_outline.append(_camera.unproject_position(corner))
	_shown = _outline[2].x - _outline[3].x
	_size_paint()
	if glides and not Preferences.calm:
		_hurry = HURRY_SECONDS
	else:
		_at = target + _aside
		_distance = distance / _closer
	_place_camera(_at, _distance)


## The face is painted at about the pixels it takes on the screen.
func _size_paint() -> void:
	var sharpness := clampf(_shown * _closer / face.area().x * 1.25, 1.0, 3.0)
	_paint.size_2d_override = Vector2i(face.area())
	_paint.size = Vector2i(face.area() * sharpness)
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
	_camera.fov = LENS
	_camera.force_update_transform()


func _repaint() -> void:
	_paint.render_target_update_mode = SubViewport.UPDATE_ONCE


func _hop(share: float, pawn: Node3D, from: Vector3, to: Vector3) -> void:
	pawn.position = from.lerp(to, share) + Vector3(0, sin(PI * share) * 0.28, 0)


func _put(player: int, space: int) -> void:
	_spots[player] = space
	_pawns[player].position = _spot(player, space)


## Everybody fits in the same space, in two rows and with nobody hidden.
func _spot(player: int, space: int) -> Vector3:
	var row := player / SPOTS
	return world_of(space) + Vector3((player % SPOTS - (SPOTS - 1) / 2.0) * 0.18 + row * 0.07 - 0.035, 0.0, 0.14 - row * 0.3)


func _build_works(property: int, data: MatchData, animated: bool) -> void:
	var works := _works[property]
	for child: Node in works.get_children():
		child.queue_free()
	var holder := data.owner_of(property)
	var level := data.level(property)
	if level == 0:
		return
	var color := data.player_color(holder) if holder != MatchData.NOBODY else Palette.NEUTRAL
	works.add_child(Works.build(data.title(property)["building"]["kind"], level, color))
	if animated:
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
	var print_ := ShaderMaterial.new()
	print_.shader = preload("res://shaders/print.gdshader")
	print_.set_shader_parameter(&"picture", _paint.get_texture())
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
		_deck_words.append(deck.get_child(-1) as Label3D)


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
