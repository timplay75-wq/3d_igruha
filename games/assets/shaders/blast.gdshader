shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled;
// Купол взрыва: раздувается и рвётся шумом. t 0..1
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform float t = 0.0;
uniform vec3 hot : source_color = vec3(1.0, 0.84, 0.45);
uniform vec3 mid : source_color = vec3(1.0, 0.34, 0.05);
uniform vec3 cool : source_color = vec3(0.35, 0.03, 0.0);
uniform float energy = 4.0;
varying vec3 nn;
varying float h;
void vertex() {
	nn = NORMAL;
	vec3 b = abs(NORMAL); b /= b.x + b.y + b.z;
	h = textureLod(noise_tex, NORMAL.yz * 0.45 + 0.3, 0.0).r * b.x + textureLod(noise_tex, NORMAL.zx * 0.45, 0.0).r * b.y + textureLod(noise_tex, NORMAL.xy * 0.45 + 0.6, 0.0).r * b.z;
	VERTEX *= 0.75 + h * 0.5;
}
void fragment() {
	vec3 b = abs(nn); b /= b.x + b.y + b.z;
	vec3 q = nn * 0.9 + vec3(0.0, t * 0.35, 0.0);
	float n = texture(noise_tex, q.yz).r * b.x + texture(noise_tex, q.zx).r * b.y + texture(noise_tex, q.xy).r * b.z;
	float cut = mix(-0.1, 1.05, pow(t, 0.75));
	float a = smoothstep(cut, cut + 0.16, n);
	float heat = clamp((n - cut) * 1.5 + 0.35 - t * 0.5, 0.0, 1.0);
	vec3 c = mix(cool, mid, smoothstep(0.05, 0.4, heat));
	c = mix(c, hot, smoothstep(0.4, 0.9, heat));
	ALBEDO = c * a * energy * mix(1.3, 0.35, t);
	ALPHA = a * mix(0.75, 0.25, t);
}
