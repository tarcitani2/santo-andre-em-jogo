class_name Figure
extends Node3D
## The same character in three dimensions, small, on the street. Legs, trunk and gesture are
## separate, so a person can react in the middle of a walk without skating.

enum Gesture { NONE, CHEER, CLAP, SLUMP, WAVE, POINT, FACEPALM, SHRUG, STOMP }

const TROUSERS := Color("2b3050")
const TURN_SPEED := 12.0
const BLEND_SPEED := 10.0
const STEPS_PER_SECOND := 9.5
const HIP := 0.34
const HEAD_HEIGHT := 0.8
const SHOE_COLORS: Array[Color] = [Color("fff3da"), Color("4a2c20"), Color("8a5a2e"), Color("ff493b")]
## What each temper does with its body for the same feeling, in the order of Acting.Feeling.
const GESTURES: Array[Array] = [
	[Gesture.STOMP, Gesture.FACEPALM, Gesture.SHRUG, Gesture.SHRUG],
	[Gesture.CHEER, Gesture.CHEER, Gesture.CLAP, Gesture.WAVE],
	[Gesture.STOMP, Gesture.SLUMP, Gesture.CLAP, Gesture.SLUMP],
	[Gesture.POINT, Gesture.WAVE, Gesture.CLAP, Gesture.WAVE],
	[Gesture.STOMP, Gesture.FACEPALM, Gesture.POINT, Gesture.SHRUG],
]

var look: Appearance
var walking := false
## Bent under a debt or behind bars, until something changes.
var is_down := false:
	set(value):
		if value != is_down:
			is_down = value
			_head.resting = Mood.of({&"smile": -0.7, &"tilt": 0.6, &"eyes": 0.8} if value else {&"smile": 0.3})

var _gesture := Gesture.NONE
var _gesture_left := 0.0
var _time := 0.0
var _facing := 0.0
var _body: MeshInstance3D
var _head: PaperHead
var _arms: Array[MeshInstance3D] = []
var _legs: Array[MeshInstance3D] = []


## `detail` is the size of the drawing of the face, larger for whoever comes close.
static func create(of: Appearance, color: Color, detail := 192) -> Figure:
	var figure := Figure.new()
	figure.look = of
	figure._time = randf() * 5.0
	figure._body = figure._draw_body(color).node()
	figure._body.position.y = HIP
	figure.add_child(figure._body)
	figure._head = PaperHead.create(of, color, detail)
	figure._head.position.y = HEAD_HEIGHT
	figure._body.add_child(figure._head)
	var bare := of.outfit() == Appearance.Outfit.TANK
	var sleeve := of.skin() if bare else (Palette.PAPER.darkened(0.06) if of.outfit() == Appearance.Outfit.OVERALLS else color.darkened(0.12))
	var shoe := SHOE_COLORS[of.values["shoes"]]
	for side: float in [-1.0, 1.0]:
		var leg := MeshKit.new().box(Vector3(0, -HIP, 0), Vector3(0.14, HIP, 0.15), color.darkened(0.2) if of.outfit() == Appearance.Outfit.OVERALLS else TROUSERS, Vector2(1.12, 1.1))
		leg.box(Vector3(0, -HIP, 0.035), Vector3(0.16, 0.13 if of.shoes() == Appearance.Shoes.BOOTS else 0.08, 0.24), shoe)
		figure._legs.append(figure._attach(leg, figure, Vector3(0.09 * side, HIP, 0)))
		var arm := MeshKit.new().box(Vector3(0, -0.29, 0), Vector3(0.1, 0.29, 0.11), sleeve, Vector2(1.2, 1.2))
		arm.ball(Vector3(0, -0.33, 0), Vector3.ONE * 0.075, of.skin(), 6, 4)
		figure._arms.append(figure._attach(arm, figure._body, Vector3(0.24 * side, 0.4, 0)))
	return figure


func react(feeling: Acting.Feeling, seconds := 2.2) -> void:
	_head.act(feeling)
	play(GESTURES[feeling][look.temper()], seconds)


func play(gesture: Gesture, seconds: float) -> void:
	_gesture = gesture
	_gesture_left = seconds


func face(direction: Vector3) -> void:
	if direction.length_squared() > 0.001:
		_facing = atan2(direction.x, direction.z)


func snap_to(direction: Vector3) -> void:
	face(direction)
	rotation.y = _facing


func _process(delta: float) -> void:
	_time += delta
	_gesture_left -= delta
	if _gesture_left <= 0.0:
		_gesture = Gesture.SLUMP if is_down else Gesture.NONE
	rotation.y = lerp_angle(rotation.y, _facing, 1.0 - exp(-TURN_SPEED * delta))
	_apply(1.0 - exp(-BLEND_SPEED * delta))
	var camera := get_viewport().get_camera_3d()
	if camera != null:
		_head.look_right(camera.global_basis.x.dot(global_basis.z) > 0.15)


