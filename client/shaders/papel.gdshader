// Flat poster paint: colours live in the vertices and light falls in three hard steps.
shader_type spatial;
render_mode specular_disabled, ambient_light_disabled;

#include "night.gdshaderinc"

global uniform vec4 shade_color : source_color;
// How much snow lies on what may have it: the shapes whose paint has alpha below one.
global uniform float scene_snow;
varying vec3 world;
varying float up;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz).y;
}

void fragment() {
	float snow = step(COLOR.a, 0.9) * scene_snow * smoothstep(0.5, 0.62, up);
	vec3 flat_paint = at_night(mix(COLOR.rgb, vec3(0.95, 0.97, 1.0), snow), world);
	vec3 paint = OUTPUT_IS_SRGB ? flat_paint : pow(flat_paint, vec3(2.2));
	ALBEDO = paint;
	ROUGHNESS = 1.0;
	// Shadows are a colour of the scene, never black.
	EMISSION = paint * shade_color.rgb;
}

void light() {
	float facing = dot(NORMAL, LIGHT) * ATTENUATION;
	float step_low = smoothstep(0.02, 0.05, facing);
	float step_high = smoothstep(0.55, 0.58, facing);
	DIFFUSE_LIGHT += LIGHT_COLOR * (step_low * 0.62 + step_high * 0.38) / PI;
}
