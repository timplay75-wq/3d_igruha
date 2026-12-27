shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// Хвост мана-снаряда: лента вдоль полёта, всегда развёрнута к камере. Локальная -Z вперёд.
uniform vec3 color : source_color = vec3(0.25, 0.7, 1.0);
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform float energy = 4.0;
void vertex() {
	vec3 dir = normalize(MODEL_MATRIX[2].xyz);
	vec3 at = MODEL_MATRIX[3].xyz;
	vec3 side = normalize(cross(dir, CAMERA_POSITION_WORLD - at));
	vec3 wp = at + dir * VERTEX.z * length(MODEL_MATRIX[2].xyz) + side * VERTEX.x * length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX;
	VERTEX = wp;
}
void fragment() {
	float x = abs(UV.x * 2.0 - 1.0);
	float t = UV.y;                       // 0 голова, 1 конец хвоста
	float n = texture(noise_tex, vec2(UV.x * 0.4, t * 0.7 - TIME * 3.0)).r;
	float w = mix(1.0, 0.25, t);
	float a = smoothstep(w, w * 0.2, x) * pow(max(1.0 - t, 0.0), 1.6) * smoothstep(0.0, 0.05, t);
	a *= mix(1.0, n * 1.7, smoothstep(0.1, 0.7, t));
	float core = smoothstep(0.35, 0.0, x) * (1.0 - t);
	ALBEDO = mix(color, vec3(1.0), core * 0.8) * energy;
	ALPHA = clamp(a, 0.0, 1.0);
}
