// The hole that swallows the menu: arms of red and blue going round into the dark.
shader_type canvas_item;

uniform vec2 area = vec2(1280.0, 720.0);
uniform float time = 0.0;
/// How far the arms have come out of the dark, from 0 to 1.
uniform float presence : hint_range(0.0, 1.0) = 0.0;
/// Everything is black inside this radius, in heights of the screen.
uniform float hole = 0.05;
uniform vec4 red : source_color = vec4(0.8, 0.15, 0.18, 1.0);
uniform vec4 blue : source_color = vec4(0.13, 0.29, 0.72, 1.0);
uniform vec4 ink : source_color = vec4(0.075, 0.063, 0.078, 1.0);

void fragment() {
	vec2 at = (UV - 0.5) * area / area.y;
	float away = length(at);
	float turn = atan(at.y, at.x) / 6.283185;
	float arm = turn * 4.0 + log(away + 0.02) * 1.35 + time;
	float wave = abs(fract(arm) - 0.5) * 2.0;
	float soft = fwidth(arm) * 1.6;
	soft = min(soft, 0.2);
	vec3 paint = mix(red.rgb, blue.rgb, step(0.5, fract(arm * 0.5)));
	float band = smoothstep(0.36 - soft, 0.36 + soft, wave);
	// Dots grow toward the edge of each arm.
	vec2 cell = mat2(vec2(0.7071, 0.7071), vec2(-0.7071, 0.7071)) * FRAGCOORD.xy / 9.0;
	float dots = smoothstep(-0.08, 0.08, wave * 0.85 - 0.18 - length(fract(cell) - 0.5));
	vec3 result = mix(ink.rgb, paint, band * mix(0.55, 1.0, dots));
	float light = smoothstep(hole, hole + 0.5, away) * presence;
	COLOR = vec4(mix(ink.rgb * 0.4, result, light), 1.0);
}
