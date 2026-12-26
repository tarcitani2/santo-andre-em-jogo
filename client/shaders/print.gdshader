// The printed face of the board, with its own colours, day or night.
shader_type spatial;
render_mode unshaded;

#include "night.gdshaderinc"

uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic;
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	ALBEDO = at_night(texture(picture, UV).rgb, world);
}
