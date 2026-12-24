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
## Kept until something changes, such as a debt.
var rest := Gesture.NONE

var _gesture := Gesture.NONE
var _gesture_left := 0.0
var _time := 0.0
var _facing := 0.0
var _body: MeshInstance3D
var _arms: Array[MeshInstance3D] = []
var _legs: Array[MeshInstance3D] = []


static func create(of: Appearance, color: Color) -> Figure:
	var figure := Figure.new()
	figure.look = of
	figure._time = randf() * 5.0
	figure._body = figure._draw_body(color).node()
	figure._body.position.y = HIP
	figure.add_child(figure._body)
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
		_gesture = rest
	rotation.y = lerp_angle(rotation.y, _facing, 1.0 - exp(-TURN_SPEED * delta))
	_apply(1.0 - exp(-BLEND_SPEED * delta))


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


## Trunk, head and everything worn on it, in one mesh. The origin is the hip.
func _draw_body(color: Color) -> MeshKit:
	var kit := MeshKit.new()
	_draw_clothes(kit, color)
	kit.tube(Vector3(0, 0.42, 0), 0.08, 0.075, 0.1, look.skin().darkened(0.18), 7)
	var head := Vector3(0, 0.72, 0)
	var half: Vector3 = [Vector3(0.23, 0.235, 0.21), Vector3(0.2, 0.27, 0.2), Vector3(0.235, 0.24, 0.21), Vector3(0.22, 0.25, 0.2), Vector3(0.25, 0.23, 0.215)][look.values["face"]]
	kit.ball(head, half, look.skin(), 10, 7)
	kit.box(head + Vector3(0, -0.05, half.z), Vector3(0.05, 0.07, 0.05), look.skin().darkened(0.14))
	for side: float in [-1.0, 1.0]:
		kit.box(head + Vector3(half.x * side, -0.03, 0), Vector3(0.05, 0.09, 0.07), look.skin())
		kit.box(head + Vector3(0.095 * side, 0.0, half.z - 0.04), Vector3(0.1, 0.1, 0.05), Palette.PAPER)
		kit.box(head + Vector3(0.08 * side, 0.015, half.z - 0.01), Vector3(0.045, 0.062, 0.03), Palette.INK)
		kit.box(head + Vector3(0.095 * side, 0.115, half.z - 0.035), Vector3(0.12, 0.03, 0.05), look.hair_color().darkened(0.25))
	_draw_beard(kit, head, half.z)
	_draw_hair(kit, head)
	_draw_extra(kit, head, half.z, color)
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


func _draw_beard(kit: MeshKit, head: Vector3, front: float) -> void:
	var hair := look.hair_color()
	match look.beard():
		Appearance.Beard.MOUSTACHE:
			kit.box(head + Vector3(0, -0.095, front - 0.02), Vector3(0.17, 0.04, 0.06), hair)
		Appearance.Beard.GOATEE:
			kit.box(head + Vector3(0, -0.27, front - 0.07), Vector3(0.12, 0.13, 0.09), hair)
		Appearance.Beard.FULL:
			kit.box(head + Vector3(0, -0.29, front - 0.13), Vector3(0.28, 0.18, 0.18), hair, Vector2(1.3, 1.0))
			kit.box(head + Vector3(0, -0.095, front - 0.02), Vector3(0.18, 0.035, 0.05), hair)
		Appearance.Beard.SIDEBURNS:
			for side: float in [-1.0, 1.0]:
				kit.box(head + Vector3(0.19 * side, -0.14, 0.07), Vector3(0.05, 0.17, 0.08), hair)


