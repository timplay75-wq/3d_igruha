shader_type canvas_item;
// Веки: темнота сходится сверху и снизу. open: 0 закрыты, 1 раскрыты совсем.
uniform float open = 0.0;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float edge = open * 1.45 * (1.0 - 0.32 * p.x * p.x);
	float soft = 0.10 + 0.28 * open;
	COLOR = vec4(0.004, 0.004, 0.007, smoothstep(edge - soft, edge + 0.02, abs(p.y) + (1.0 - step(0.001, open))));
}
