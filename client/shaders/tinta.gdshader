// Ink over the finished picture. Raw depth is linear across any flat face, so its second
// difference is zero there and jumps at every fold and silhouette. That is where the pen goes.
shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D depth_map : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec4 ink : source_color = vec4(0.078, 0.086, 0.145, 1.0);
uniform float width = 1.4;
uniform float fold = 0.0012;
uniform float far_fade = 58.0;

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0);
}

float depth_at(vec2 uv) {
	return texture(depth_map, uv).r;
}

void fragment() {
	vec2 pixel = width / VIEWPORT_SIZE;
	float here = depth_at(SCREEN_UV);
	float across = depth_at(SCREEN_UV + vec2(pixel.x, 0.0)) + depth_at(SCREEN_UV - vec2(pixel.x, 0.0)) - 2.0 * here;
	float down = depth_at(SCREEN_UV + vec2(0.0, pixel.y)) + depth_at(SCREEN_UV - vec2(0.0, pixel.y)) - 2.0 * here;
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, here * 2.0 - 1.0, 1.0);
	float distance_here = -view.z / view.w;
	float bend = max(abs(across), abs(down)) / max(here, 0.00001);
	float line = smoothstep(fold, fold * 2.2, bend);
	ALBEDO = ink.rgb;
	ALPHA = line * ink.a * (1.0 - smoothstep(far_fade * 0.45, far_fade, distance_here));
}
