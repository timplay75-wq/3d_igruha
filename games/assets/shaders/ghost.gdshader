shader_type spatial;
render_mode unshaded, blend_add, cull_back, depth_draw_never, shadows_disabled;
// Послеобраз рывка
uniform vec3 color : source_color = vec3(0.3, 0.7, 1.0);
uniform float a = 1.0;
void fragment() {
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.6);
	ALBEDO = color * 1.4;
	ALPHA = (f * 0.55 + 0.05) * a;
}
