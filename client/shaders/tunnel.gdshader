// Flying through a tunnel whose walls are the places of the city, in red and blue.
shader_type canvas_item;

uniform sampler2D first : filter_linear_mipmap, repeat_enable;
uniform sampler2D second : filter_linear_mipmap, repeat_enable;
uniform sampler2D third : filter_linear_mipmap, repeat_enable;
uniform vec2 area = vec2(1280.0, 720.0);
uniform float time = 0.0;
/// Jumps on each beat.
uniform float pulse = 0.0;
uniform vec4 red : source_color = vec4(0.86, 0.2, 0.2, 1.0);
uniform vec4 blue : source_color = vec4(0.12, 0.29, 0.74, 1.0);
uniform vec4 ink : source_color = vec4(0.075, 0.063, 0.078, 1.0);
uniform vec4 cream : source_color = vec4(1.0, 0.92, 0.72, 1.0);

void fragment() {
	vec2 at = (UV - vec2(0.5, 0.42)) * area / area.y;
	float away = length(at) + 0.0001;
	float turn = atan(at.y, at.x) / 6.283185 + 0.5 + 0.03 * sin(time * 0.6);
	float deep = 0.42 / away + time;
	float ring = floor(deep);
	const float WALLS = 10.0;
	float wall = floor(turn * WALLS);
	vec2 look = vec2(fract(turn * WALLS), 1.0 - fract(deep));
	look.x = mod(wall, 2.0) < 0.5 ? look.x : 1.0 - look.x;
	float level = clamp(log2(0.5 / away) + 1.0, 0.5, 6.0);
	vec2 crop = vec2(0.2, 0.05) + look * vec2(0.6, 0.9);
	float which = mod(ring + wall, 3.0);
	vec3 seen = which < 0.5 ? textureLod(first, crop, level).rgb : (which < 1.5 ? textureLod(second, crop, level).rgb : textureLod(third, crop, level).rgb);
	float shine = dot(seen, vec3(0.3, 0.59, 0.11));
	vec2 cell = mat2(vec2(0.7071, 0.7071), vec2(-0.7071, 0.7071)) * FRAGCOORD.xy / 8.0;
	float dots = length(fract(cell) - 0.5);
	vec3 tint = mod(wall, 2.0) < 0.5 ? red.rgb : blue.rgb;
	vec3 paint = mix(ink.rgb, tint, smoothstep(-0.08, 0.08, shine * 1.7 - dots - 0.05));
	paint = mix(paint, mix(tint, cream.rgb, 0.8), smoothstep(-0.08, 0.08, (shine - 0.5) * 1.8 - dots + 0.12));
	// Lines of ink between the walls and between the pictures.
	float seam = min(look.x, 1.0 - look.x) / WALLS * away * 6.283185;
	paint = mix(ink.rgb, paint, smoothstep(0.003, 0.006, seam));
	float gap = min(fract(deep), 1.0 - fract(deep)) * away * away / 0.42;
	paint = mix(ink.rgb, paint, smoothstep(0.003, 0.007, gap));
	// The light at the end.
	float glow = 1.0 - smoothstep(0.06, 0.46 + 0.1 * pulse, away);
	paint = mix(paint, cream.rgb, glow * glow);
	paint *= mix(1.0, 0.62, smoothstep(0.55, 1.15, away));
	COLOR = vec4(paint, 1.0);
}
