shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
// Раскол: от места удара камень трескается, как битое стекло, осколок за осколком: загорелся, остыл, трещины затянулись.
// Докуда волна дошла в каждую сторону, говорит скилл: за камнем трещин нет.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 color : source_color = vec3(0.55, 0.85, 1.0);
uniform float size = 8.0;                         // от середины листа до края, м
uniform float far = 7.0;                          // дальше этого волна не бежит, м
uniform float front = 0.0;                        // докуда добежала, м
uniform float fade = 1.0;                         // 1 свежие, 0 затянулись
uniform float luck = 0.0;
uniform float lanes[48];                          // где её держит камень, м
const float TURN = 6.2831853;
const float N = 19.0;                             // осколков по кругу: к краю они крупнее

vec2 rnd(vec2 c) { return fract(sin(vec2(dot(c, vec2(127.1, 311.7)), dot(c, vec2(269.5, 183.3)))) * 43758.5453); }

void fragment() {
	vec2 p = (UV * 2.0 - 1.0) * size;
	float r = length(p);
	float a = atan(p.y, p.x) / TURN + 0.5;
	int i = int(floor(a * 48.0)) % 48;
	float stone = min(lanes[i], lanes[(i + 1) % 48]);
	if (r > stone) discard;
	// к какому осколку ближе всего и насколько близко граница с соседним
	vec2 g = vec2(a * N, log(r + 0.35) * N / TURN);
	vec2 cell = floor(g);
	vec2 q = fract(g);
	float d1 = 9.0;
	float d2 = 9.0;
	vec2 s1 = vec2(0.0);
	vec2 s2 = vec2(0.0);
	vec2 mine = vec2(0.0);
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 c = cell + vec2(float(x), float(y));
		vec2 own = rnd(vec2(mod(c.x, N), c.y + luck * 40.0));
		vec2 to = vec2(float(x), float(y)) + own * 0.86 + 0.07 - q;
		float d = dot(to, to);
		if (d < d1) { d2 = d1; s2 = s1; d1 = d; s1 = to; mine = own; }
		else if (d < d2) { d2 = d; s2 = to; }
	}
	float mid = exp((g.y + s1.y) * TURN / N) - 0.35;          // на скольких метрах от удара середина осколка
	float behind = front - mid;                               // сколько метров назад до него дошло
	if (behind < 0.0 || mid > far - 0.7) discard;
	vec2 across = normalize(s2 - s1 + 1e-6);
	float gap = dot(0.5 * (s1 + s2), across) * TURN * (r + 0.35) / N;      // метров до трещины
	float main = across.x * across.x;                         // 1: трещина идёт от середины к краю, такие толще
	float hot = exp(-behind * 0.42);
	float left = smoothstep(0.0, 0.35, fade * 1.35 - mine.y * 0.35);
	float w = mix(0.035, 0.095, main) * mix(1.1, 0.6, r / far) * (0.4 + 0.6 * left) * (0.8 + 0.5 * hot);
	float line = smoothstep(w, w * 0.3, gap) * mix(0.55, 1.0, main);
	float deep = smoothstep(0.42, 0.02, gap) * 0.50;          // у трещины камень темнее: осколок просел
	float grain = texture(noise_tex, p * 0.35 + luck).b;
	float flash = exp(-behind * 1.9) * (0.45 + 0.55 * mine.x);
	float rime = hot * (0.05 + 0.26 * mine.x * mine.x) * (0.55 + 0.9 * grain);
	float plate = clamp(flash * 0.62 + rime, 0.0, 1.0);
	// снизу вверх: тень у трещины, сам осколок, трещина
	vec3 ice = mix(color, vec3(1.0), 0.18 * flash + 0.30 * grain) * (0.45 + 0.75 * flash);
	vec3 crack = mix(color, vec3(1.0), 0.12 + 0.60 * hot) * (0.65 + 2.0 * hot);
	vec3 sum = mix(mix(vec3(0.01, 0.025, 0.06) * deep, ice, plate), crack, line);
	float all = 1.0 - (1.0 - deep) * (1.0 - plate) * (1.0 - line);
	ALBEDO = sum / max(all, 0.001);
	ALPHA = all * left * smoothstep(stone, stone - 0.15, r);
}
