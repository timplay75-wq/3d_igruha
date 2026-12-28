shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// Купол маны: видно только край и бегущие по нему разводы, сквозь середину всё видно.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 color : source_color = vec3(0.35, 0.55, 1.0);
uniform float fade = 1.0;
uniform float luck = 0.0;
void fragment() {
	float edge = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	float n = texture(noise_tex, UV * vec2(4.0, 2.0) + vec2(luck, -TIME * 0.6)).r;
	float vein = smoothstep(0.10, 0.0, abs(n - 0.5)) * 0.5;
	ALBEDO = mix(color, vec3(1.0), pow(edge, 5.0) * 0.6) * 1.4;
	ALPHA = clamp(pow(edge, 3.0) * 0.75 + vein * pow(edge, 1.5) * 0.5, 0.0, 1.0) * fade;
}
