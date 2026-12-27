shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// Лёд: гранёный, тёмно-синий в глубине, светлый по краям. Трещины и таяние задаёт скилл.
uniform vec3 color : source_color = vec3(0.45, 0.80, 1.0);
uniform vec3 deep : source_color = vec3(0.05, 0.16, 0.34);
uniform float energy = 1.0;                       // насколько светится
uniform float cracks = 0.0;                       // 0 цел, 1 весь в трещинах
uniform float melt = 0.0;                         // 1: растаял, пропал целиком
uniform float size = 1.0;                         // во сколько раз крупнее рисунок трещин
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
varying vec3 local;
void vertex() { local = (MODEL_MATRIX * vec4(VERTEX, 0.0)).xyz; }
void fragment() {
	// грани считаем по самой поверхности: сетка гладкая, а лёд колотый
	vec3 n = cross(dFdx(VERTEX), dFdy(VERTEX));
	n = dot(n, n) > 1e-18 ? normalize(n) : VIEW;      // осколок ушёл в точку, граней уже нет: иначе белая вспышка
	n = dot(n, VIEW) < 0.0 ? -n : n;
	vec2 at = (local.xy * 0.55 + local.zy * 0.45) / size;
	float cloud = texture(noise_tex, at * 0.6).r;
	if (melt > 0.0) {
		float edge = cloud - melt * 1.15 + 0.05;
		if (edge < 0.0) discard;
		EMISSION += color * smoothstep(0.12, 0.0, edge) * 2.5;
	}
	float fres = pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 2.2);
	float lines = 1.0 - smoothstep(0.0, 0.035, abs(texture(noise_tex, at * 1.7 + 0.37).r - 0.5));
	float split = lines * smoothstep(0.15, 0.7, cracks + (cloud - 0.5) * 0.7) * step(0.01, cracks);
	NORMAL = n;
	ALBEDO = mix(deep, color, 0.35 + 0.45 * cloud * cloud + 0.35 * fres);
	ROUGHNESS = 0.18;
	SPECULAR = 0.65;
	EMISSION += color * (0.10 + 0.55 * fres + 0.12 * cloud) * energy + vec3(0.8, 0.95, 1.0) * split * 1.6 * energy;
}
