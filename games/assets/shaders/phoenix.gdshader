shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled;
// Крылья и хвост феникса: каждое перо это полоска, которую шейдер сам ставит веером у плеча.
// UV: поперёк и вдоль пера. UV2: на какой угол от спины оно отведено и какой длины. COLOR: сторона, номер по порядку, хвост ли это, зерно.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 hot : source_color = vec3(1.0, 0.86, 0.48);
uniform vec3 mid : source_color = vec3(1.0, 0.36, 0.05);
uniform vec3 cool : source_color = vec3(0.60, 0.05, 0.01);
uniform float energy = 1.5;
uniform float open = 1.0;       // 0 сложены, 1 раскрыты
uniform float swept = 0.0;      // 1 отведены назад, как у падающего сокола
uniform float tail = 0.0;       // насколько вырос хвост
uniform float fade = 1.0;
varying float seed;
varying float long_;
void vertex() {
	float s = COLOR.r * 2.0 - 1.0;
	float n = COLOR.g;
	float is_tail = step(0.5, COLOR.b);
	seed = COLOR.a;
	// перья раскрываются одно за другим, дальнее последним
	float o = smoothstep(n * 0.4, n * 0.4 + 0.6, open);
	float th = mix(mix(0.05, UV2.x, o), 0.16 + UV2.x * 0.34, swept);
	float grown = max(0.03, mix(mix(0.35, 1.0, o), tail, is_tail));   // совсем схлопнуть нельзя: у пера нулевой длины нет площади
	th = mix(th, UV2.x, is_tail);
	long_ = grown;
	// крылья почти лежат: так их видно с игровой камеры, куда бы маг ни смотрел
	vec3 back = normalize(mix(vec3(0.0, -0.18, -0.98), vec3(0.0, -0.16, -1.0), max(swept, is_tail)));
	vec3 side = normalize(vec3(s, mix(0.32, 0.10, swept), 0.0));
	vec3 dir = back * cos(th) + side * sin(th);
	vec3 across = side * cos(th) - back * sin(th);
	vec3 root = mix(vec3(s * (0.10 + 0.52 * n * o * (1.0 - 0.45 * swept)), 0.06 + 0.16 * n * o * (1.0 - swept), -0.14 + 0.08 * n), vec3(s * 0.05, -0.42, -0.20), is_tail);
	float v = UV.y;
	float sway = sin(TIME * 9.0 + seed * 20.0 - v * 2.5) * 0.05 * v * v;
	vec3 p = root + dir * UV2.y * grown * v + across * ((UV.x - 0.5) * 0.46 + sway) + vec3(0.0, 0.16 * v * v * (1.0 - is_tail) * (1.0 - swept), 0.0);
	VERTEX = p;
	NORMAL = normalize(cross(dir, across));
}
void fragment() {
	float x = abs(UV.x - 0.5) * 2.0;
	float v = UV.y;
	float leaf = smoothstep(-0.05, 0.30, v) * pow(max(0.0, 1.0 - v), 0.55) * 1.15;
	// бородки пера: косые зубцы по краю
	float barb = abs(fract(v * 7.0 - x * 0.9 + seed * 3.0) - 0.5) * 0.36 * x;
	float n = texture(noise_tex, vec2(UV.x * 0.35 + seed * 5.0, v * 0.55 - TIME * 1.1)).r;
	float body = leaf - x * 0.95 - barb + (n - 0.5) * (0.25 + 0.75 * v) - (1.0 - fade) * 1.3;
	float a = smoothstep(0.0, 0.14, body) * smoothstep(0.0, 0.06, v) * smoothstep(0.02, 0.2, long_);
	float quill = smoothstep(0.16, 0.02, x) * (1.0 - v);
	float heat = clamp(body * 1.05 + 0.22 + quill * 0.45 - v * 0.38, 0.0, 1.0);
	vec3 col = mix(cool, mid, smoothstep(0.02, 0.38, heat));
	col = mix(col, hot, smoothstep(0.42, 0.95, heat));
	ALBEDO = col * energy * a;
	ALPHA = a * 0.82;
}
