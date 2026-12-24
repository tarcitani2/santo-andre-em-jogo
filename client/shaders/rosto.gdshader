// The drawn head on the body of a figure: a paper cut-out that always turns to whoever watches.
// It keeps its own colours, like the portraits, and only cools down a little at night.
shader_type spatial;
render_mode unshaded, cull_disabled;

global uniform vec4 shade_color : source_color;
global uniform float night;
uniform sampler2D drawing : source_color, filter_linear, repeat_disable;
uniform float mirror = 0.0;
uniform float forward = 0.12;

void vertex() {
	float size = length(MODEL_MATRIX[0].xyz);
	vec3 side = normalize(vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z));
	vec3 ahead = normalize(cross(side, vec3(0.0, 1.0, 0.0)));
	mat4 turned = mat4(vec4(side * size, 0.0), vec4(0.0, size, 0.0, 0.0), vec4(ahead * size, 0.0), MODEL_MATRIX[3]);
	turned[3].xyz += ahead * forward * size;
	MODELVIEW_MATRIX = VIEW_MATRIX * turned;
	UV.x = mix(UV.x, 1.0 - UV.x, mirror);
}

void fragment() {
	vec4 paint = texture(drawing, UV);
	ALBEDO = mix(paint.rgb, paint.rgb * (shade_color.rgb + 0.35), night * 0.6);
	ALPHA = paint.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
