shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled;
// Вихрь: воронка, по которой бегут полосы ветра. Чем больше heat, тем больше в полосах огня, чем больше frost, тем они белее и плотнее. UV.y: 0 верх, 1 низ.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 color : source_color = vec3(0.62, 1.0, 0.86);
uniform vec3 ice : source_color = vec3(0.55, 0.85, 1.0);
uniform float heat = 0.0;
uniform float frost = 0.0;
uniform float grow = 1.0;        // 0 ещё не встал, 1 стоит
uniform float fade = 1.0;
uniform float spin = 1.0;
uniform float energy = 1.0;
void vertex() {
	float up = 1.0 - UV.y;
	// воронка гуляет, верх отстаёт от низа
	float a = TIME * 3.1 * spin + up * 3.4;
	VERTEX.xz += vec2(cos(a), sin(a)) * 0.16 * up;
	VERTEX.xz *= mix(0.35, 1.0, grow);
	VERTEX.y *= mix(0.2, 1.0, grow);
}
void fragment() {
	float up = 1.0 - UV.y;
	vec2 q = vec2(UV.x * 2.0 - TIME * 1.5 * spin - up * 1.1 * spin, up * 0.75 - TIME * 0.35);
	float n = texture(noise_tex, q * vec2(1.0, 2.6)).r * 0.6 + texture(noise_tex, q * vec2(2.0, 5.0) + 0.37).g * 0.4;
	float line = pow(max(0.5 + 0.5 * sin((up * 7.0 - UV.x * 2.0 + TIME * 1.7 * spin) * 6.2832 / 2.0 + n * 5.0), 0.0), 5.0);
	float ends = smoothstep(0.0, 0.10, up) * smoothstep(1.0, 0.62, up);
	float cut = mix(0.50, 0.40, heat);
	float a = smoothstep(cut, cut + 0.22, n + line * 0.24) * ends * fade;
	vec3 wind = mix(color * 0.55, vec3(0.95, 1.0, 0.98), line * 0.55);
	float h = clamp((n - cut) * 2.6 + line * 0.35 - up * 0.15, 0.0, 1.0);
	vec3 fire = mix(vec3(0.6, 0.05, 0.0), vec3(1.0, 0.36, 0.05), smoothstep(0.05, 0.4, h));
	fire = mix(fire, vec3(1.0, 0.85, 0.5), smoothstep(0.5, 1.0, h)) * 2.1;
	float hot = smoothstep(0.0, 0.8, heat + (1.0 - up) * heat * 0.6);
	vec3 c = mix(wind, fire, hot);
	// лёд: по полосам идут изломы, как по замёрзшей струе, снизу он гуще
	float cool = smoothstep(0.0, 0.7, frost + (1.0 - up) * frost * 0.5);
	float chip = smoothstep(0.42, 0.62, texture(noise_tex, q * vec2(3.0, 2.0) + 0.6).b * 0.5 + line * 0.5);
	vec3 snow = mix(ice * 0.62, vec3(0.90, 0.97, 1.0), clamp(line * 0.55 + chip * 0.45, 0.0, 1.0));
	c = mix(c, snow, cool);
	ALBEDO = c * a * energy * mix(mix(0.62, 1.0, hot), 0.80, cool);
	ALPHA = a * mix(mix(0.34, 0.42, hot), 0.66, cool);
}
