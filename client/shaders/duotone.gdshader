// A picture reprinted as a cheap comic: three inks and coarse dots.
shader_type canvas_item;

/// From 0, the picture as it is, to 1, only ink.
uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 dark : source_color = vec4(0.075, 0.063, 0.078, 1.0);
uniform vec4 middle : source_color = vec4(0.8, 0.15, 0.18, 1.0);
uniform vec4 light : source_color = vec4(1.0, 0.965, 0.894, 1.0);
uniform float pitch = 7.0;

void fragment() {
	float shine = dot(COLOR.rgb, vec3(0.3, 0.59, 0.11));
	vec2 cell = mat2(vec2(0.7071, 0.7071), vec2(-0.7071, 0.7071)) * FRAGCOORD.xy / pitch;
	float dot_ = length(fract(cell) - 0.5);
	float low = smoothstep(-0.06, 0.06, shine * 1.5 - dot_ - 0.02);
	float high = smoothstep(-0.06, 0.06, (shine - 0.42) * 1.6 - dot_ + 0.18);
	vec3 ink = mix(mix(dark.rgb, middle.rgb, low), light.rgb, high);
	COLOR.rgb = mix(COLOR.rgb, ink, amount);
}
