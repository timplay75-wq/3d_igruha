shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// Метка огненной полосы на земле: контур показывает точную зону, жар растёт от середины к краям, как потом побежит огонь.
// Плоскость 2 на 2 растянута до half + margin метров.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 color : source_color = vec3(1.0, 0.35, 0.06);
uniform vec2 half_size = vec2(3.0, 0.55);
uniform float margin = 0.12;
uniform float mid = 0.0;       // где вдоль полосы середина, метров от центра плоскости
uniform float fill = 0.0;      // 0..1 сколько прошло до вспышки
uniform float alpha = 1.0;
uniform float energy = 2.6;
float line(float d, float w) { return smoothstep(w, w * 0.35, abs(d)); }
void fragment() {
	vec2 p = (UV * 2.0 - 1.0) * (half_size + margin);
	vec2 q = abs(p) - half_size;
	float out_edge = max(q.x, q.y);                                  // 0 на контуре, меньше нуля внутри
	float rim = line(out_edge + 0.03, 0.045);
	float inner = line(out_edge + 0.15, 0.020);
	float along = p.x - mid;
	float far = p.x > mid ? half_size.x - mid : half_size.x + mid;
	float k = abs(along) / max(far, 0.01);                           // 0 середина, 1 край
	// стрелки бегут от середины к краям
	float run = abs(along) - TIME * 1.6 + abs(p.y) * 0.8;
	float arrow = smoothstep(0.10, 0.03, abs(fract(run / 0.75) - 0.5) * 0.75) * step(out_edge, -0.17);
	float n = texture(noise_tex, p * 0.45 + vec2(TIME * 0.05, TIME * 0.11)).r;
	float body = smoothstep(fill, fill - 0.18, k + (n - 0.5) * 0.25) * step(out_edge, 0.0) * (0.25 + 0.75 * n) * mix(0.35, 1.0, fill);
	float hot = smoothstep(0.72, 1.0, fill);
	float v = rim + inner * 0.6 + arrow * mix(0.35, 0.75, fill) + body * 0.85;
	ALBEDO = mix(color, vec3(1.0, 0.75, 0.4), hot * 0.6) * energy * (1.0 + hot);
	ALPHA = clamp(v, 0.0, 1.0) * alpha * step(out_edge, 0.03);
}
