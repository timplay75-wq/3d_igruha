shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
// Тень падающей глыбы: тёмное пятно растёт к удару, светлый ободок показывает, докуда она достанет.
uniform vec3 color : source_color = vec3(0.55, 0.85, 1.0);
uniform float k = 0.0;                            // 0 только появилась, 1 глыба упала
void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float rim = smoothstep(0.075, 0.02, abs(r - 0.91));
	float dark = smoothstep(0.25 + 0.65 * k, 0.05 + 0.25 * k, r) * (0.35 + 0.45 * k);
	ALBEDO = mix(vec3(0.0, 0.01, 0.03), color * 1.6, rim);
	ALPHA = clamp(max(dark, rim * (0.25 + 0.5 * k)), 0.0, 1.0) * smoothstep(0.0, 0.12, k);
}
