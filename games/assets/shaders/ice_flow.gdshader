shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// Сердцевина ледяного луча: гранёные кристаллы один за другим летят вдоль +Z. Сетка из IceShotsFx: в UV2.x номер кристалла,
// в VERTEX форма вокруг его середины. За краем far их нет.
uniform vec3 color : source_color = vec3(0.55, 0.85, 1.0);
uniform float energy = 1.12;
uniform float far = 9.0;                          // длина луча, м
uniform float gap = 0.50;                         // расстояние между кристаллами
uniform float speed = 9.0;                        // м/с; быстрее нельзя: за кадр кристалл должен пройти меньше половины gap
uniform float thick = 1.0;
varying float deep;
float hash(float x) { return fract(sin(x * 91.17 + 3.1) * 43758.5453); }
void vertex() {
	float gone = TIME * speed / gap;
	float z = (UV2.x + fract(gone)) * gap;
	float id = mod(UV2.x - floor(gone), 512.0);
	float r = hash(id), a = hash(id + 7.0) * 6.283 + TIME * (r - 0.5) * 9.0;
	float k = thick * mix(0.75, 1.55, r) * smoothstep(0.0, 0.35, z) * smoothstep(far + 0.1, far - 0.5, z);
	vec3 v = VERTEX * vec3(k, k, mix(0.8, 1.3, hash(id + 3.0)) * step(z, far));
	v.xy = vec2(v.x * cos(a) - v.y * sin(a), v.x * sin(a) + v.y * cos(a));
	VERTEX = v + vec3((hash(id + 1.0) - 0.5) * 0.07, (hash(id + 2.0) - 0.5) * 0.07, z);
	deep = r;
}
void fragment() {
	vec3 n = cross(dFdx(VERTEX), dFdy(VERTEX));
	n = dot(n, n) > 1e-18 ? normalize(n) : VIEW;      // осколок ушёл в точку, граней уже нет: иначе белая вспышка
	n = dot(n, VIEW) < 0.0 ? -n : n;
	float lit = clamp(dot(n, normalize((VIEW_MATRIX * vec4(0.35, 0.8, 0.45, 0.0)).xyz)) * 0.6 + 0.4, 0.0, 1.0);
	ALBEDO = mix(color * vec3(0.16, 0.34, 0.62) * (0.8 + 0.6 * deep), mix(color, vec3(1.0), 0.5), lit * sqrt(lit)) * energy;
}
