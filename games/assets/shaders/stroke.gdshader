shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled;
// Росчерк ветра: от начала до конца проносится острая голова, за ней сужается рассечённый воздух и рвётся на струи. Начало тает первым: видно, куда летело.
// Сетка: полоса 1×1, UV.x вдоль пути, UV.y поперёк. Ширину откладываем поперёк взгляда, поэтому ребром росчерк не встаёт. Ось X узла: куда летит, Y: куда выгнут.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 color : source_color = vec3(0.62, 1.0, 0.86);
uniform vec3 bright : source_color = vec3(0.95, 1.0, 0.98);   // самое яркое место: у ветра белое, у огня жёлтое
uniform float t = 0.0;        // секунд с тех пор, как голова сорвалась с места. Меньше нуля: ещё не летит
uniform float rush = 0.08;    // за столько она проносится до конца
uniform float stay = 0.34;    // и столько тает след
uniform float far = 6.0;      // длина, м
uniform float wide = 0.8;     // ширина в самом толстом месте, м
uniform float bend = 0.3;     // насколько выгнут, м
uniform float nose = 1.6;     // длина острия, м
uniform float own = 0.0;      // свой рисунок струй у каждого
uniform float energy = 2.6;
const float PAD = 0.10;       // запас полосы снаружи от режущего края, м
varying float px;             // сколько метров в одной точке экрана: край не бывает тоньше неё
void vertex() {
	float b = UV.x * 2.0 - 1.0;
	vec3 way = normalize(MODEL_MATRIX[0].xyz);
	vec3 lean = normalize(MODEL_MATRIX[1].xyz);
	vec3 at = MODEL_MATRIX[3].xyz + way * b * 0.5 * far + lean * bend * (0.4 - b * b);
	vec3 to_cam = CAMERA_POSITION_WORLD - at;
	px = length(to_cam) * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	vec3 side = normalize(cross(way * far - lean * bend * 4.0 * b, to_cam));
	side *= dot(side, lean) < 0.0 ? -1.0 : 1.0;                          // режущий край всегда с выпуклой стороны
	float k = clamp((t - UV.x * rush) / stay, 0.0, 1.0);
	at += side * (wide * 0.32 + PAD - UV.y * (wide + PAD * 2.0) + 0.10 * k * sin(UV.x * far * 1.7 + own * 40.0 - t * 9.0));   // остывший след колышется
	at += normalize(to_cam) * 0.5;                                       // чуть ближе к камере: ложится поверх того, кого рассёк
	MODELVIEW_MATRIX = VIEW_MATRIX;
	VERTEX = at;
}
void fragment() {
	float x = UV.x * far;
	float behind = clamp(t / rush, 0.0, 1.0) * far - x;                  // метров до головы
	float age = t - UV.x * rush;
	float k = clamp(age / stay, 0.0, 1.0);                               // 0 только что рассекло, 1 растаяло
	float gone = clamp((t - rush * 0.5) / stay, 0.0, 1.0);               // сколько от начала уже съедено
	float start = smoothstep(gone * 0.95 - 0.10, gone * 0.95 + 0.55, UV.x);
	float y = UV.y * (wide + PAD * 2.0) - PAD;                           // 0 режущий край, дальше внутрь
	float w = wide * pow(clamp(behind / nose, 0.0, 1.0), 0.65) * start * mix(1.0, 0.5, k);
	float q = y / max(w, 0.001);
	// струи прямые и тонкие, к концам сходятся вместе с росчерком, рвутся каждая в свой миг
	float n = texture(noise_tex, vec2(q * 1.1 + own, x * 0.010 + own * 3.1)).r;
	float torn = texture(noise_tex, vec2((x - age * 7.0) * 0.07 + own * 1.7, q * 0.9 + own)).r;
	float whole = smoothstep(k * 1.25 - 0.30, k * 1.25 + 0.05, torn);
	float line = smoothstep(0.36, 0.62, n);
	float out_ = smoothstep(-px * 1.5, 0.0, y);
	float inside = out_ * smoothstep(1.0, 0.7, q);
	float edge = smoothstep(max(0.09 * wide, px * 1.8), 0.0, y) * out_;
	float fresh = exp(-k * 3.5);
	float tip = exp(-max(behind, 0.0) * 1.3) * smoothstep(rush + 0.04, rush, t);
	float body = mix(0.22, 1.0, line) * (1.0 - q * 0.65) * inside;
	float a = clamp(body * mix(0.55, 1.0, fresh) + edge + tip * inside, 0.0, 1.0) * whole * smoothstep(0.0, 0.15, start) * pow(1.0 - k, 1.3) * step(0.0, behind) * step(0.0, age);
	float hot = clamp((edge + line * 0.5 * (1.0 - q)) * fresh + tip, 0.0, 1.0);
	ALBEDO = mix(color, bright, hot * 0.70) * energy * mix(0.40, 1.0, max(fresh, tip)) * a;
	ALPHA = a * 0.5;
}
