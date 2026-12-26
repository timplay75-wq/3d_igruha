shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled;
// Черта от разреза на том, кого рассекло: к концам сходит на нет.
uniform vec3 color : source_color = vec3(0.8, 1.0, 0.95);
uniform float energy = 6.0;
void fragment() {
	vec2 p = abs(UV * 2.0 - 1.0);
	float w = max(0.02, 1.0 - p.y * p.y);
	ALBEDO = color * energy;
	ALPHA = smoothstep(w, w * 0.25, p.x) * smoothstep(1.0, 0.7, p.y);
}