func _draw_hair(kit: MeshKit, head: Vector3) -> void:
	var hair := look.hair_color()
	var cap := func() -> void: kit.ball(head + Vector3(0, 0.035, -0.03), Vector3(0.245, 0.235, 0.225), hair, 10, 6, 3)
	match look.hair():
		Appearance.Hair.SHORT:
			cap.call()
		Appearance.Hair.QUIFF:
			cap.call()
			kit.box(head + Vector3(0, 0.15, 0.11), Vector3(0.3, 0.17, 0.16), hair, Vector2(0.7, 0.6))
		Appearance.Hair.AFRO:
			kit.ball(head + Vector3(0, 0.13, -0.06), Vector3(0.37, 0.32, 0.31), hair, 10, 7, 1)
		Appearance.Hair.CURLY:
			cap.call()
			for step: int in 7:
				var angle := PI * step / 6.0
				kit.ball(head + Vector3(cos(angle) * 0.25, 0.04 + sin(angle) * 0.17, -0.07), Vector3.ONE * 0.105, hair, 6, 4)
		Appearance.Hair.LONG:
			cap.call()
			kit.box(head + Vector3(0, -0.4, -0.13), Vector3(0.44, 0.5, 0.13), hair, Vector2(0.95, 1.2))
		Appearance.Hair.BUN:
			cap.call()
			kit.ball(head + Vector3(0, 0.31, -0.06), Vector3.ONE * 0.125, hair, 7, 5)
		Appearance.Hair.BRAIDS:
			cap.call()
			for side: float in [-1.0, 1.0]:
				for step: int in 4:
					kit.ball(head + Vector3(0.25 * side, -0.05 - step * 0.1, -0.03), Vector3.ONE * 0.065, hair, 5, 4)
		Appearance.Hair.MOHAWK:
			for step: int in 5:
				kit.box(head + Vector3(0, 0.15 + 0.07 * sin(step * PI / 4.0), 0.16 - step * 0.085), Vector3(0.07, 0.2, 0.09), hair, Vector2(0.4, 0.6))
		Appearance.Hair.FRINGE:
			cap.call()
			kit.box(head + Vector3(0, 0.08, 0.16), Vector3(0.38, 0.12, 0.09), hair)
			kit.box(head + Vector3(0, -0.2, -0.1), Vector3(0.47, 0.32, 0.2), hair)


func _draw_extra(kit: MeshKit, head: Vector3, front: float, color: Color) -> void:
	match look.extra():
		Appearance.Extra.GLASSES, Appearance.Extra.SHADES:
			for side: float in [-1.0, 1.0]:
				kit.box(head + Vector3(0.1 * side, -0.02, front), Vector3(0.15, 0.12, 0.025), Palette.INK)
				if look.extra() == Appearance.Extra.GLASSES:
					kit.box(head + Vector3(0.1 * side, 0.0, front + 0.012), Vector3(0.11, 0.08, 0.02), Palette.PAPER)
					kit.box(head + Vector3(0.09 * side, 0.015, front + 0.024), Vector3(0.04, 0.05, 0.015), Palette.INK)
		Appearance.Extra.CAP:
			kit.ball(head + Vector3(0, 0.055, -0.02), Vector3(0.255, 0.23, 0.245), color, 10, 6, 3)
			kit.box(head + Vector3(0, 0.12, 0.24), Vector3(0.3, 0.035, 0.18), color.darkened(0.25))
		Appearance.Extra.STRAW_HAT:
			kit.tube(head + Vector3(0, 0.14, 0), 0.4, 0.38, 0.035, Color("ecc873"), 12)
			kit.tube(head + Vector3(0, 0.16, 0), 0.24, 0.19, 0.18, Color("ecc873"), 12)
			kit.tube(head + Vector3(0, 0.165, 0), 0.247, 0.238, 0.05, color, 12)
		Appearance.Extra.HELMET:
			kit.ball(head + Vector3(0, 0.075, 0), Vector3(0.275, 0.25, 0.27), Palette.CLOCK, 10, 6, 3)
			kit.tube(head + Vector3(0, 0.115, 0.02), 0.32, 0.3, 0.03, Palette.CLOCK.darkened(0.12), 11)
		Appearance.Extra.HOOPS:
			for side: float in [-1.0, 1.0]:
				kit.tube(head + Vector3(0.265 * side, -0.16, 0), 0.05, 0.05, 0.03, Palette.CLOCK, 8)
		Appearance.Extra.HEADPHONES:
			for side: float in [-1.0, 1.0]:
				kit.box(head + Vector3(0.255 * side, -0.09, 0), Vector3(0.08, 0.19, 0.16), color)
				kit.box(head + Vector3(0.22 * side, 0.1, 0), Vector3(0.05, 0.16, 0.06), Palette.INK)
			kit.box(head + Vector3(0, 0.245, 0), Vector3(0.46, 0.05, 0.07), color)
		Appearance.Extra.BERET:
			kit.tube(head + Vector3(0.03, 0.17, -0.01), 0.27, 0.33, 0.07, color, 11)
			kit.tube(head + Vector3(0.03, 0.24, -0.01), 0.33, 0.1, 0.07, color, 11)
