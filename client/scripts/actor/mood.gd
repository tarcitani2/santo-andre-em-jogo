class_name Mood
extends RefCounted
## One face. Numbers around zero are a calm face, and blending two faces blends the numbers.

## Size of the eyes: 1 is normal, 0 closed, above 2 they leave the head.
var eyes := 1.0
var pupils := 1.0
var gaze := Vector2.ZERO
## Raised (+) or lowered (-), and angry (-) or worried (+).
var brow := 0.0
var tilt := 0.0
## 0 closed, 1 wide open. `smile` bends the corners and `wide` stretches them.
var mouth := 0.0
var smile := 0.35
var wide := 1.0
## Body: positive stretches up, negative squashes.
var stretch := 0.0
var lean := 0.0
var shoulders := 0.0
## Extras of each temper, from 0 to 1.
var steam := 0.0
var tears := 0.0
var spirals := 0.0
var sweat := 0.0
var blush := 0.0
## The contract: 0 out of the picture, 1 in the hand.
var paper := 0.0
var paper_tilt := 0.0

const FIELDS: Array[StringName] = [
	&"eyes", &"pupils", &"gaze", &"brow", &"tilt", &"mouth", &"smile", &"wide", &"stretch", &"lean", &"shoulders",
	&"steam", &"tears", &"spirals", &"sweat", &"blush", &"paper", &"paper_tilt",
]


static func of(changes: Dictionary) -> Mood:
	var face := Mood.new()
	for field: StringName in changes:
		face.set(field, changes[field])
	return face


## `share` may go past 1: that is the elastic overshoot.
func toward(other: Mood, share: float) -> Mood:
	var face := Mood.new()
	for field: StringName in FIELDS:
		face.set(field, lerp(get(field), other.get(field), share))
	face.eyes = maxf(face.eyes, 0.0)
	face.mouth = maxf(face.mouth, 0.0)
	return face
