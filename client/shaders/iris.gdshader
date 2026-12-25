// A black sheet with a round hole and nothing around it.
shader_type canvas_item;

uniform vec2 area = vec2(1280.0, 720.0);
uniform float radius = 0.0;

void fragment() {
	float away = distance(UV * area, area * 0.5);
	float soft = fwidth(away);
	COLOR = vec4(0.0, 0.0, 0.0, smoothstep(radius - soft, radius + soft, away));
}
