shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform;
// Язык пламени: стоит на земле лицом к камере, остриём кверху. Много их вместе: стена, след, горящая земля.
// INSTANCE_CUSTOM: зерно, когда занимается (доля от spread), рост и ширина в метрах.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 hot : source_color = vec3(1.0, 0.86, 0.48);
uniform vec3 mid : source_color = vec3(1.0, 0.36, 0.05);
uniform vec3 cool : source_color = vec3(0.55, 0.05, 0.01);
uniform float energy = 1.35;
uniform float now = 10.0;          // секунд с того мига, как занялась середина
uniform float spread = 0.0;        // за сколько огонь добегает до краёв
uniform float fade = 1.0;          // 1 горит, 0 погас
uniform float upto = 1.0;          // докуда огонь дошёл: языки дальше этой доли пути не занимаются
uniform float leap = 0.8;          // насколько выше взлетает, когда занимается
uniform vec3 lean = vec3(0.0);     // куда ветер клонит вершины, метров
uniform float burst = 0.0;         // и насколько они раскрыты наружу от center: венец взрыва
uniform vec3 center = vec3(0.0);
uniform float run = 0.0;           // на сколько метров языки убежали от center
uniform vec2 holes[8];             // лёд пробил вал: угол и половина ширины
uniform int hole_n = 0;
varying float seed;
varying float live;
void vertex() {
	seed = INSTANCE_CUSTOM.x;
	float t = now - INSTANCE_CUSTOM.y * spread;
	live = smoothstep(0.0, 0.09, t) * fade * step(INSTANCE_CUSTOM.y, upto);
	float turn = atan(MODEL_MATRIX[3].z - center.z, MODEL_MATRIX[3].x - center.x);
	for (int i = 0; i < hole_n; i++) if (abs(mod(turn - holes[i].x + 9.42478, 6.28318) - 3.14159) < holes[i].y) live = 0.0;
	float high = INSTANCE_CUSTOM.z * live * (1.0 + leap * exp(-max(t, 0.0) * 5.5)) * (0.86 + 0.14 * sin(TIME * (6.0 + seed * 5.0) + seed * 40.0));
	float wide = INSTANCE_CUSTOM.w * mix(0.55, 1.0, live);
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[2].xyz));
	vec3 up = normalize(mix(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[1].xyz, 0.45));
	float y = 1.0 - UV.y;
	vec3 out_ = MODEL_MATRIX[3].xyz - center; out_.y = 0.0;
	float far = length(out_);
	out_ /= max(far, 0.01);
	vec3 bow = lean + out_ * burst;
	vec3 at = MODEL_MATRIX[3].xyz + out_ * (run == 0.0 ? 0.0 : max(run, 0.12 - far));
	vec3 w = at + side * (UV.x - 0.5) * wide + up * (y * high - 0.06) + bow * y * y * live;
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
}
void fragment() {
	float y = 1.0 - UV.y;
	vec2 o = vec2(seed * 7.3, seed * 3.1);
	// чем выше, тем сильнее язык мотает
	float sway = (texture(noise_tex, o.yx + vec2(0.0, UV.y * 0.22 + TIME * 0.55)).g - 0.5) * 1.3 * y;
	float n = texture(noise_tex, o + vec2(UV.x * 0.30, UV.y * 0.42 + TIME * 0.80)).r;
	float x = abs((UV.x - 0.5) * 2.0 + sway);
	float shape = pow(max(0.0, 1.0 - y), 0.75) * smoothstep(-0.08, 0.26, y);      // капля: низ круглый, верх острый
	float body = shape * 0.80 - x + (n - 0.5) * (0.35 + 0.75 * y) - 0.35 * y * y * y;
	float a = smoothstep(0.0, 0.10, body) * smoothstep(0.0, 0.12, y) * smoothstep(1.0, 0.88, y) * smoothstep(1.0, 0.80, abs(UV.x * 2.0 - 1.0));
	float heat = clamp(body * 1.20 + 0.16 - y * 0.42, 0.0, 1.0);
	vec3 col = mix(cool, mid, smoothstep(0.02, 0.38, heat));
	col = mix(col, hot, smoothstep(0.42, 0.95, heat));
	ALBEDO = col * energy * a;
	ALPHA = a * 0.80;
}
