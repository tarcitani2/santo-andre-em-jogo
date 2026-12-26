class_name Pawn
extends Node3D
## One person on the board: the character cut out in cardboard, on a disc of its colour.

const TALL := 1.0

var _figure := Sprite3D.new()


static func create(character: int) -> Pawn:
	var pawn := Pawn.new()
	var color := Cast.color(character)
	var kit := MeshKit.new()
	kit.tube(Vector3.ZERO, 0.23, 0.23, 0.03, Palette.INK, 20)
	kit.tube(Vector3(0, 0.03, 0), 0.2, 0.18, 0.06, color, 20)
	pawn.add_child(kit.node())
	pawn._stand(Cast.body(character))
	return pawn


## The one whose turn it is stands taller.
func set_turn(is_turn: bool) -> void:
	scale = Vector3.ONE * (1.3 if is_turn else 1.0)
	_figure.render_priority = 2 if is_turn else 1


## In the dark the cardboard gets dark too. While it is filmed from the ground, what stands in front
## of somebody hides them.
func film(night: float, is_filmed: bool) -> void:
	_figure.modulate = Color.WHITE.lerp(Color(0.36, 0.38, 0.62), night)
	_figure.no_depth_test = not is_filmed


func _stand(picture: Texture2D) -> void:
	_figure.texture = picture
	_figure.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_figure.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_figure.no_depth_test = true
	# Grows from the feet, so it stands on the disc whatever the angle of the camera.
	_figure.offset = Vector2(0, picture.get_height() * 0.47)
	_figure.position.y = 0.08
	_figure.pixel_size = TALL / picture.get_height()
	add_child(_figure)
