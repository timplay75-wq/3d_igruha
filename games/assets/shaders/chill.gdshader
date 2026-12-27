shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, diffuse_burley, specular_schlick_ggx, shadows_disabled;
// Круг холода на земле: тонкое кольцо инея, от него внутрь растут иголки, а земля в круге белеет пятнами.
// Узор земли привязан к миру, поэтому круг скользит по нему вместе с магом, а не тащит его за собой.
uniform vec3 color : source_color = vec3(0.55, 0.85, 1.0);
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform float grow = 1.0;         // докуда раскрылся, доля радиуса
uniform float power = 1.0;        // сколько в нём холода
const float PAD = 1.12;           // плоскость чуть больше самого круга
varying vec2 pos;
varying vec2 uv;
void vertex() {
	uv = (UV * 2.0 - 1.0) * PAD;
	pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}
float line(float v, float w) { return 1.0 - smoothstep(0.0, w, abs(v - 0.5)); }
void fragment() {
	float r = length(uv) / max(grow, 0.02);
	vec2 dir = normalize(uv + 1e-5);
	float n = texture(noise_tex, pos * 0.26).r;
	float fine = texture(noise_tex, pos * 1.3 + 0.4).g;
	float edge = 0.975 + (texture(noise_tex, dir * 0.55 + TIME * 0.006).r - 0.5) * 0.04;
	float in_ = edge - r;
	float far = texture(noise_tex, dir * 1.9 + 0.3).r;
	// само кольцо тонкое, от него внутрь растут иголки разной длины
	float ring = (1.0 - smoothstep(0.003, 0.014, abs(in_))) * (0.65 + 0.6 * far);
	float thin = max(line(texture(noise_tex, dir * 3.4).r, 0.10), 0.7 * line(texture(noise_tex, dir * 7.0 + 0.5).r, 0.16));
	float needle = thin * step(0.0, in_) * pow(1.0 - smoothstep(0.0, 0.07 + 0.30 * far * far, in_), 1.6);
	// на камнях проступает иней: пятнами, по пятнам ветвятся жилки
	float inside = smoothstep(0.0, 0.05, in_);
	float have = smoothstep(0.34, 0.70, n * 0.8 + fine * 0.25) * inside * mix(0.35, 1.0, smoothstep(0.15, 0.95, r));
	float vein = max(line(texture(noise_tex, vec2(dot(pos, vec2(0.9, 0.5)), dot(pos, vec2(-0.5, 0.9))) * 0.8).r, 0.05), 0.8 * line(texture(noise_tex, pos.yx * 1.7 + 0.2).r, 0.07));
	float glint = smoothstep(0.86, 0.95, texture(noise_tex, pos * 3.3).r) * smoothstep(0.72, 0.86, fine) * inside * (0.5 + 0.5 * sin(TIME * 2.4 + n * 60.0));
	ALBEDO = mix(color * 0.70, vec3(0.80, 0.93, 1.0), clamp(0.20 + 0.5 * fine + 0.6 * vein + 0.4 * ring, 0.0, 1.0));
	ROUGHNESS = 0.5;
	EMISSION = mix(color, vec3(1.0), 0.15) * (ring * 0.80 + needle * 0.50 + glint * 1.2 + vein * have * 0.10) * power;
	ALPHA = clamp(have * (0.24 + 0.42 * vein) + needle * 0.65 + ring * 0.9 + glint * 0.6, 0.0, 0.95) * (0.15 + 0.85 * power) * smoothstep(0.0, 0.15, power);
}
