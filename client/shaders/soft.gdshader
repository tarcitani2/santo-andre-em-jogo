// A picture a little out of focus. `radius` is in pixels of the screen, whatever the size it is drawn.
shader_type canvas_item;

uniform float radius = 1.5;
varying flat vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec2 across = dFdx(UV) * radius;
	vec2 down = dFdy(UV) * radius;
	vec4 sum = vec4(0.0);
	for (int tap = 0; tap < 13; tap++) {
		// The middle, a ring of four and one of eight.
		float ring = tap == 0 ? 0.0 : (tap < 5 ? 0.5 : 1.0);
		float angle = float(tap) * (tap < 5 ? 1.570796 : 0.785398) + ring;
		vec4 paint = texture(TEXTURE, UV + (across * cos(angle) + down * sin(angle)) * ring);
		sum += vec4(paint.rgb * paint.a, paint.a) * (tap < 5 ? 1.4 : 1.0);
	}
	COLOR = vec4(sum.rgb / max(sum.a, 0.001), sum.a / 15.0) * tint;
}
