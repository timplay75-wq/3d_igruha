shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// Мана-щит: пузырь из шестиугольников (сетку строит HexDome). UV.x: 0 на ребре ячейки, 1 в центре.
// COLOR.rgb нормаль ячейки, COLOR.a её случайное число.
uniform vec3 color : source_color = vec3(0.25, 0.7, 1.0);
uniform float strength = 1.0;     // мана: чем меньше, тем тоньше щит
uniform float raise = 1.0;        // 0..1 появление
uniform float shatter = 0.0;      // 0..1 разлёт осколков
uniform vec3 hit_dir[4];
uniform float hit_age[4];
varying float glow;
varying float rnd;
void vertex() {
	vec3 fn = normalize(COLOR.rgb * 2.0 - 1.0);
	rnd = COLOR.a;
	glow = 0.0;
	for (int i = 0; i < 4; i++) {
		float d = acos(clamp(dot(fn, hit_dir[i]), -1.0, 1.0));
		float off = (d - hit_age[i] * 5.0) * 2.6;
		float wave = exp(-off * off);
		glow += (wave * 1.2 + exp(-d * 3.0) * 1.8) * exp(-hit_age[i] * 5.0);
	}
	float open = smoothstep(rnd * 0.6, rnd * 0.6 + 0.4, raise);
	VERTEX += fn * (1.0 - open) * 0.5;
	VERTEX += fn * (shatter * (1.1 + rnd * 1.6)) + vec3(0.0, -shatter * shatter * 1.1, 0.0);
	glow *= open;
}
void fragment() {
	float e = UV.x;
	float w = fwidth(e);
	float line = smoothstep(w * 1.3 + 0.05, 0.0, e);
	vec3 n = normalize(NORMAL);
	float fres = pow(clamp(1.0 - abs(dot(n, VIEW)), 0.0, 1.0), 2.0);
	float flick = 0.5 + 0.5 * sin(TIME * (2.0 + rnd * 3.0) + rnd * 40.0);
	float s = mix(0.30, 1.0, strength);
	float v = line * (0.20 + fres * 0.7) * s + fres * 0.26 * s + flick * 0.035 * s + glow * (0.35 + line);
	v *= smoothstep(0.0, 0.3, raise) * (1.0 - shatter);
	v += line * shatter * (1.0 - shatter) * 3.0;
	ALBEDO = mix(color, vec3(1.0), clamp(glow * 0.35, 0.0, 0.7)) * 2.4;
	ALPHA = clamp(v, 0.0, 1.0);
}
