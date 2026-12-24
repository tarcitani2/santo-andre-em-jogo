class_name Figure
extends Node3D
## A low poly person. Poses are procedural: a few sines on arms, legs and body.

enum Pose { IDLE, WALK, CHEER, CLAP, SLUMP, WAVE }

const TROUSERS := Color("2c3446")
const SHOES := Color("151a24")
const TURN_SPEED := 12.0
const BLEND_SPEED := 9.0
const STEPS_PER_SECOND := 9.0

var mood := Pose.IDLE

var _pose := Pose.IDLE
var _pose_left := 0.0
var _time := 0.0
var _facing := 0.0
var _body: MeshInstance3D
var _arms: Array[MeshInstance3D] = []
var _legs: Array[MeshInstance3D] = []


static func create(avatar: int) -> Figure:
	var figure := Figure.new()
	var person := Cast.person(avatar)
	figure._time = avatar * 1.7
	figure._body = _draw_body(person).node()
	figure._body.position.y = 0.3
	figure.add_child(figure._body)
	for side: float in [-1.0, 1.0]:
		var leg := MeshKit.new().box(Vector3(0, -0.3, 0), Vector3(0.13, 0.3, 0.14), TROUSERS, Vector2(1.1, 1.1))
		leg.box(Vector3(0, -0.3, 0.03), Vector3(0.14, 0.07, 0.21), SHOES)
		figure._legs.append(figure._attach(leg, figure, Vector3(0.085 * side, 0.3, 0)))
		var arm := MeshKit.new().box(Vector3(0, -0.27, 0), Vector3(0.09, 0.27, 0.1), person.coat.darkened(0.12), Vector2(1.15, 1.15))
		arm.ball(Vector3(0, -0.3, 0), Vector3.ONE * 0.06, person.skin, 5, 3)
		figure._arms.append(figure._attach(arm, figure._body, Vector3(0.215 * side, 0.36, 0)))
	return figure


## Holds a pose for a while and then goes back to the current mood.
func react(pose: Pose, seconds: float) -> void:
	_pose = pose
	_pose_left = seconds


func face(direction: Vector3) -> void:
	if direction.length_squared() > 0.001:
		_facing = atan2(direction.x, direction.z)


func _process(delta: float) -> void:
	_time += delta
	_pose_left -= delta
	if _pose_left <= 0.0:
		_pose = mood
	rotation.y = lerp_angle(rotation.y, _facing, 1.0 - exp(-TURN_SPEED * delta))
	_apply(1.0 - exp(-BLEND_SPEED * delta))


func _apply(blend: float) -> void:
	var beat := _time * STEPS_PER_SECOND
	var lift := 0.012 * sin(_time * 2.4)
	var lean := 0.0
	var arms := [Vector2(0.06 * sin(_time * 2.4), -0.1), Vector2(0.06 * sin(_time * 2.4 + 1.0), 0.1)]
	var stride := 0.0
	match _pose:
		Pose.WALK:
			stride = sin(beat) * 0.75
			lift = absf(cos(beat)) * 0.05
			arms = [Vector2(-stride, -0.12), Vector2(stride, 0.12)]
			lean = 0.1
		Pose.CHEER:
			lift = absf(sin(_time * 7.0)) * 0.2
			arms = [Vector2(PI - 0.2, -0.35), Vector2(PI - 0.2, 0.35)]
		Pose.CLAP:
			var gap := 0.12 + 0.24 * absf(sin(_time * 6.0))
			arms = [Vector2(-1.35, gap), Vector2(-1.35, -gap)]
			lean = -0.08
		Pose.SLUMP:
			lean = 0.42
			lift = -0.03
			arms = [Vector2(-0.35, 0.0), Vector2(-0.35, 0.0)]
		Pose.WAVE:
			arms[1] = Vector2(PI - 0.15, 0.35 + 0.35 * sin(_time * 8.0))
	_body.position.y = lerpf(_body.position.y, 0.3 + lift, blend)
	_body.rotation.x = lerpf(_body.rotation.x, lean, blend)
	for side: int in 2:
		_arms[side].rotation.x = lerpf(_arms[side].rotation.x, arms[side].x, blend)
		_arms[side].rotation.z = lerpf(_arms[side].rotation.z, arms[side].y, blend)
		_legs[side].rotation.x = lerpf(_legs[side].rotation.x, stride * (1.0 if side == 0 else -1.0), blend)
		_legs[side].position.y = lerpf(_legs[side].position.y, 0.3 + maxf(lift, 0.0) * 0.8, blend)


func _attach(kit: MeshKit, parent: Node3D, at: Vector3) -> MeshInstance3D:
	var part := kit.node()
	part.position = at
	parent.add_child(part)
	return part


