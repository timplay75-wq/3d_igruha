shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled;
// Сам столб: цилиндр, по которому вверх бежит пламя. UV.y: 0 верх, 1 низ.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform float life = 0.0;        // 0..1
uniform float twist = 1.0;
uniform vec3 hot : source_color = vec3(1.0, 0.85, 0.5);
uniform vec3 mid : source_color = vec3(1.0, 0.36, 0.05);
uniform vec3 cool : source_color = vec3(0.5, 0.05, 0.0);
uniform float energy = 3.5;
void vertex() {
	float up = 1.0 - UV.y;
	float n = textureLod(noise_tex, vec2(UV.x * 2.0, up * 0.5 - TIME * 0.9), 0.0).r;
	VERTEX.xz *= 0.82 + n * 0.45 - up * 0.18;
}
void fragment() {
	float up = 1.0 - UV.y;
	vec2 q = vec2(UV.x * 2.0 + up * 0.5 * twist, up * 0.55 - TIME * 1.7);
	float n = texture(noise_tex, q).r * 0.65 + texture(noise_tex, q * vec2(2.0, 1.6) - vec2(0.0, TIME)).g * 0.35;
	float grow = smoothstep(life * 9.0, life * 9.0 - 0.25, up);
	float cut = mix(0.18, 0.62, up) + smoothstep(0.35, 1.0, life) * 0.6;
	float a = smoothstep(cut, cut + 0.18, n) * grow;
	float edge = pow(clamp(abs(dot(normalize(NORMAL), VIEW)), 0.0, 1.0), 0.8);
	float heat = clamp((n - cut) * 2.2 + 0.25 - up * 0.2, 0.0, 1.0);
	vec3 c = mix(cool, mid, smoothstep(0.05, 0.4, heat));
	c = mix(c, hot, smoothstep(0.45, 0.95, heat));
	a *= mix(0.35, 1.0, edge);
	ALBEDO = c * a * energy;
	ALPHA = a * 0.45;
}
