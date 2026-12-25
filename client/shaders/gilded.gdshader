// Letters that go from cream to gold, by their height in the control.
shader_type canvas_item;

uniform vec4 upper : source_color = vec4(1.0, 0.965, 0.894, 1.0);
uniform vec4 lower : source_color = vec4(0.957, 0.66, 0.11, 1.0);
uniform float from_y = 0.0;
uniform float to_y = 60.0;
varying float at_y;

void vertex() {
	at_y = VERTEX.y;
}

void fragment() {
	COLOR.rgb = mix(upper.rgb, lower.rgb, smoothstep(from_y, to_y, at_y));
}
