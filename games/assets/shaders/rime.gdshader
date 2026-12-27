shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, diffuse_burley, specular_schlick_ggx, shadows_disabled;
// Иней на земле: гранёная белая корка, по ней ветвятся иголки. Плоскость 2 на 2, half даёт её половины в метрах.
// shape: 0 овал, 1 полоса вдоль -Z от начала до конца. grow: докуда дошёл иней, 0..1.
uniform vec3 color : source_color = vec3(0.55, 0.85, 1.0);
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec2 half = vec2(1.0);
uniform float shape = 0.0;
uniform float grow = 1.0;
uniform float fade = 1.0;        // тает: от краёв и пятнами
uniform float solid = 0.8;        // насколько закрывает камень
uniform float energy = 1.0;
uniform float near_k = 1.0;       // полоса: ширина в начале, доля от конечной
varying vec2 pos;
varying vec2 uv;
vec2 rnd2(vec2 p) { return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453); }
void vertex() {
	uv = UV * 2.0 - 1.0;
	pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}
void fragment() {
	// грани: ячейки со своим наклоном и своей белизной
	vec2 cell = floor(pos * 2.1);
	vec2 frac = fract(pos * 2.1);
	float d1 = 9.0; float d2 = 9.0; vec2 id = vec2(0.0); vec2 to = vec2(0.0);
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 g = vec2(float(x), float(y));
		vec2 r = g + rnd2(cell + g) - frac;
		float d = dot(r, r);
		if (d < d1) { d2 = d1; d1 = d; id = rnd2(cell + g + 7.3); to = r; } else if (d < d2) d2 = d;
	}
	float rib = 1.0 - smoothstep(0.02, 0.10, sqrt(d2) - sqrt(d1));
	float n = texture(noise_tex, pos * 0.22).r;
	float fine = texture(noise_tex, pos * 1.3 + 0.4).g;
	// где иней есть
	float edge;
	if (shape < 0.5) edge = 1.0 - length(uv);
	else {
		float along = (1.0 - uv.y) * 0.5;
		float wide = mix(near_k, 1.0, sqrt(clamp(along, 0.0, 1.0)));
		edge = min(1.0 - abs(uv.x) / wide, min((grow - along) * half.y * 2.0, along * half.y * 2.0 + 0.15) / half.x);
	}
	float have = shape < 0.5 ? edge - (1.0 - grow) : edge;
	have += (n - 0.5) * 0.45 + (fine - 0.5) * 0.16 - (1.0 - fade) * 1.3;
	float body = smoothstep(0.02, 0.16, have);
	float lip = smoothstep(0.02, 0.10, have) * (1.0 - smoothstep(0.10, 0.34, have));
	// иголки инея расходятся от рёбер граней
	float needle = 1.0 - smoothstep(0.0, 0.07, abs(texture(noise_tex, vec2(dot(pos, vec2(0.9, 0.5)), dot(pos, vec2(-0.5, 0.9))) * 0.9 + id * 0.7).r - 0.5));
	float white = clamp(0.30 + 0.45 * id.x + 0.5 * rib + 0.35 * needle * fine + 0.5 * lip, 0.0, 1.0);
	vec3 tilt = normalize(vec3((id - 0.5) * 0.9 + to * 0.25, 1.0).xzy);
	NORMAL = normalize((VIEW_MATRIX * vec4(tilt, 0.0)).xyz);
	ALBEDO = mix(color * 0.42, vec3(0.80, 0.90, 0.98), white);
	ROUGHNESS = 0.35;
	SPECULAR = 0.6;
	EMISSION = mix(color, vec3(1.0), 0.25) * (0.03 + 0.14 * rib + 0.16 * lip) * energy;
	ALPHA = clamp(body * (solid * (0.45 + 0.55 * white) + 0.20 * lip), 0.0, 1.0);
}
