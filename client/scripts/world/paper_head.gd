class_name PaperHead
extends MeshInstance3D
## The head of a figure is the same drawing of the portraits, cut out and stuck on the body.
## It is painted again only when the face changes.

## Drawing units that fit in the sheet: the largest hat and the longest hair.
const REACH := 540.0
const SIDE := 1.34
const PAINT: Shader = preload("res://shaders/rosto.gdshader")

## What the face does when nothing happens.
var resting := Mood.of({&"smile": 0.3})

var _bust: Bust
var _sheet := Control.new()
var _paper := SubViewport.new()
var _material := ShaderMaterial.new()
var _feeling := Acting.Feeling.JOY
var _acting := -1.0
var _next_blink := 1.0
var _is_blinking := false


## `detail` is the side of the drawing in pixels.
static func create(look: Appearance, color: Color, detail: int) -> PaperHead:
	var head := PaperHead.new()
	head._bust = Bust.create(look, color)
	head._paper.size = Vector2i(detail, detail)
	head._paper.transparent_bg = true
	head._paper.disable_3d = true
	head._sheet.size = Vector2(detail, detail)
	head._sheet.draw.connect(head._paint)
	head._paper.add_child(head._sheet)
	head.add_child(head._paper)
	var quad := QuadMesh.new()
	quad.size = Vector2(SIDE, SIDE)
	head._material.shader = PAINT
	quad.material = head._material
	head.mesh = quad
	return head


func _ready() -> void:
	_material.set_shader_parameter(&"drawing", _paper.get_texture())
	_next_blink = randf_range(0.5, 4.0)
	_repaint()


func act(feeling: Acting.Feeling) -> void:
	_feeling = feeling
	_acting = 0.0


## The drawing looks to the left, so it turns over for whoever goes to the right.
func look_right(is_right: bool) -> void:
	_material.set_shader_parameter(&"mirror", 1.0 if is_right else 0.0)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	if _acting >= 0.0:
		_acting += delta
		if _acting > Acting.SECONDS:
			_acting = -1.0
		_repaint()
		return
	_next_blink -= delta
	if _next_blink <= 0.0:
		_is_blinking = not _is_blinking
		_next_blink = 0.12 if _is_blinking else randf_range(1.5, 4.5)
		_repaint()


func _repaint() -> void:
	_sheet.queue_redraw()
	_paper.render_target_update_mode = SubViewport.UPDATE_ONCE


func _paint() -> void:
	var temper := _bust.look.temper()
	if _acting >= 0.0:
		_bust.face = Acting.still(temper, _feeling) if Preferences.calm else Acting.perform(temper, _feeling, _acting)
		_bust.time = _acting
	else:
		_bust.face = resting.toward(Mood.of({&"eyes": 0.05, &"smile": resting.smile}), 1.0) if _is_blinking else resting
	var scale_to_fit := _sheet.size.x / REACH
	_bust.draw_head(_sheet, _sheet.size / 2.0, scale_to_fit, 12.0)
