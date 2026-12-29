shader_type spatial;
render_mode cull_disabled, shadows_disabled;
// Бегущая вода: ручей, водопад, озеро на дне. UV.y вдоль течения в метрах, UV.x поперёк 0..1. COLOR.r: сколько воды видно, COLOR.g: сколько пены.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 deep : source_color = vec3(0.03, 0.10, 0.16);
uniform vec3 foam : source_color = vec3(0.45, 0.78, 1.0);
uniform float speed = 0.5;
uniform float glow = 0.22;
uniform float cover = 0.86;                       // сколько закрывает то, что под водой
uniform float ragged = 0.0;                       // рваные края: водопад не лента
uniform float across = 1.0;                       // во сколько раз чаще струи поперёк
void fragment() {
	vec2 u = vec2(UV.x * across, UV.y);
	float a = texture(noise_tex, vec2(u.x * 0.42, u.y * 0.11 - TIME * speed * 0.22)).r;
	float b = texture(noise_tex, vec2(u.x * 0.71 + 0.37, u.y * 0.19 - TIME * speed * 0.31)).r;
	float lines = pow(1.0 - min(abs(a - b) * 5.0, 1.0), 3.0);      // тонкие блики
	float bank = smoothstep(0.34, 0.5, abs(UV.x - 0.5));           // у берегов пены больше
	float f = clamp(lines * (0.16 + COLOR.g * 0.7) + COLOR.g * smoothstep(0.35, 0.75, a) * 1.2 + bank * b * 0.35 * lines, 0.0, 1.0);
	ALBEDO = mix(deep * (0.7 + 0.6 * a), foam * 0.8, f * 0.8);
	EMISSION = foam * f * glow + deep * 0.35;
	ROUGHNESS = mix(0.12, 0.6, f);
	SPECULAR = 0.6;
	float rim = 1.0;
	if (ragged > 0.0) {
		float edge = 0.5 - abs(UV.x - 0.5);
		float bite = texture(noise_tex, vec2(UV.x * 0.9 + 0.2, UV.y * 0.16 - TIME * speed * 0.16)).r;
		rim = smoothstep(0.0, 0.10, edge - (bite - 0.28) * ragged);
	}
	ALPHA = clamp(COLOR.r, 0.0, 1.0) * mix(cover, 1.0, f) * rim;
}
