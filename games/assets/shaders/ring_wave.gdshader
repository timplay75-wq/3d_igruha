shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// Огненное кольцо на земле. Пока маг набирает огонь, обод показывает, докуда оно достанет, а жар полосами стекается к середине.
// Потом тот же круг рисует черту бегущего вала и остывающий камень за ним.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 color : source_color = vec3(1.0, 0.35, 0.06);
uniform vec3 hot : source_color = vec3(1.0, 0.75, 0.4);
uniform float teeth = 1.0;     // зубцы наружу: сюда ударит. У круга, который героя не ранит, их нет
uniform float radius = 5.5;
uniform float margin = 0.4;
uniform float pull = 0.0;      // 0..1 сколько набрал
uniform float front = -1.0;    // где вал, метров; меньше нуля: ещё не побежал
uniform float fade = 1.0;
uniform float energy = 2.4;
uniform vec2 holes[8];          // лёд пробил вал: угол и половина ширины
uniform int hole_n = 0;
const float PI2 = 6.28318;
float line(float d, float w) { return smoothstep(w, w * 0.35, abs(d)); }
float rnd(float x) { return fract(sin(x * 91.7) * 4375.5); }
void fragment() {
	vec2 p = (UV * 2.0 - 1.0) * (radius + margin);
	float r = length(p);
	float a = atan(p.y, p.x) / PI2 + 0.5;
	float waits = step(front, 0.0);
	// обод и зубцы наружу: сюда и побежит
	float before = mix(1.0 - smoothstep(-0.4, 0.3, front - r), 1.0, waits);
	float rim = line(r - radius + 0.05, 0.075);
	float s = abs(fract(a * 24.0) - 0.5) * r * PI2 / 24.0;
	float deep = r - (radius - 0.62);
	float tooth = step(0.0, deep) * step(deep, 0.42) * smoothstep(0.03, -0.01, s - (0.22 - deep * 0.52));
	// жар стекается: у каждой полоски свой сдвиг и своя скорость
	float cell = floor(a * 58.0);
	float across = abs(fract(a * 58.0) - 0.5) * r * PI2 / 58.0;
	float tail = fract(r / 2.4 + TIME * (2.2 + 1.4 * rnd(cell)) + rnd(cell + 7.0));
	float wide = 0.055 * (1.0 - tail * 1.5);
	float streak = smoothstep(wide, wide * 0.3, across) * step(tail, 0.6) * pow(max(0.0, 1.0 - tail), 1.6) * smoothstep(0.35, 0.9, r) * smoothstep(radius, radius * 0.6, r);
	float closing = line(r - mix(radius, 0.5, pow(max(0.0, pull), 1.25)), 0.05 + 0.16 * pull);
	float heat = exp(-r * 1.7) * pull * pull * 1.4;
	float gather = waits * (streak * (0.5 + 0.5 * pull) + closing * 0.8 + heat);
	// вал и то, что он оставил
	float n = texture(noise_tex, p * 0.30).r;
	float behind = front - r;
	float vein = smoothstep(0.060, 0.012, abs(n - 0.55));
	float wake = step(0.0, behind) * exp(-behind * 0.55) * (vein * 0.75 + 0.35 * exp(-behind * 1.6)) * smoothstep(radius, radius - 0.5, r);
	float edge = line(behind - 0.02, 0.09) * (0.35 + 0.65 * smoothstep(0.35, 0.65, texture(noise_tex, vec2(a * 5.0, TIME * 0.7)).g));
	float v = (rim * 0.9 + tooth * 0.55 * teeth) * before + gather + (1.0 - waits) * (wake + edge);
	float turn = atan(p.y, p.x);
	for (int i = 0; i < hole_n; i++) v *= smoothstep(holes[i].y * 0.75, holes[i].y, abs(mod(turn - holes[i].x + 9.42478, 6.28318) - 3.14159));
	ALBEDO = mix(color, hot, clamp(edge * (1.0 - waits) * 0.45 + heat * 0.6 + pull * pull * waits * 0.3, 0.0, 1.0)) * energy;
	ALPHA = clamp(v, 0.0, 1.0) * fade * step(r, radius + 0.04);
}
