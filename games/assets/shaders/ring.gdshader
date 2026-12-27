shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// Ударная волна по земле. t 0..1
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 color : source_color = vec3(1.0, 0.5, 0.15);
uniform float t = 0.0;
uniform float energy = 3.0;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float n = texture(noise_tex, p * 0.6).r;
	float e = 1.0 - pow(max(1.0 - t, 0.0), 2.5);
	float w = mix(0.22, 0.05, t);
	float ring = smoothstep(w, 0.0, abs(r - e * 0.92 + (n - 0.5) * 0.07));
	ALBEDO = color * energy;
	ALPHA = ring * pow(max(1.0 - t, 0.0), 1.4) * smoothstep(1.0, 0.95, r);
}
