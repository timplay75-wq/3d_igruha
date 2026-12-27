shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// Метка метеора: обод показывает точный край взрыва, кольцо сжимается к середине, пока глыба летит, камень трескается и калится.
// После удара метка пропадает, а трещины остаются и остывают.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 color : source_color = vec3(1.0, 0.35, 0.06);
uniform float radius = 3.2;
uniform float margin = 0.15;
uniform float t = 0.0;          // 0..1 сколько пролетел
uniform float mark = 1.0;       // видна ли сама метка
uniform float cracks = 1.0;     // видны ли трещины
uniform float energy = 2.4;
uniform float seed = 0.0;
const float PI2 = 6.28318;
float line(float d, float w) { return smoothstep(w, w * 0.35, abs(d)); }
void fragment() {
	vec2 p = (UV * 2.0 - 1.0) * (radius + margin);
	float r = length(p);
	float k = r / radius;
	float a = atan(p.y, p.x) / PI2;
	float rim = line(r - radius + 0.05, 0.085);
	float inner = line(r - radius + 0.24, 0.026);
	// зубцы смотрят внутрь и медленно едут по кругу
	float s = abs(fract(a * 12.0 + TIME * 0.10) - 0.5) * r * PI2 / 12.0;
	float deep = radius - 0.34 - r;
	float tooth = step(0.0, deep) * smoothstep(0.03, -0.01, s - (0.24 - deep * 0.50));
	float closing = line(k - (1.0 - t), 0.030 + 0.035 * t) * smoothstep(0.0, 0.08, t);
	// трещины от середины к краю
	float bent = (texture(noise_tex, p * 0.17 + seed).r - 0.5) * 1.7 + (texture(noise_tex, p * 0.50 - seed).g - 0.5) * 0.35;
	float gap = abs(fract(a * 9.0 + bent) - 0.5) * r * PI2 / 9.0;
	float grown = t * 1.08 - 0.10;
	float thin = mix(0.11, 0.030, clamp(k, 0.0, 1.0));
	float crack = smoothstep(thin, thin * 0.25, gap) * smoothstep(grown, grown - 0.22, k + (texture(noise_tex, p * 0.35 + 0.4).b - 0.75) * 0.5) * smoothstep(1.0, 0.90, k);
	float heat = pow(max(0.0, 1.0 - k), 2.2) * t * 0.75;
	float hot = smoothstep(0.70, 1.0, t);
	float v = mark * (rim + inner * 0.6 + tooth * 0.65 + closing) + cracks * (crack * (0.55 + 0.45 * t) + heat);
	ALBEDO = mix(color, vec3(1.0, 0.75, 0.4), clamp(hot * 0.5 + crack * cracks * 0.35, 0.0, 1.0)) * energy * (1.0 + hot * 0.8);
	ALPHA = clamp(v, 0.0, 1.0) * step(r, radius + 0.04);
}
