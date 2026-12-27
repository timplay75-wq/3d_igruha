shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// Струи ветра, которые вьются вокруг прямой от начала вперёд (-Z). Сетка: несколько лент, UV.x вдоль, UV.y поперёк, UV2: своё начало и своя кривизна каждой.
// Ширину откладываем поперёк взгляда, поэтому лента не встаёт ребром. Тонкие струи яркие, широкие едва видны.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 color : source_color = vec3(0.62, 1.0, 0.86);
uniform float far = 1.0;      // длина, м
uniform float wide = 0.5;     // как далеко от прямой вьются
uniform float thin = 0.045;   // половина ширины струи, м
uniform float turns = 0.16;   // витков на метр
uniform float spin = 1.2;     // оборотов в секунду
uniform float loose = 0.0;    // 1 расплелись
uniform float gone = 0.0;     // какая доля от начала уже растаяла
uniform float fade = 1.0;
uniform float energy = 3.0;
varying float z;
varying float broad;
vec3 place(float at, vec2 own) {
	float a = TAU * (own.x + at * turns * mix(0.7, 1.35, own.y) + TIME * spin);
	float r = wide * mix(0.45, 1.05, own.y) * (0.85 + 0.25 * sin(at * 1.9 + own.x * 17.0)) * (1.0 + loose * mix(0.6, 1.9, own.y)) * smoothstep(-0.2, 0.9, at) * smoothstep(-0.2, 1.4, far - at);
	return vec3(cos(a) * r, sin(a) * r, -at);
}
void vertex() {
	z = UV.x * far;
	broad = smoothstep(0.50, 0.62, UV2.y);
	vec3 at = (MODEL_MATRIX * vec4(place(z, UV2), 1.0)).xyz;
	vec3 next = (MODEL_MATRIX * vec4(place(z + 0.06, UV2), 1.0)).xyz;
	vec3 to_cam = CAMERA_POSITION_WORLD - at;
	float slim = thin * mix(0.75, 3.6, broad) * (1.0 - 0.4 * loose);
	at += normalize(cross(next - at, to_cam) + 1e-7) * (UV.y * 2.0 - 1.0) * max(slim, length(to_cam) * 0.0011);
	MODELVIEW_MATRIX = VIEW_MATRIX;
	VERTEX = at;
}
void fragment() {
	float n = texture(noise_tex, vec2(z * 0.11 + UV2.x * 3.7, UV2.x * 5.1 + TIME * 0.35)).r;
	float across = 1.0 - abs(UV.y * 2.0 - 1.0);
	float along = smoothstep(gone, gone + 0.45, UV.x + 0.02) * smoothstep(1.0, 0.93, UV.x);
	float a = smoothstep(0.0, 0.7, across) * along * smoothstep(0.24 + 0.2 * loose, 0.52, n) * mix(1.0, 0.26, broad) * fade;
	ALBEDO = mix(color, vec3(1.0), smoothstep(0.55, 1.0, across) * 0.55 * (1.0 - loose) * (1.0 - broad)) * energy;
	ALPHA = clamp(a, 0.0, 1.0);
}
