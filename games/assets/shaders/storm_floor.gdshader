shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled;
// Ураган на земле: закрученные полосы пыли и ровная граница, внутри которой режет. В середине, где маг, чисто. Сетка: плоскость 2×2.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 color : source_color = vec3(0.62, 1.0, 0.86);
uniform float turned = 0.0;
uniform float eye = 0.30;        // какая доля радиуса спокойна
uniform float energy = 1.0;
uniform float fade = 1.0;
void fragment() {
	vec2 p = (UV * 2.0 - 1.0) * 1.08;
	float r = length(p);
	float a = atan(p.x, p.y) / 6.2832 + turned;
	float n = texture(noise_tex, vec2(a * 3.0 + r * 1.1, r * 1.1)).r * 0.6 + texture(noise_tex, vec2(a * 7.0 + r * 2.3, r * 2.0 + 0.4)).g * 0.4;
	float in_ring = smoothstep(eye, 0.95, r) * smoothstep(1.0, 0.97, r);
	float line = smoothstep(0.50, 0.66, n) * in_ring;
	float edge = smoothstep(0.030, 0.0, abs(r - 0.985));
	ALBEDO = color * (line * 0.42 + edge * 1.5) * energy * fade;
	ALPHA = clamp(in_ring * 0.26 + line * 0.16 + edge * 0.4, 0.0, 1.0) * fade;
}
