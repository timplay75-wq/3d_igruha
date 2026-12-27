shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// Взмах: по дуге проходит режущий край, за ним гаснет рассечённый воздух. UV.x вдоль дуги, UV.y: 0 внешний край, 1 у самого мага.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 color : source_color = vec3(0.62, 1.0, 0.86);
uniform float head = 1.0;     // докуда дошёл край, 0..1
uniform float fade = 1.0;
uniform float energy = 3.0;
void fragment() {
	float back = head - UV.x;
	float tail = step(0.0, back) * exp(-back * 1.5);
	float lip = smoothstep(0.05, 0.0, back) * step(0.0, back) * pow(max(1.0 - UV.y, 0.0), 0.6);
	float edge = smoothstep(0.09, 0.0, UV.y);
	// царапины идут по кругу
	float n = texture(noise_tex, vec2(UV.y * 2.6, 0.3 + UV.x * 0.05)).r;
	float line = smoothstep(0.54, 0.70, n) * pow(max(1.0 - UV.y, 0.0), 1.3);
	float ends = smoothstep(0.0, 0.10, UV.x) * smoothstep(1.0, 0.90, UV.x);
	float a = ((edge + line * 0.55 + 0.10 * (1.0 - UV.y)) * tail + lip) * ends * fade;
	ALBEDO = mix(color, vec3(1.0), clamp(edge * tail * 0.7 + lip, 0.0, 1.0)) * energy;
	ALPHA = clamp(a, 0.0, 1.0);
}
