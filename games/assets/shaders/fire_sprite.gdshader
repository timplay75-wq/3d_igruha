shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled;
// Частица огня: белое ядро, оранжевое тело, тёмный дым в конце жизни. Рвётся шумом, поэтому языки не повторяются.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 hot : source_color = vec3(1.0, 0.86, 0.48);
uniform vec3 mid : source_color = vec3(1.0, 0.36, 0.05);
uniform vec3 cool : source_color = vec3(0.55, 0.05, 0.01);
uniform float energy = 3.2;
uniform float smoke = 0.30;
uniform float softness = 0.35;
varying float age;
varying float rnd;
void vertex() {
	age = INSTANCE_CUSTOM.y;
	rnd = fract(float(INSTANCE_ID) * 0.61803);
	float a = INSTANCE_CUSTOM.x + rnd * 6.283;
	mat4 w = mat4(normalize(INV_VIEW_MATRIX[0]), normalize(INV_VIEW_MATRIX[1]), normalize(INV_VIEW_MATRIX[2]), MODEL_MATRIX[3]);
	w = w * mat4(vec4(cos(a), -sin(a), 0.0, 0.0), vec4(sin(a), cos(a), 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	float s = length(MODEL_MATRIX[0].xyz);
	w[0].xyz *= s; w[1].xyz *= s; w[2].xyz *= s;
	MODELVIEW_MATRIX = VIEW_MATRIX * w;
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	vec2 o = vec2(rnd * 7.3, rnd * 3.7);
	float n = texture(noise_tex, UV * 0.42 + o + vec2(0.0, TIME * 0.45)).r;
	float n2 = texture(noise_tex, UV * 1.1 - o.yx + vec2(TIME * 0.3, TIME * 0.9)).g;
	float body = 1.0 - r + (n - 0.5) * 1.15 + (n2 - 0.5) * 0.35;
	float cut = mix(0.10, 0.92, age * age);
	float a = smoothstep(cut, cut + 0.22, body) * smoothstep(1.0, 0.7, r);
	float heat = clamp((body - cut) * 1.5 * (1.0 - age * 0.85), 0.0, 1.0);
	vec3 col = mix(cool, mid, smoothstep(0.02, 0.42, heat));
	col = mix(col, hot, smoothstep(0.42, 0.95, heat));
	float fire = a * (1.0 - smoothstep(0.5, 0.92, age));
	float smk = a * smoothstep(0.35, 0.75, age) * smoke * (1.0 - smoothstep(0.8, 1.0, age));
	// мягкое касание пола и стен
	float d = texture(depth_tex, SCREEN_UV).r;
	vec4 vp = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
	float soft = clamp((VERTEX.z - vp.z / vp.w) / softness, 0.0, 1.0);
	fire *= soft; smk *= soft;
	ALBEDO = (col * energy * fire + vec3(0.015, 0.014, 0.016) * smk) * COLOR.rgb * COLOR.a;
	ALPHA = clamp(smk + fire * 0.30, 0.0, 1.0) * COLOR.a;
}
