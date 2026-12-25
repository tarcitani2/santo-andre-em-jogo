class_name Curtain
extends CanvasLayer
## Between two screens: a circle closes on the crest of the city, everything is black for a
## moment and the circle opens on what comes next. The change itself happens at once, under a
## picture of the old screen, so the match never waits for the animation.

const CLOSE_SECONDS := 0.52
const OPEN_SECONDS := 0.6
const HOLD_SECONDS := 0.3
## The crest arrives before the circle is gone.
const CREST_LEAD := 0.16

var crest := Crest.new()

var _before := TextureRect.new()
var _veil := ColorRect.new()
var _paint := ShaderMaterial.new()
var _tween: Tween


func _init() -> void:
	_before.set_anchors_preset(Control.PRESET_FULL_RECT)
	_before.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	# It also keeps clicks away while nobody can see what is under it.
	_before.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_before)
	_paint.shader = preload("res://shaders/iris.gdshader")
	_veil.material = _paint
	_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_veil)
	crest.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(crest)
	hide()


## Runs `swap`, which shows the next screen. `hold` is how long the crest stays alone.
func change(swap: Callable, hold := HOLD_SECONDS) -> void:
	var picture := _picture()
	swap.call()
	if picture == null:
		return
	_before.texture = picture
	_before.show()
	crest.level = 1.0
	crest.presence = 0.0
	_set_radius(_full_radius())
	show()
	_restart()
	_tween.tween_method(_set_radius, _full_radius(), 0.0, CLOSE_SECONDS).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_tween.parallel().tween_property(crest, ^"presence", 1.0, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(CLOSE_SECONDS - CREST_LEAD)
	_tween.tween_callback(_before.hide)
	_tween.tween_interval(hold)
	_open()


## Black with the crest, for the opening of the game.
func shut() -> void:
	_before.hide()
	_set_radius(0.0)
	show()


## From black to whatever is under it.
func open() -> void:
	_restart()
	_open()


func _open() -> void:
	_tween.tween_property(crest, ^"presence", 0.0, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	_tween.parallel().tween_method(_set_radius, 0.0, _full_radius(), OPEN_SECONDS).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN).set_delay(0.08)
	_tween.tween_callback(hide)


func _restart() -> void:
	if _tween != null:
		_tween.kill()
	_tween = create_tween()


## The screen as it was in the last frame. Nothing in automated runs or without a picture.
func _picture() -> Texture2D:
	if Preferences.frozen or Preferences.calm or DisplayServer.get_name() == "headless":
		return null
	var image := get_viewport().get_texture().get_image()
	return ImageTexture.create_from_image(image) if image != null else null


func _full_radius() -> float:
	return get_viewport().get_visible_rect().size.length() / 2.0 + 30.0


func _set_radius(radius: float) -> void:
	_paint.set_shader_parameter(&"area", get_viewport().get_visible_rect().size)
	_paint.set_shader_parameter(&"radius", radius)
