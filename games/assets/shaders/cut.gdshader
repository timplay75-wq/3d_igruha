shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// Рассечённый воздух за разрезом: веер тонких полос от руки до самой дуги. UV.x поперёк пути, UV.y вдоль: 0 у руки, 1 у дуги.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 color : source_color = vec3(0.62, 1.0, 0.86);
uniform float far = 1.0;         // сколько метров уже прошёл
uniform float wide_a = 0.5;      // половина ширины в начале и в конце
uniform float wide_b = 1.5;
uniform float fade = 1.0;
uniform float energy = 2.0;
void vertex() {
	float u = UV.x * 2.0 - 1.0;
	float w = mix(wide_a, wide_b, UV.y);
	VERTEX = vec3(u * w, 0.0, -UV.y * far + u * u * w * 0.42 * UV.y);
}
void fragment() {
	float u = abs(UV.x * 2.0 - 1.0);
	// царапины тонкие и прямые, у каждой своя длина
	float n = texture(noise_tex, vec2(UV.x * 7.0, 0.31)).r;
	float len = texture(noise_tex, vec2(UV.x * 5.0, 0.77)).g;
	float line = smoothstep(0.55, 0.72, n) * smoothstep(1.0 - len * 1.3, 1.0, UV.y);
	float a = (line * 0.55 + 0.16 * pow(max(UV.y, 0.0), 3.0)) * smoothstep(1.0, 0.92, u) * fade;
	ALBEDO = mix(color, vec3(1.0), line * 0.4 * UV.y) * energy;
	ALPHA = clamp(a, 0.0, 1.0);
}
