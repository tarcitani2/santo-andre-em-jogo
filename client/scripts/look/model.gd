class_name Model
extends Control
## A character alive on the screen: it breathes and acts when asked, over a burst of the colour
## of the person. Used wherever somebody is the subject of the screen.

signal acted

## Who is on stage, or -1 for nobody.
var character := -1:
	set(value):
		character = value
		queue_redraw()
## Draws the burst behind the character.
var has_burst := true
## Shows the whole person standing, and the face only while it acts.
var stands := false
## Off the stage for a moment, while somebody else plays the same person in front.
var is_away := false
## Share of the height that the character takes.
var fill := 1.0

var _time := randf() * 6.0
var _feeling := Acting.Feeling.JOY
var _acting := -1.0
## Kept here, because a drawing keeps no hold on its texture.
var _picture: Texture2D


func _init() -> void:
	clip_contents = true
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func act(feeling: Acting.Feeling) -> void:
	_feeling = feeling
	_acting = 0.0


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_time += delta
	if _acting >= 0.0:
		_acting += delta
		if _acting > Acting.SECONDS:
			_acting = -1.0
			acted.emit()
	queue_redraw()


func _draw() -> void:
	var area := Rect2(Vector2.ZERO, size)
	if size.y < 1.0:
		return
	if has_burst:
		Cutout.burst(self, area, Cast.color(character), 0.0 if Preferences.calm else _time * 0.02)
	if not Cast.is_valid(character) or is_away:
		return
	var temper := Cast.temper(character)
	var is_acting := _acting >= 0.0
	var pose := Acting.pose(temper, _feeling, _acting) if is_acting else Cast.CALM
	_picture = Cast.body(character, true) if stands else Cast.face(character, pose, true)
	var picture := _picture
	var room := Rect2(size.x * (1.0 - fill) / 2.0, size.y * (1.0 - fill), size.x * fill, size.y * fill)
	Cutout.draw(self, picture, Cutout.place(picture, room, false, Vector2.ZERO if stands else Cast.face_room(character, pose)), _motion(temper, is_acting))


func _motion(temper: Cast.Temper, is_acting: bool) -> Acting.Motion:
	if Preferences.calm:
		return null
	if is_acting:
		return Acting.motion(temper, _feeling, _acting)
	# Nobody stands perfectly still, but it never asks for attention.
	var rest := Acting.Motion.new()
	rest.grow = 1.0 + 0.006 * sin(_time * 1.9)
	rest.lean = 0.004 * sin(_time * 0.8)
	return rest
