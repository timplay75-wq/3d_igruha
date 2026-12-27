shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// Метка столба огня на земле: контур показывает точную зону, заливка растёт к моменту взрыва.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 color : source_color = vec3(1.0, 0.35, 0.06);
uniform vec3 flare = vec3(1.0, 0.75, 0.4);   // во что уходит цвет, когда почти готово
uniform float fill = 0.0;      // 0..1 сколько осталось до взрыва
uniform float alpha = 1.0;
uniform float energy = 2.6;
const float PI2 = 6.28318;
float line(float d, float w) { return smoothstep(w, w * 0.35, abs(d)); }
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float out_ring = line(r - 0.94, 0.045);
	float in_ring = line(r - 0.72, 0.022);
	float spin = a + TIME * 0.9;
	float ticks = step(0.5, fract(spin / PI2 * 12.0)) * smoothstep(0.72, 0.74, r) * smoothstep(0.90, 0.88, r) * step(0.55, fract(r * 14.0 + floor(spin / PI2 * 12.0) * 0.37));
	float tri = 0.0;
	for (int k = 0; k < 2; k++) {
		float b = -TIME * 0.6 + float(k) * PI2 / 6.0;
		float s = PI2 / 3.0;
		float q = mod(a + b, s) - s * 0.5;
		tri = max(tri, line(r * cos(q) - 0.355, 0.018) * step(r, 0.72));
	}
	float n = texture(noise_tex, p * 0.5 + vec2(TIME * 0.05, TIME * 0.12)).r;
	float body = smoothstep(fill, fill - 0.12, r + (n - 0.5) * 0.16) * (0.25 + 0.75 * n) * mix(0.35, 1.0, fill);
	float hot = smoothstep(0.75, 1.0, fill);
	float v = out_ring * 1.0 + in_ring * 0.7 + ticks * 0.5 + tri * 0.6 + body * 0.8;
	ALBEDO = mix(color, flare, hot * 0.6) * energy * (1.0 + hot);
	ALPHA = clamp(v, 0.0, 1.0) * alpha * smoothstep(1.0, 0.985, r);
}
