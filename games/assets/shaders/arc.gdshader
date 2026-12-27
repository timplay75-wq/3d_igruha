shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// След клинка: тонкий яркий край и лёгкая тень воздуха за ним. UV.x вдоль дуги, UV.y: 0 остриё, 1 рукоять.
uniform vec3 color : source_color = vec3(0.8, 0.88, 1.0);
uniform float head = 1.0;     // докуда дошёл клинок, 0..1
uniform float fade = 1.0;
uniform float energy = 2.0;
void fragment() {
	float back = head - UV.x;
	float on = step(0.0, back);
	float tail = on * exp(-back * 2.4);
	float edge = smoothstep(0.17, 0.02, UV.y) * tail;
	float body = pow(max(1.0 - UV.y, 0.0), 2.0) * tail * 0.26;
	float blade = on * smoothstep(0.06, 0.0, back) * (1.0 - UV.y * 0.8);
	float ends = smoothstep(0.0, 0.14, UV.x) * smoothstep(1.0, 0.93, UV.x);
	ALBEDO = mix(color, vec3(1.0), clamp(blade + edge * 0.3, 0.0, 1.0)) * energy;
	ALPHA = clamp((edge * 0.75 + body + blade * 0.7) * ends * fade, 0.0, 1.0);
}
