// What is behind, out of focus and darker.
shader_type canvas_item;

uniform sampler2D behind : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float strength = 2.6;
uniform float darkness : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 reach = SCREEN_PIXEL_SIZE * exp2(strength);
	vec3 sum = textureLod(behind, SCREEN_UV, strength).rgb * 2.0;
	for (int ring = 0; ring < 8; ring++) {
		float angle = float(ring) * 0.785398;
		sum += textureLod(behind, SCREEN_UV + vec2(cos(angle), sin(angle)) * reach, strength).rgb;
	}
	COLOR = vec4(mix(sum / 10.0, vec3(0.0), darkness), 1.0);
}