func _apply(blend: float) -> void:
	var breath := sin(_time * 2.4)
	var stride := sin(_time * STEPS_PER_SECOND) * 0.8 if walking else 0.0
	var lift := absf(cos(_time * STEPS_PER_SECOND)) * 0.06 if walking else 0.012 * breath
	var lean := 0.12 if walking else 0.0
	var turn := 0.0
	var arms: Array[Vector2] = [Vector2(-stride + 0.05 * breath, -0.12), Vector2(stride - 0.05 * breath, 0.12)]
	match _gesture:
		Gesture.CHEER:
			lift += absf(sin(_time * 7.5)) * 0.24
			arms = [Vector2(PI - 0.2, -0.4), Vector2(PI - 0.2, 0.4)]
		Gesture.CLAP:
			var gap := 0.1 + 0.26 * absf(sin(_time * 5.0))
			arms = [Vector2(-1.35, gap), Vector2(-1.35, -gap)]
			lean = -0.1
		Gesture.SLUMP:
			lean = 0.5
			lift = -0.04
			arms = [Vector2(-0.45, 0.0), Vector2(-0.45, 0.0)]
		Gesture.WAVE:
			arms[1] = Vector2(PI - 0.15, 0.35 + 0.4 * sin(_time * 8.0))
		Gesture.POINT:
			arms[1] = Vector2(-1.55, 0.1)
			lean = 0.16
			turn = 0.3
		Gesture.FACEPALM:
			arms[1] = Vector2(-2.35, -0.55)
			lean = 0.24
			turn = -0.2 + 0.1 * sin(_time * 3.0)
		Gesture.SHRUG:
			arms = [Vector2(-0.8, -0.75 - 0.1 * breath), Vector2(-0.8, 0.75 + 0.1 * breath)]
		Gesture.STOMP:
			lift += absf(sin(_time * 11.0)) * 0.1
			arms = [Vector2(-0.5, -0.5), Vector2(-0.5, 0.5)]
			lean = 0.2
			if not walking:
				stride = 0.5 * maxf(sin(_time * 11.0), 0.0)
	_body.position.y = lerpf(_body.position.y, HIP + lift, blend)
	_body.rotation.x = lerpf(_body.rotation.x, lean, blend)
	_body.rotation.y = lerpf(_body.rotation.y, turn, blend)
	for side: int in 2:
		_arms[side].rotation.x = lerpf(_arms[side].rotation.x, arms[side].x, blend)
		_arms[side].rotation.z = lerpf(_arms[side].rotation.z, arms[side].y, blend)
		_legs[side].rotation.x = lerpf(_legs[side].rotation.x, stride * (1.0 if side == 0 else -1.0), blend)
		_legs[side].position.y = lerpf(_legs[side].position.y, HIP + maxf(lift, 0.0) * 0.85, blend)


func _attach(kit: MeshKit, parent: Node3D, at: Vector3) -> MeshInstance3D:
	var part := kit.node()
	part.position = at
	parent.add_child(part)
	return part


## Trunk and neck in one mesh. The origin is the hip.
func _draw_body(color: Color) -> MeshKit:
	var kit := MeshKit.new()
	_draw_clothes(kit, color)
	kit.tube(Vector3(0, 0.42, 0), 0.08, 0.075, 0.1, look.skin().darkened(0.18), 7)
	return kit


func _draw_clothes(kit: MeshKit, color: Color) -> void:
	var trunk := Vector3(0.36, 0.45, 0.24)
	match look.outfit():
		Appearance.Outfit.JACKET:
			kit.box(Vector3.ZERO, trunk, color, Vector2(1.14, 0.95))
			kit.box(Vector3(0, 0.02, 0.11), Vector3(0.12, 0.42, 0.03), Palette.PAPER)
		Appearance.Outfit.SUIT:
			kit.box(Vector3.ZERO, trunk, color.darkened(0.45), Vector2(1.16, 0.95))
			kit.box(Vector3(0, 0.16, 0.112), Vector3(0.12, 0.28, 0.02), Palette.PAPER)
			kit.box(Vector3(0, 0.12, 0.125), Vector3(0.05, 0.3, 0.02), color)
		Appearance.Outfit.TEAM:
			kit.box(Vector3.ZERO, trunk, color, Vector2(1.14, 0.95))
			for x: float in [-0.12, 0.0, 0.12]:
				kit.box(Vector3(x, 0.01, 0.108), Vector3(0.05, 0.42, 0.02), Palette.PAPER)
		Appearance.Outfit.OVERALLS:
			kit.box(Vector3.ZERO, trunk, Palette.PAPER.darkened(0.06), Vector2(1.14, 0.95))
			kit.box(Vector3(0, -0.02, 0), Vector3(0.38, 0.27, 0.27), color, Vector2(0.9, 0.95))
			for x: float in [-0.11, 0.11]:
				kit.box(Vector3(x, 0.2, 0.105), Vector3(0.055, 0.25, 0.03), color)
		Appearance.Outfit.TANK:
			kit.box(Vector3.ZERO, Vector3(0.35, 0.36, 0.23), color, Vector2(1.1, 0.95))
			kit.box(Vector3(0, 0.36, 0), Vector3(0.38, 0.09, 0.21), look.skin(), Vector2(0.9, 0.9))
		Appearance.Outfit.HOODIE:
			kit.box(Vector3.ZERO, trunk, color, Vector2(1.16, 1.0))
			kit.tube(Vector3(0, 0.37, -0.03), 0.23, 0.17, 0.12, color.darkened(0.3), 9)
			kit.box(Vector3(0, 0.05, 0.11), Vector3(0.24, 0.13, 0.04), color.darkened(0.2))
