shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled;
// Горящее перо, что кружится за фениксом: тлеет от краёв к стержню и рассыпается.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 hot : source_color = vec3(1.0, 0.82, 0.42);
uniform vec3 mid : source_color = vec3(1.0, 0.36, 0.05);
uniform vec3 cool : source_color = vec3(0.50, 0.04, 0.01);
uniform float energy = 1.7;
varying float life;
varying float seed;
void vertex() {
	life = INSTANCE_CUSTOM.y;
	seed = fract(float(INSTANCE_ID) * 0.381966);
}
void fragment() {
	float x = abs(UV.x - 0.5) * 2.0;
	float v = UV.y;
	float leaf = smoothstep(-0.05, 0.35, v) * pow(max(0.0, 1.0 - v), 0.50) * 1.2;
	float barb = abs(fract(v * 6.0 - x * 0.9 + seed) - 0.5) * 0.40 * x;
	float n = texture(noise_tex, vec2(UV.x * 0.4 + seed, v * 0.4 + seed * 3.0)).r;
	float body = leaf - x - barb + (n - 0.5) * 0.35 - smoothstep(0.25, 1.0, life) * 1.25;
	float a = smoothstep(0.0, 0.10, body);
	float heat = clamp(body * 0.9 + 0.20 + smoothstep(0.18, 0.02, x) * 0.35 + smoothstep(0.12, 0.0, body) * 0.35 - life * 0.45, 0.0, 1.0);
	vec3 col = mix(cool, mid, smoothstep(0.02, 0.40, heat));
	col = mix(col, hot, smoothstep(0.45, 0.95, heat));
	ALBEDO = col * energy * a;
	ALPHA = a * 0.85;
}
