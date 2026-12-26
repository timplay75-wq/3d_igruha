shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;
// Кипящий огненный шар (фаербол и заряд в руках). power 0..1: чем сильнее, тем белее.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 hot : source_color = vec3(1.0, 0.82, 0.42);
uniform vec3 mid : source_color = vec3(1.0, 0.33, 0.04);
uniform vec3 cool : source_color = vec3(0.45, 0.04, 0.0);
uniform float power = 0.5;
uniform float boil = 0.30;
varying float h;
float n3(vec3 p) {
	vec3 b = abs(p); b /= b.x + b.y + b.z;
	return texture(noise_tex, p.yz * 0.33 + vec2(TIME * 0.35, 0.0)).r * b.x + texture(noise_tex, p.zx * 0.33 + vec2(0.0, TIME * 0.45)).r * b.y + texture(noise_tex, p.xy * 0.33 - vec2(0.0, TIME * 0.5)).r * b.z;
}
void vertex() {
	vec3 b = abs(NORMAL); b /= b.x + b.y + b.z;
	h = textureLod(noise_tex, NORMAL.yz * 0.33 + vec2(TIME * 0.35, 0.0), 0.0).r * b.x + textureLod(noise_tex, NORMAL.zx * 0.33 + vec2(0.0, TIME * 0.45), 0.0).r * b.y + textureLod(noise_tex, NORMAL.xy * 0.33 - vec2(0.0, TIME * 0.5), 0.0).r * b.z;
	VERTEX += NORMAL * (h - 0.5) * boil;
}
void fragment() {
	float f = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float heat = clamp(h * 1.5 - 0.42 + f * 0.35 + power * 0.18, 0.0, 1.0);
	vec3 c = mix(cool, mid, smoothstep(0.15, 0.5, heat));
	c = mix(c, hot, smoothstep(0.5, 0.95, heat));
	ALBEDO = c * mix(1.4, 2.3, power) * mix(0.55, 1.0, heat);
}
