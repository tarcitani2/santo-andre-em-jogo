// The night of the Christmas train, for everything that stands on the table: how dark it is and
// the lamp that goes around. Without a train both are zero and nothing changes.
global uniform float scene_night;
// Where the light is and how far it goes.
global uniform vec4 scene_lamp;

vec3 at_night(vec3 paint, vec3 world) {
	float near = scene_lamp.w > 0.0 ? clamp(1.0 - distance(world, scene_lamp.xyz) / scene_lamp.w, 0.0, 1.0) : 0.0;
	// Hard steps, as every other light here.
	float light = smoothstep(0.02, 0.06, near) * 0.22 + smoothstep(0.3, 0.34, near) * 0.33 + smoothstep(0.6, 0.64, near) * 0.45;
	vec3 tint = mix(vec3(1.0), vec3(0.17, 0.2, 0.42), scene_night) + vec3(1.0, 0.8, 0.46) * light * scene_night;
	return paint * tint;
}
