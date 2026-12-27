shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// Холод вокруг ледяного луча: лента вдоль локальной +Z, повёрнута к камере. Сетка длиной 1, настоящая длина в far.
uniform vec3 color : source_color = vec3(0.55, 0.85, 1.0);
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform float energy = 1.6;
uniform float far = 9.0;
uniform float open = 0.0;                         // 1: луч ни во что не упёрся и тает в воздухе
varying float along;
void vertex() {
	vec3 dir = normalize(MODEL_MATRIX[2].xyz);
	along = VERTEX.z * far;
	vec3 at = MODEL_MATRIX[3].xyz + dir * along;
	vec3 side = normalize(cross(dir, CAMERA_POSITION_WORLD - at));
	VERTEX = at + side * VERTEX.x;
	MODELVIEW_MATRIX = VIEW_MATRIX;
}
void fragment() {
	float x = UV.x * 2.0 - 1.0;
	float r = abs(x);
	// вдоль луча рисунок вытянут: прямые морозные нити, а не языки пламени
	float hair = texture(noise_tex, vec2(x * 0.55, along * 0.022 - TIME * 0.42)).a;
	float cloud = texture(noise_tex, vec2(x * 0.10 + 0.3, along * 0.07 - TIME * 0.9)).r;
	float glow = pow(max(0.0, 1.0 - r), 2.6) * (0.45 + 0.55 * cloud);
	float line = smoothstep(0.62, 0.90, hair) * smoothstep(0.85, 0.15, r);
	float core = smoothstep(0.20, 0.0, r);
	float ends = smoothstep(0.0, 0.25, along) * mix(1.0, smoothstep(far, far - 2.4, along), open);
	ALBEDO = mix(color, vec3(1.0), line * 0.45 + core * 0.3) * energy;
	ALPHA = clamp(glow * 0.40 + line * 0.38 + core * 0.38, 0.0, 1.0) * ends;
}
