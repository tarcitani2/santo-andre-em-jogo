class_name Blur
extends ColorRect
## Puts out of focus everything drawn before it.


static func create(darkness := 0.0, strength := 2.6) -> Blur:
	var blur := Blur.new()
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/blur.gdshader")
	paint.set_shader_parameter(&"darkness", darkness)
	paint.set_shader_parameter(&"strength", strength)
	blur.material = paint
	blur.set_anchors_preset(PRESET_FULL_RECT)
	return blur
