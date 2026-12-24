// Sky in flat bands, like poster paint. No smooth gradient.
shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;

uniform vec4 top : source_color = vec4(0.2, 0.56, 0.81, 1.0);
uniform vec4 middle : source_color = vec4(0.56, 0.84, 0.91, 1.0);
uniform vec4 low : source_color = vec4(1.0, 0.93, 0.75, 1.0);
uniform float bands = 7.0;

varying float height;

void vertex() {
	height = normalize(VERTEX).y;
}

void fragment() {
	float share = clamp(floor(clamp(height * 1.9 + 0.1, 0.0, 1.0) * bands) / (bands - 1.0), 0.0, 1.0);
	ALBEDO = share < 0.34 ? mix(low.rgb, middle.rgb, share / 0.34) : mix(middle.rgb, top.rgb, (share - 0.34) / 0.66);
}
