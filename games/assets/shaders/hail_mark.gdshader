shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// Метка града: снежинка в круге. Край круга: дальше глыбы не достают. Пока ждём, иней затягивает круг от краёв к середине.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 color : source_color = vec3(0.55, 0.85, 1.0);
uniform float fill = 0.0;                         // 0 только поставили, 1 сейчас посыплет
uniform float alpha = 1.0;
uniform float energy = 1.7;
const float PART = 1.047198;                      // шестая часть круга
float line(float d, float w) { return smoothstep(w, w * 0.35, abs(d)); }
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float q = mod(atan(p.y, p.x) + PART * 0.5 + TIME * 0.12, PART) - PART * 0.5;
	vec2 u = r * vec2(cos(q), abs(sin(q)));       // вдоль луча снежинки и в сторону от него
	float grown = mix(0.15, 0.80, smoothstep(0.0, 0.6, fill));
	float star = line(u.y, 0.016) * step(u.x, grown);
	for (int i = 0; i < 3; i++) {
		float at = 0.24 + 0.19 * float(i);
		float far = 0.13 - 0.02 * float(i);
		vec2 v = u - vec2(at, 0.0);
		star = max(star, line(v.x * 0.866 - v.y * 0.5, 0.013) * step(v.y, far) * step(at + v.y, grown));
	}
	float edge = line(r - 0.955, 0.034) + 0.5 * line(r - 0.875, 0.012);
	float cloud = texture(noise_tex, p * 0.45).r;
	float vein = texture(noise_tex, p * 0.55 + 0.2).b;
	float rime = smoothstep(1.0 - fill * 0.95, 1.12 - fill * 0.95, r + (cloud - 0.5) * 0.25);
	float body = rime * (0.07 + 0.26 * smoothstep(0.80, 0.97, vein));
	ALBEDO = mix(color, vec3(1.0), 0.25 * edge) * energy;
	ALPHA = clamp(edge * 0.85 + star * 0.50 + body, 0.0, 1.0) * alpha * smoothstep(1.0, 0.985, r);
}
