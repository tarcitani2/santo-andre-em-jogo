class_name Polaroid
extends Control
## Somebody of the cast as a suspect: a photo with a pin. Under the mouse it straightens, changes
## face and says its line.

signal spoke(polaroid: Polaroid)
signal fell_silent(polaroid: Polaroid)

const SIDE := Vector2(116, 138)
const PHOTO := Rect2(9, 9, 98, 96)
const POSES: Array[StringName] = [&"shock", &"laugh", &"smug", &"rage", &"cheer"]

var character := 0
var pin := Vector2(SIDE.x / 2.0, 1.0)

var _angle := 0.0
var _near := 0.0


static func create(character_: int, middle: Vector2, angle: float) -> Polaroid:
	var photo := Polaroid.new()
	photo.character = character_
	photo._angle = angle
	photo.size = SIDE
	photo.position = middle - SIDE / 2.0
	photo.pivot_offset = SIDE / 2.0
	photo.rotation = angle
	photo.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	photo.texture_repeat = TEXTURE_REPEAT_DISABLED
	Cast.prepare_face(character_, Cast.CALM)
	photo.mouse_entered.connect(photo._wake)
	photo.mouse_exited.connect(photo._rest)
	return photo


func _pose() -> StringName:
	return POSES[character % POSES.size()]


## Whether the face can be drawn without stopping the screen.
func is_ready() -> bool:
	return Cast.is_face_ready(character, Cast.CALM)


## The other face, in the background, before the mouse gets here.
func rehearse() -> void:
	Cast.prepare_face(character, _pose())


func _wake() -> void:
	z_index = 2
	MenuSounds.play(&"cursor")
	spoke.emit(self)
	queue_redraw()


func _rest() -> void:
	z_index = 0
	fell_silent.emit(self)
	queue_redraw()


func is_awake() -> bool:
	return z_index > 0


func _process(delta: float) -> void:
	var goal := 1.0 if is_awake() else 0.0
	if is_equal_approx(_near, goal):
		return
	_near = goal if Preferences.calm else move_toward(_near, goal, delta * 8.0)
	rotation = _angle * (1.0 - _near)
	scale = Vector2.ONE * (1.0 + 0.16 * _near)


func _draw() -> void:
	draw_rect(Rect2(Vector2(5, 7), SIDE), Color(Palette.INK, 0.42))
	draw_rect(Rect2(Vector2.ZERO, SIDE), Color("fffaf0"))
	draw_rect(PHOTO, Cast.color(character))
	Cutout.draw_head(self, Cast.face(character, _pose() if is_awake() else Cast.CALM), Kit.box(PHOTO), PHOTO)
	draw_rect(PHOTO, Palette.INK, false, 2.5)
	draw_rect(Rect2(Vector2.ZERO, SIDE), Palette.INK, false, 2.5)
	var title := Cast.short_title(character).to_upper()
	draw_string(Kit.UPRIGHT, Vector2(4, 127), title, HORIZONTAL_ALIGNMENT_CENTER, SIDE.x - 8.0, Kit.fit(Kit.UPRIGHT, title, 17, SIDE.x - 12.0), Palette.INK)
