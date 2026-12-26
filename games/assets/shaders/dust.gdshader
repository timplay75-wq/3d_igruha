shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
// Клуб пыли или дыма.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 color : source_color = vec3(0.30, 0.29, 0.28);
uniform float opacity = 0.35;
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
	float r = length(UV * 2.0 - 1.0);
	float n = texture(noise_tex, UV * 0.4 + vec2(rnd * 5.1, rnd * 2.3)).r;
	float a = smoothstep(1.0, 0.25, r + (n - 0.5) * 0.9);
	ALBEDO = color * (0.75 + 0.5 * n) * COLOR.rgb;
	ALPHA = a * opacity * COLOR.a * (1.0 - age) * smoothstep(0.0, 0.08, age);
}
