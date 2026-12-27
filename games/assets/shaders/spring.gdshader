shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
// Источник маны: светлое кольцо и рябь, бегущая к середине.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 color : source_color = vec3(0.16, 0.50, 1.0);
uniform float power = 0.5;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float n = texture(noise_tex, p * 0.35 + TIME * 0.02).r;
	float ring = smoothstep(0.045, 0.0, abs(r - 0.95)) ;
	float wave = pow(max(0.5 + 0.5 * sin(r * 16.0 + TIME * 2.2 + n * 5.0), 0.0), 6.0) * (1.0 - r);
	float body = (1.0 - smoothstep(0.0, 0.97, r)) * 0.35 * n;
	ALBEDO = color * (ring * 0.9 + wave * 0.6 + body) * power * 1.7 * step(r, 1.0);
}
