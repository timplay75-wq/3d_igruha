shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// Ветряное лезвие: серп. UV.x вдоль дуги, UV.y: 0 режущий край, 1 хвост.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 color : source_color = vec3(0.62, 1.0, 0.86);
uniform float energy = 2.4;
uniform float fade = 1.0;
void fragment() {
	float tip = 1.0 - abs(UV.x * 2.0 - 1.0);
	float n = texture(noise_tex, vec2(UV.x * 1.4, UV.y * 0.25 - TIME * 2.2)).r;
	float edge = smoothstep(0.16, 0.0, UV.y);
	float body = pow(max(1.0 - UV.y, 0.0), 1.5) * (0.35 + n * 1.0);
	float a = (edge + body * 0.8) * smoothstep(0.0, 0.35, tip) * fade;
	ALBEDO = mix(color, vec3(1.0), edge * 0.75) * energy;
	ALPHA = clamp(a, 0.0, 1.0);
}