## Trunk, head and everything worn on it, in one mesh. The origin is the hip.
static func _draw_body(person: Cast.Person) -> MeshKit:
	var kit := MeshKit.new()
	kit.box(Vector3.ZERO, Vector3(0.31, 0.4, 0.21), person.coat, Vector2(1.12, 0.95))
	kit.box(Vector3(0, 0.12, 0.1), Vector3(0.05, 0.27, 0.02), person.coat.lightened(0.55))
	kit.tube(Vector3(0, 0.38, 0), 0.07, 0.07, 0.08, person.skin, 6)
	var head := Vector3(0, 0.62, 0)
	kit.ball(head, Vector3(0.19, 0.2, 0.185), person.skin, 8, 5)
	kit.ball(head + Vector3(0, -0.01, 0.19), Vector3.ONE * 0.035, person.skin.darkened(0.12), 5, 3)
	for side: float in [-1.0, 1.0]:
		# White around the pupil keeps the look alive under the shadow of a hat.
		kit.box(head + Vector3(0.078 * side, 0.0, 0.16), Vector3(0.082, 0.082, 0.03), Palette.ENAMEL)
		kit.box(head + Vector3(0.07 * side, 0.012, 0.18), Vector3(0.04, 0.052, 0.018), Palette.ASPHALT)
	if person.beard:
		kit.box(head + Vector3(0, -0.105, 0.17), Vector3(0.15, 0.04, 0.05), person.hair)
		if person.top != Cast.Top.SHORT:
			kit.box(head + Vector3(0, -0.2, 0.08), Vector3(0.2, 0.12, 0.17), person.hair, Vector2(1.3, 1.0))
	if person.glasses:
		for side: float in [-1.0, 1.0]:
			kit.box(head + Vector3(0.082 * side, -0.02, 0.175), Vector3(0.12, 0.1, 0.02), Palette.ENAMEL)
			kit.box(head + Vector3(0.082 * side, 0.0, 0.187), Vector3(0.05, 0.05, 0.012), Palette.ASPHALT)
	_draw_top(person, head, kit)
	return kit


static func _draw_top(person: Cast.Person, head: Vector3, kit: MeshKit) -> void:
	match person.top:
		Cast.Top.CAP:
			kit.ball(head + Vector3(0, 0.03, -0.01), Vector3(0.205, 0.2, 0.205), person.coat, 8, 5, 3)
			kit.box(head + Vector3(0, 0.1, 0.2), Vector3(0.25, 0.03, 0.14), person.coat.darkened(0.2))
			kit.box(head + Vector3(0, -0.08, -0.12), Vector3(0.32, 0.14, 0.12), person.hair)
		Cast.Top.AFRO:
			kit.ball(head + Vector3(0, 0.1, -0.05), Vector3(0.31, 0.27, 0.27), person.hair, 9, 6, 1)
			for side: float in [-1.0, 1.0]:
				kit.ball(head + Vector3(0.2 * side, -0.1, 0.05), Vector3.ONE * 0.035, Palette.POSTER, 5, 3)
		Cast.Top.STRAW_HAT:
			kit.tube(head + Vector3(0, 0.12, -0.01), 0.33, 0.31, 0.03, Color("e9c977"), 10)
			kit.tube(head + Vector3(0, 0.14, -0.01), 0.2, 0.16, 0.15, Color("e9c977"), 10)
			kit.tube(head + Vector3(0, 0.14, -0.01), 0.205, 0.2, 0.045, person.coat.darkened(0.2), 10)
			kit.box(head + Vector3(0, -0.1, -0.12), Vector3(0.32, 0.2, 0.12), person.hair)
		Cast.Top.BUN:
			kit.ball(head + Vector3(0, 0.04, -0.035), Vector3(0.21, 0.19, 0.2), person.hair, 8, 5, 2)
			kit.ball(head + Vector3(0, 0.25, -0.06), Vector3.ONE * 0.1, person.hair, 7, 4)
		Cast.Top.HELMET:
			kit.ball(head + Vector3(0, 0.05, 0), Vector3(0.225, 0.21, 0.225), Palette.POSTER, 8, 5, 3)
			kit.tube(head + Vector3(0, 0.1, 0.0), 0.26, 0.24, 0.025, Palette.POSTER.darkened(0.08), 9)
			kit.box(head + Vector3(0, 0.12, 0), Vector3(0.05, 0.15, 0.36), Palette.POSTER.darkened(0.1), Vector2(1.0, 0.4))
			kit.box(head + Vector3(0, -0.08, -0.12), Vector3(0.32, 0.12, 0.12), person.hair)
		Cast.Top.SHORT:
			kit.ball(head + Vector3(0, 0.03, -0.02), Vector3(0.2, 0.19, 0.195), person.hair, 8, 5, 3)
			kit.box(Vector3(0, 0.16, 0.115), Vector3(0.055, 0.2, 0.02), Palette.BRUSH, Vector2(0.6, 1.0))
