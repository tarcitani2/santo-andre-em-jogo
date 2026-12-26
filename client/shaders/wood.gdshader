// The table under the board: warm wood with long grain and a hard shadow of the board, all in
// flat poster steps. Units are the ones of the world.
shader_type spatial;
render_mode unshaded;

#include "night.gdshaderinc"

uniform vec4 light_wood : source_color = vec4(0.69, 0.45, 0.24, 1.0);
uniform vec4 dark_wood : source_color = vec4(0.56, 0.34, 0.17, 1.0);
/// Half of the board, for its shadow.
uniform vec2 board = vec2(5.0, 4.0);
varying vec2 at;
varying vec3 world;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5);
}

float noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), f.x), mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	at = VERTEX.xz;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	const float PLANK = 2.3;
	float plank = floor(at.y / PLANK);
	vec2 p = at + vec2(hash(vec2(plank, 3.0)) * 40.0, 0.0);
	float sway = noise(p * vec2(0.22, 0.9)) * 1.6;
	float rings = fract((p.y + sway) * 2.6 + noise(p * vec2(0.5, 5.0)) * 0.35);
	float soft = fwidth(p.y) * 2.6;
	float line = smoothstep(0.93 - soft, 0.97, rings) * smoothstep(0.3, 0.6, noise(p * vec2(0.45, 3.0)));
	vec3 paint = mix(light_wood.rgb, dark_wood.rgb, 0.16 + 0.34 * noise(p * vec2(0.3, 7.0)) + 0.22 * hash(vec2(plank, 9.0)));
	paint = mix(paint, dark_wood.rgb * 0.62, line * 0.34);
	float seam = abs(fract(at.y / PLANK + 0.5) - 0.5) * PLANK;
	paint = mix(dark_wood.rgb * 0.62, paint, smoothstep(0.012, 0.03, seam));
	// The shadow falls to the lower right, as in every plate of the interface.
	vec2 away = abs(at - vec2(0.2, 0.24)) - board;
	paint *= mix(0.5, 1.0, smoothstep(0.0, 0.05, max(away.x, away.y)));
	// Darker toward the edges of the table, to rest the eye on the board.
	paint *= mix(1.0, 0.66, smoothstep(5.0, 13.0, length(at * vec2(0.8, 1.0))));
	ALBEDO = at_night(paint, world);
}
