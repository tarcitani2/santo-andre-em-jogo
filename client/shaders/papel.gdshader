// Flat poster paint: colours live in the vertices and light falls in three hard steps.
shader_type spatial;
render_mode specular_disabled, ambient_light_disabled;

global uniform vec4 shade_color : source_color;
global uniform vec4 sky_color : source_color;

void fragment() {
	vec3 paint = OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb, vec3(2.2));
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
