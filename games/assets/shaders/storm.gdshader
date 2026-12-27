shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled;
// Ураган: прозрачная стена ветра вокруг мага, по ней бегут косые полосы. Дальняя половина видна хорошо, ближняя едва: бойцов за ней не закрывает.
// Сетка: труба радиусом 1 и высотой 1. UV.x по кругу, UV.y: 0 у земли, 1 верх.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 color : source_color = vec3(0.62, 1.0, 0.86);
uniform vec3 bright : source_color = vec3(0.95, 1.0, 0.98); // самые яркие полосы
uniform float turned = 0.0;      // сколько оборотов уже сделала
uniform float grow = 1.0;        // раскрутка: чем больше, тем гуще полосы
uniform float near = 0.16;       // сколько остаётся от ближней половины
uniform float flare = 0.20;      // на сколько верх шире низа
uniform float energy = 1.0;
uniform float fade = 1.0;
varying float face;              // 1 эта часть стены ближе всего к камере, -1 дальше всего
void vertex() {
	vec2 way = normalize((MODEL_MATRIX * vec4(VERTEX.x, 0.0, VERTEX.z, 0.0)).xz + 1e-6);
	face = dot(way, normalize((CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz).xz));
	VERTEX.xz *= 1.0 + flare * UV.y * UV.y;
	float a = turned * 6.2832 * 0.6 + UV.y * 2.6;
	VERTEX.xz += vec2(cos(a), sin(a)) * 0.05 * UV.y;
}
void fragment() {
	float up = clamp(UV.y, 0.0, 1.0);                          // на ребре трубы UV уходит далеко за край, и подошва вспыхивала белым шаром
	float x = UV.x + turned;
	float n = texture(noise_tex, vec2(x * 2.0 + up * 0.30, up * 1.5)).r * 0.55 + texture(noise_tex, vec2(x * 5.0 + up * 0.70, up * 3.6 + 0.37)).g * 0.45;
	float cut = mix(0.60, 0.47, grow);
	float line = smoothstep(cut, cut + 0.16, n);
	float hard = smoothstep(cut + 0.13, cut + 0.24, n);        // острые светлые полосы внутри мягких
	float body = line * smoothstep(0.0, 0.05, up) * pow(max(0.0, 1.0 - up), 0.9);
	float foot = exp(-up * 22.0) * (0.55 + 0.45 * line);       // яркая подошва: ровно до неё и достаёт
	float see = mix(1.0, near, smoothstep(-0.35, 0.55, face)) * fade;
	ALBEDO = (color * body * 0.75 + bright * body * hard * 0.9 + mix(color, bright, 0.35) * foot * 1.3) * energy * see;
	ALPHA = clamp(body * 0.30 + foot * 0.25, 0.0, 1.0) * see;
}
