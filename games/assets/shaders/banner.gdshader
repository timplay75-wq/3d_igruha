shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled;
// Знамя: ткань колышется, цвет и знак зависят от хозяина. mine: 0 чужое, красное с пламенем, 1 своё, синее со звездой; между ними новое ползёт сверху вниз.
// Знак и кайма считаются от верха полотнища в метрах, поэтому нужен его размер. В цвете вершины: g оттенок пополам; b сколько от верха, 0..1.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec2 size = vec2(1.0, 1.75);
uniform float mine = 0.0;
uniform float gone = 0.0;
const float TAIL = 0.28;                      // вырез снизу
varying vec3 world;
varying vec2 at;                              // от середины верха: вправо и вниз
varying float down;
varying float shade;
float fill(float d) { return smoothstep(-0.6, 0.6, d / max(fwidth(d), 0.0001)); }
// язык пламени: снизу круглый, кверху сходится и загибается. Больше нуля внутри
float tongue(vec2 p, float r, float h, float bend) {
	float k = clamp(p.y / h, 0.0, 1.0);
	p.x -= bend * k * k;
	float w = p.y < 0.0 ? sqrt(max(0.0, r * r - p.y * p.y)) - step(r, -p.y) * (-p.y - r) : r * pow(1.0 - k, 0.72) - step(h, p.y) * (p.y - h);
	return w - abs(p.x);
}
float flame(vec2 p) {
	float a = tongue(p - vec2(0.0, -0.42), 0.40, 1.42, 0.20);
	a = max(a, tongue(p - vec2(-0.34, -0.34), 0.24, 0.86, -0.20));
	a = max(a, tongue(p - vec2(0.36, -0.38), 0.22, 0.72, 0.20));
	return min(a, -tongue(p - vec2(0.02, -0.50), 0.17, 0.62, -0.10));
}
float star(vec2 p) {
	vec2 q = abs(p);
	float a = 0.92 - pow(pow(q.x * 1.18, 0.58) + pow(q.y * 0.88, 0.58), 1.0 / 0.58);
	float r = length(p);
	float ring = 0.050 - abs(r - 0.66);
	return max(min(a, r - 0.13), min(ring, 0.30 - 1.6 * min(q.x, q.y) + r - 0.40));
}
void vertex() {
	vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(1.0 / 2.2));
	shade = c.g * 2.0;
	down = c.b;
	at = vec2(VERTEX.x, -VERTEX.y);
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float s = sin(TIME * 1.7 + w.x * 2.1 + w.z * 1.3 - down * 4.0) * 0.6 + sin(TIME * 2.9 + w.x * 3.7 - down * 6.0) * 0.4;
	VERTEX.z += (s * 0.5 + 0.5) * 0.14 * down * down;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float n = texture(noise_tex, world.xy * 0.7 + world.zz * 0.4).r;
	if (gone > 0.0 && smoothstep(0.15, 0.85, n) < gone * 1.02) discard;
	float half_ = size.x * 0.5;
	float side = abs(at.x);
	// до края ткани: бока, верх и вырез внизу
	float rim_at = min(min(half_ - side, at.y), size.y - TAIL * (1.0 - side / half_) - at.y);
	float edge = max(fill(size.x * 0.075 - rim_at), fill(size.x * 0.012 - abs(rim_at - size.x * 0.115)));
	vec2 p = vec2(at.x, size.y * 0.45 - at.y) / (size.x * 0.40);
	float foe_mark = fill(flame(p * 1.05));
	float own_mark = fill(star(p * 0.92));
	vec3 foe = mix(mix(vec3(0.27, 0.022, 0.030), vec3(0.50, 0.30, 0.08), foe_mark), vec3(0.40, 0.235, 0.065), edge);
	vec3 own = mix(mix(vec3(0.018, 0.075, 0.30), vec3(0.40, 0.62, 0.95), own_mark), vec3(0.24, 0.36, 0.56), edge);
	float line = mine * 1.35 - 0.17 + (n - 0.5) * 0.18;
	float k = step(down, line);
	float rim = mine > 0.0 && mine < 1.0 ? smoothstep(0.11, 0.0, abs(down - line)) : 0.0;
	ALBEDO = mix(foe, own, k) * shade * (0.85 + 0.3 * n);
	EMISSION = vec3(0.25, 0.6, 1.6) * rim * 2.2 + own * own_mark * k * 0.35;
	ROUGHNESS = 1.0;
}
