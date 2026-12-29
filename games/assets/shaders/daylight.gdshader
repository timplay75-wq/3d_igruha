shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
// Дневной свет в устье пещеры: пока глаза не привыкли, снаружи одно сияние. COLOR.a: плотность.
uniform vec3 color : source_color = vec3(1.0, 0.96, 0.86);
uniform float power = 1.0;
uniform float energy = 1.25;
void fragment() {
	ALBEDO = color * energy;
	ALPHA = clamp(COLOR.a * power, 0.0, 1.0);
}
