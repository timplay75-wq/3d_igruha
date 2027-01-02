shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_always, shadows_disabled;
// Герой в мана-рывке: сквозь него видно, свои цвета уходят в синий, края светлее.
uniform vec3 color : source_color = vec3(0.2, 0.65, 1.0);
uniform float seen = 0.58;
void fragment() {
	vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	float edge = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.0);
	ALBEDO = mix(c * 1.3, color * 0.8, 0.45) + color * edge * 0.5;
	ALPHA = seen + 0.3 * edge;
}
