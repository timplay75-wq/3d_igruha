shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// Закрученный воздух: трубка от хвоста вперёд (-Z), по ней винтом бегут полосы. Сетка: цилиндр высотой 1.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 color : source_color = vec3(0.62, 1.0, 0.86);
uniform float far = 1.0;      // длина, м
uniform float wide = 0.3;     // радиус у хвоста
uniform float nose = 0.0;     // 1 сходится вперёд в остриё, 0 ровная, -1 сходится назад в хвост
uniform float turns = 0.8;    // витков на метр
uniform float spin = 9.0;     // оборотов в секунду
uniform float turned = 0.0;   // на сколько оборотов уже повёрнуто: когда скорость меняется, крутят этим, а spin ноль
uniform float loose = 0.0;    // 0 тугая, 1 расплелась
uniform float solid = 0.0;    // 1 сплошная, без полос, к краям тает
uniform float torn = 0.3;     // насколько полосы рваные
uniform float fade = 1.0;
uniform float energy = 3.0;
varying float k;
void vertex() {
	k = VERTEX.y + 0.5;
	float a = UV.x * TAU;
	float cone = pow(max(0.0, nose > 0.0 ? 1.0 - k : k), 0.8);
	float r = wide * mix(1.0, cone, abs(nose)) * (1.0 + loose * 2.4);
	VERTEX = vec3(cos(a) * r, sin(a) * r, -k * far);
	NORMAL = vec3(cos(a), sin(a), 0.0);
}
void fragment() {
	float n = texture(noise_tex, vec2(UV.x + k * far * 0.13, k * far * 0.21 - TIME * 0.7)).r;
	float s = abs(fract(UV.x * 2.0 + k * far * turns - TIME * spin - turned) - 0.5) * 2.0;
	float line = smoothstep(0.66 + 0.12 * loose, 0.95, s) * mix(1.0, smoothstep(0.28, 0.60, n), torn + 0.5 * loose);
	float soft = pow(abs(dot(normalize(NORMAL), VIEW)), 1.8);
	float a = mix(line + 0.03, soft, solid) * mix(smoothstep(0.0, mix(0.12, 0.45, max(0.0, nose)), k), k * k, max(0.0, -nose)) * fade;
	ALBEDO = mix(color, vec3(1.0), clamp(line * line * 0.35 + solid * 0.25, 0.0, 1.0)) * energy;
	ALPHA = clamp(a, 0.0, 1.0);
}
