class_name GildedText
extends Control
## One line of large letters going from cream to gold, with a thick line of ink. It shrinks to fit
## the width.

const DEFAULT_UPPER := Color(1.0, 0.965, 0.894, 1.0)
const DEFAULT_LOWER := Color(0.957, 0.66, 0.11, 1.0)

var text := "":
	set(value):
		if text != value:
			text = value
			queue_redraw()
			_gold.queue_redraw()
var letters := 30

var _gold := Control.new()
var _upper := DEFAULT_UPPER
var _lower := DEFAULT_LOWER


static func create(letters_: int) -> GildedText:
	var line := GildedText.new()
	line.letters = letters_
	line.custom_minimum_size.y = letters_ * 1.25
	return line


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_gold.mouse_filter = MOUSE_FILTER_IGNORE
	_gold.set_anchors_preset(PRESET_FULL_RECT)
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/gilded.gdshader")
	_gold.material = paint
	_gold.draw.connect(func() -> void:
		var fitted := _fitted()
		_gold.draw_string(Kit.UPRIGHT, _base(fitted), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fitted))
	add_child(_gold)


func set_tint(upper: Color, lower: Color) -> void:
	if _upper.is_equal_approx(upper) and _lower.is_equal_approx(lower):
		return
	_upper = upper
	_lower = lower
	var paint := _gold.material as ShaderMaterial
	paint.set_shader_parameter(&"upper", _upper)
	paint.set_shader_parameter(&"lower", _lower)
	_gold.queue_redraw()


func _fitted() -> int:
	return Kit.fit(Kit.UPRIGHT, text, letters, size.x - 8.0)


func _base(fitted: int) -> Vector2:
	return Vector2(3.0, size.y / 2.0 + fitted * 0.36)


func _draw() -> void:
	var fitted := _fitted()
	var base := _base(fitted)
	var paint := _gold.material as ShaderMaterial
	paint.set_shader_parameter(&"from_y", base.y - fitted * 0.62)
	paint.set_shader_parameter(&"to_y", base.y - fitted * 0.1)
	for step: Vector2 in [Vector2(2, 2.5), Vector2.ZERO]:
		draw_string_outline(Kit.UPRIGHT, base + step, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fitted, maxi(6, fitted / 4), Palette.INK)
