shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
// Мягкая тень на земле под тем, что висит в воздухе: полоса, сходящая к концам на нет. Сетка: плоскость 2×2, x вдоль.
uniform vec3 color : source_color = vec3(0.01, 0.02, 0.03);
uniform float reach = 1.0;    // докуда дошла от середины к концам
uniform float opacity = 0.5;
void fragment() {
	vec2 p = abs(UV * 2.0 - 1.0);
	float x = p.x / max(reach, 0.001);
	float w = pow(max(0.0, 1.0 - x * x), 0.4);
	ALBEDO = color;
	ALPHA = smoothstep(w, w * 0.35, p.y) * step(x, 1.0) * opacity;
}
