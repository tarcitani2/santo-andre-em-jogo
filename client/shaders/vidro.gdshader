// Windows. By day they mirror the sky; at night whole floors light up and others stay dark.
shader_type spatial;
render_mode unshaded;

global uniform vec4 sky_color : source_color;
global uniform float night;

varying float lit;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float floor_number = floor(world.y * 2.4);
	float block = floor(world.x * 0.45) * 7.0 + floor(world.z * 0.45) * 13.0;
	lit = step(0.52, fract(sin(floor_number * 12.9898 + block * 78.233) * 43758.5453));
}

void fragment() {
	vec3 day = mix(sky_color.rgb, vec3(0.2, 0.22, 0.33), 0.45);
	vec3 dark = vec3(0.12, 0.12, 0.2);
	vec3 lamp = vec3(1.0, 0.81, 0.48);
	ALBEDO = mix(day, mix(dark, lamp, lit), night);
}
