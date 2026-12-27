shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, diffuse_burley, specular_schlick_ggx, shadows_disabled;
// Прозрачный лёд: то, что внутри, видно, а рёбра и грани светлые. Каждая грань знает свою середину (UV, UV2.x) и своё число (UV2.y),
// поэтому глыба умеет трескаться и разлетаться кусками. COLOR.rgb: близость к трём рёбрам грани.
uniform vec3 color : source_color = vec3(0.55, 0.85, 1.0);
uniform float energy = 1.0;
uniform float body = 0.24;                        // насколько плотный
uniform float grow = 1.0;                         // докуда выросла снизу вверх, 0..1
uniform float tall = 2.2;
uniform float cracks = 0.0;                       // 0 цела, 1 вся в трещинах
uniform float burst = 0.0;                        // 0 цела, 1 куски разлетелись
uniform float force = 1.0;                        // насколько далеко летят куски, м
uniform float fade = 1.0;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
varying vec3 local;
varying float rnd;
vec2 hash2(vec2 p) { return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453); }
// Расстояние до ближайшей трещины: стык двух соседних кусков.
float split(vec2 x) {
	vec2 n = floor(x), f = fract(x), near = vec2(0.0), way = vec2(0.0);
	float best = 8.0;
	for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
		vec2 g = vec2(float(i), float(j)), r = g + hash2(n + g) - f;
		float d = dot(r, r);
		if (d < best) { best = d; way = r; near = g; }
	}
	best = 8.0;
	for (int j = -2; j <= 2; j++) for (int i = -2; i <= 2; i++) {
		vec2 g = near + vec2(float(i), float(j)), r = g + hash2(n + g) - f;
		if (dot(way - r, way - r) > 0.00001) best = min(best, dot(0.5 * (way + r), normalize(r - way)));
	}
	return best;
}
void vertex() {
	vec3 mid = vec3(UV, UV2.x);
	rnd = UV2.y;
	local = VERTEX;
	if (burst > 0.0) {
		vec3 off = VERTEX - mid;
		float a = burst * (2.0 + rnd * 6.0);
		vec3 ax = normalize(vec3(rnd - 0.45, fract(rnd * 7.3) - 0.5, fract(rnd * 13.7) - 0.5));
		off = off * cos(a) + cross(ax, off) * sin(a) + ax * dot(ax, off) * (1.0 - cos(a));
		vec3 out_ = normalize(vec3(mid.x, 0.05, mid.z));
		VERTEX = mid + off * (1.0 - burst * burst * 0.8) + out_ * burst * (0.6 + 0.8 * rnd) * force;
		VERTEX.y += (0.5 + 1.1 * rnd) * burst * force * 0.6 - 3.0 * burst * burst;
		VERTEX.y = max(VERTEX.y, 0.03);
	}
}
void fragment() {
	if (grow < 1.0 && local.y > grow * tall + (texture(noise_tex, local.xz * 0.7).r - 0.5) * 0.25) discard;
	vec3 n = cross(dFdx(VERTEX), dFdy(VERTEX));
	n = dot(n, n) > 1e-18 ? normalize(n) : VIEW;      // осколок ушёл в точку, граней уже нет: иначе белая вспышка
	n = dot(n, VIEW) < 0.0 ? -n : n;
	float fres = pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 2.5);
	// светлые рёбра: тонкая черта и мягкий отсвет от неё внутрь грани
	vec3 w = fwidth(COLOR.rgb);
	vec3 thin = smoothstep(w * 1.3 + 0.006, vec3(0.0), COLOR.rgb);
	vec3 soft = smoothstep(vec3(0.16), vec3(0.0), COLOR.rgb);
	float edge = max(thin.r, max(thin.g, thin.b));
	float haze = max(soft.r, max(soft.g, soft.b));
	vec2 at = local.xy * 0.6 + local.zy * vec2(0.6, 0.35);
	float cloud = texture(noise_tex, at * 0.55).r;
	float line = 0.0;
	if (cracks > 0.0) line = smoothstep(0.05, 0.012, split(at * 3.4)) * smoothstep(1.0 - cracks * 1.3, 1.15 - cracks * 1.3, cloud);
	vec3 white = mix(color, vec3(1.0), 0.7);
	// грани разные: одна почти чистая, соседняя мутная, иначе это пузырь, а не лёд
	float milk = smoothstep(0.35, 0.95, rnd) * 0.75 + 0.25 * cloud;
	NORMAL = n;
	ALBEDO = mix(color * 0.35, white, milk);
	ROUGHNESS = 0.10;
	SPECULAR = 0.85;
	EMISSION = (color * (0.05 + 0.40 * fres + 0.10 * milk) + white * (edge * 0.55 + haze * 0.05 + line * 1.5)) * energy;
	ALPHA = clamp(body * (0.55 + 1.1 * milk) + fres * 0.35 + edge * 0.55 + haze * 0.10 + line * 0.9 + burst * 0.3, 0.0, 0.95) * fade * (1.0 - smoothstep(0.75, 1.0, burst));
}
