shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// Рассечение: тонкая щель, сходящая на нет к концам. UV.x вдоль линии, UV.y поперёк.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 color : source_color = vec3(0.62, 1.0, 0.86);
uniform float open = 1.0;     // докуда дошла от середины к концам
uniform float thick = 1.0;    // 0 волосок, 1 во всю ширину
uniform float up = 0.0;       // 1 стоячий лист: низ яркий, верх рвётся на полосы
uniform float fade = 1.0;
uniform float energy = 4.0;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float along = abs(p.x) / max(open, 0.001);
	float lens = max(0.0, 1.0 - along * along);
	float w = lens * thick + 0.001;
	float slit = smoothstep(w, w * 0.25, abs(p.y));
	float core = smoothstep(w * 0.45, 0.0, abs(p.y));
	float y = 1.0 - UV.y;
	float n = texture(noise_tex, vec2(UV.x * 5.0, 0.23)).r;
	float high = lens * (0.25 + 0.95 * smoothstep(0.35, 0.75, n)) + 0.001;
	float sheet = smoothstep(high, high * 0.15, y) * (0.25 + 0.75 * smoothstep(0.45, 0.66, n));
	ALBEDO = mix(color, vec3(1.0), mix(core * 0.8, pow(max(1.0 - y, 0.0), 3.0) * 0.7, up)) * energy;
	ALPHA = clamp(mix(slit, sheet, up) * fade, 0.0, 1.0);
}
