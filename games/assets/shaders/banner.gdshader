shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled;
// Знамя: ткань колышется, цвет зависит от хозяина. mine: 0 чужое, красное, 1 своё, синее; между ними новый цвет ползёт сверху вниз.
// В цвете вершины: r поле 0, знак 0.5, кайма 1; g оттенок пополам; b сколько от верха, 0..1. Модель хранит их как краску, поэтому возвращаем степенью.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float mine = 0.0;
uniform float gone = 0.0;
varying vec3 world;
varying float down;
varying float shade;
varying float kind;
vec3 dye(vec3 field, vec3 edge, vec3 mark, float what) { return what > 0.75 ? edge : (what > 0.25 ? mark : field); }
void vertex() {
	vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(1.0 / 2.2));
	kind = c.r;
	shade = c.g * 2.0;
	down = c.b;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float s = sin(TIME * 1.7 + w.x * 2.1 + w.z * 1.3 - down * 4.0) * 0.6 + sin(TIME * 2.9 + w.x * 3.7 - down * 6.0) * 0.4;
	VERTEX.z += (s * 0.5 + 0.5) * 0.14 * down * down;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float n = texture(noise_tex, world.xy * 0.7 + world.zz * 0.4).r;
	if (gone > 0.0 && smoothstep(0.15, 0.85, n) < gone * 1.02) discard;
	vec3 foe = dye(vec3(0.27, 0.022, 0.030), vec3(0.34, 0.20, 0.06), vec3(0.48, 0.31, 0.10), kind);
	vec3 own = dye(vec3(0.022, 0.085, 0.30), vec3(0.34, 0.38, 0.46), vec3(0.44, 0.60, 0.85), kind);
	float line = mine * 1.35 - 0.17 + (n - 0.5) * 0.18;
	float k = step(down, line);
	float rim = mine > 0.0 && mine < 1.0 ? smoothstep(0.11, 0.0, abs(down - line)) : 0.0;
	ALBEDO = mix(foe, own, k) * shade * (0.85 + 0.3 * n);
	EMISSION = vec3(0.25, 0.6, 1.6) * rim * 2.2;
	ROUGHNESS = 1.0;
}
