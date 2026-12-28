shader_type spatial;
render_mode unshaded, blend_mix, cull_back, depth_draw_opaque, shadows_disabled;
// Вор в дыму: виден только слабый контур.
uniform vec3 color : source_color = vec3(0.62, 0.66, 0.78);
uniform float seen = 0.5;
void fragment() {
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	ALBEDO = color;
	ALPHA = seen * (0.10 + 0.55 * edge) * (0.8 + 0.2 * sin(TIME * 9.0 + VERTEX.y * 7.0));
}
