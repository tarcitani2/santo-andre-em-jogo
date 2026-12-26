// A drawing cut out with a white line around it, as a sticker. `radius` is in pixels of the screen.
shader_type canvas_item;

uniform float radius = 4.0;
uniform vec4 paper : source_color = vec4(1.0, 0.965, 0.89, 1.0);

void vertex() {
	// Room for the line outside of the picture: a twentieth on each side.
	VERTEX *= 1.1;
	UV = (UV - 0.5) * 1.1 + 0.5;
}

// One inside of the picture, zero out of it.
float within(vec2 at) {
	vec2 inside = step(vec2(0.0), at) * step(at, vec2(1.0));
	return inside.x * inside.y;
}

void fragment() {
	vec2 across = dFdx(UV) * radius;
	vec2 down = dFdy(UV) * radius;
	float line = 0.0;
	for (int tap = 0; tap < 16; tap++) {
		float angle = float(tap) * 0.392699;
		vec2 at = UV + across * cos(angle) + down * sin(angle);
		line = max(line, texture(TEXTURE, at).a * within(at));
	}
	vec4 paint = texture(TEXTURE, UV);
	paint.a *= within(UV);
	// Halos and glows are light, not paper.
	line = smoothstep(0.55, 0.9, line);
	float all = max(paint.a, line);
	COLOR = vec4(mix(paper.rgb, paint.rgb, paint.a / max(all, 0.001)), all);
}
