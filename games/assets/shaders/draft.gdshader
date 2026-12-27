shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
// Сквозняк по земле: пыль с обеих сторон втекает дугами в линию, где сейчас ударит, и копится на ней, а после удара её раздаёт в стороны. Видно ровно от конца до конца.
// Сетка: плоскость 2×2, ось X вдоль линии, куда полетит росчерк.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 color : source_color = vec3(0.74, 0.84, 0.82);
uniform float far = 6.0;      // длина, м
uniform float wide = 1.2;     // с какого расстояния тянет, м
uniform float t = 0.0;        // 0 только повеяло, 1 ударило, 2 улеглось
uniform float opacity = 0.7;
uniform float ground[13];     // есть ли там земля: над пропастью пыли нет
void fragment() {
	float x = UV.x * far;
	float y = abs(UV.y * 2.0 - 1.0) * wide;                              // метров до линии
	float s = x + 0.50 * log(y + 0.05) + step(0.5, UV.y) * 3.7;          // своя струя: вдали идёт поперёк, у линии ложится вдоль неё
	float n = texture(noise_tex, vec2(s * 0.50, 0.21)).r;
	float run = texture(noise_tex, vec2(s * 0.23 + 0.4, log(y + 0.12) * 0.35 + t * 0.55)).r;
	float air = smoothstep(0.52, 0.72, n) * smoothstep(0.35, 0.60, run) * smoothstep(wide, wide * 0.15, y) * smoothstep(0.0, 0.25, t);
	float ends = smoothstep(0.0, 0.07, min(UV.x, 1.0 - UV.x));           // к концам линия сходит на остриё
	float after = max(t - 1.0, 0.0);
	float ridge = exp(-abs(y - after * 0.7) * mix(5.0, 11.0, min(t, 1.0)) / max(ends, 0.02)) * smoothstep(0.0, 0.7, t) * mix(1.0, smoothstep(0.3, 0.7, run), min(after * 3.0, 1.0));
	float i = UV.x * 12.0;
	float there = mix(ground[int(i)], ground[min(int(i) + 1, 12)], fract(i));
	ALBEDO = color;
	ALPHA = clamp(air * 0.8 * ends + ridge * 0.75, 0.0, 1.0) * there * (1.0 - after) * opacity;
}
