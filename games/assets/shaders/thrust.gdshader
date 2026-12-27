shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// Черта за остриём при выпаде: у острия тонкая и яркая, к хвосту воздух расходится двумя линиями и гаснет.
// UV.y: 0 остриё, 1 хвост.
uniform vec3 color : source_color = vec3(0.8, 0.88, 1.0);
uniform float energy = 1.6;
void fragment() {
	float x = abs(UV.x - 0.5) * 2.0;
	float apart = 0.9 * pow(max(UV.y, 0.0), 0.85);
	float air = smoothstep(0.13, 0.0, abs(x - apart)) * 0.45;
	float core = smoothstep(0.12, 0.0, x) * (1.0 - UV.y);
	ALBEDO = color * energy;
	ALPHA = clamp((core + air) * pow(max(1.0 - UV.y, 0.0), 1.3) * smoothstep(0.0, 0.03, UV.y), 0.0, 1.0);
}
