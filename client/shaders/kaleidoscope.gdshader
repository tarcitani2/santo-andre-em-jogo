// The face of somebody folded into a flower that turns, printed in the colour of that person.
shader_type canvas_item;

uniform sampler2D art : filter_linear_mipmap, repeat_disable;
uniform vec2 area = vec2(1280.0, 720.0);
uniform vec4 tint : source_color = vec4(0.8, 0.2, 0.2, 1.0);
uniform vec4 ink : source_color = vec4(0.075, 0.063, 0.078, 1.0);
uniform vec4 cream : source_color = vec4(1.0, 0.965, 0.894, 1.0);
uniform float petals = 8.0;
uniform float time = 0.0;
uniform float zoom = 1.0;
/// The slanted line that brings this picture in: 0 nothing, 1 everything. It comes from the left
/// or, with side below zero, from the right.
uniform float wipe = 1.0;
uniform float side = 1.0;

void fragment() {
	vec2 at = (UV - 0.5) * area / area.y;
	float away = length(at);
	float slice = 6.283185 / petals;
	float angle = mod(atan(at.y, at.x) + time * 0.35, slice);
	angle = abs(angle - slice * 0.5);
	vec2 folded = vec2(cos(angle), sin(angle)) * away * zoom;
	vec2 look = folded * 0.9 + vec2(0.18 + 0.12 * sin(time * 0.7), 0.3 + 0.16 * cos(time * 0.53));
	look = abs(fract(look * 0.5 + 0.5) * 2.0 - 1.0);
	vec4 seen = textureLod(art, look, 1.0);
	float shine = mix(0.5, dot(seen.rgb, vec3(0.3, 0.59, 0.11)), seen.a);
	vec2 cell = mat2(vec2(0.7071, 0.7071), vec2(-0.7071, 0.7071)) * FRAGCOORD.xy / 8.0;
	float dots = length(fract(cell) - 0.5);
	vec3 deep = mix(ink.rgb, tint.rgb, 0.45);
	vec3 paint = mix(ink.rgb, deep, smoothstep(0.08, 0.14, shine));
	paint = mix(paint, tint.rgb, smoothstep(-0.07, 0.07, (shine - 0.2) * 1.9 - dots + 0.05));
	paint = mix(paint, mix(tint.rgb, cream.rgb, 0.72), smoothstep(-0.07, 0.07, (shine - 0.62) * 1.7 - dots + 0.12));
	// Quiet in the middle, where the person is.
	paint = mix(paint, tint.rgb * 0.92, 0.55 * (1.0 - smoothstep(0.1, 0.75, away)));
	float across = side > 0.0 ? UV.x : 1.0 - UV.x;
	float line = wipe * 1.5 - 0.25;
	float edge = across + (UV.y - 0.5) * 0.24;
	COLOR = vec4(paint, 1.0 - smoothstep(line - 0.001, line + 0.001, edge));
}
