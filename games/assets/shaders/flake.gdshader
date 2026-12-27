shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// Снежинка: шесть лучей с усиками, лицом к камере, медленно крутится. Издалека это просто светлая точка.
uniform vec3 color : source_color = vec3(0.85, 0.95, 1.0);
uniform float energy = 2.0;
varying float age;
varying float rnd;
void vertex() {
	age = INSTANCE_CUSTOM.y;
	rnd = fract(float(INSTANCE_ID) * 0.61803);
	float a = rnd * 6.283 + TIME * mix(-1.6, 1.6, fract(rnd * 7.0));
	mat4 w = mat4(normalize(INV_VIEW_MATRIX[0]), normalize(INV_VIEW_MATRIX[1]), normalize(INV_VIEW_MATRIX[2]), MODEL_MATRIX[3]);
	w = w * mat4(vec4(cos(a), -sin(a), 0.0, 0.0), vec4(sin(a), cos(a), 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	float s = length(MODEL_MATRIX[0].xyz);
	w[0].xyz *= s; w[1].xyz *= s; w[2].xyz *= s;
	MODELVIEW_MATRIX = VIEW_MATRIX * w;
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float s = 1.04720;
	float a = mod(atan(p.y, p.x), s) - s * 0.5;
	vec2 q = vec2(cos(a), abs(sin(a))) * r;       // один луч, остальные пять такие же
	float ray = smoothstep(0.10, 0.03, q.y) * step(q.x, 0.92);
	float barb = smoothstep(0.07, 0.02, abs(q.y - (q.x - 0.45) * 0.9)) * step(0.45, q.x) * step(q.x, 0.72);
	float core = smoothstep(0.30, 0.0, r);
	ALBEDO = mix(color, vec3(1.0), core) * energy;
	ALPHA = clamp(max(max(ray, barb), core) + 0.25 * smoothstep(0.6, 0.0, r), 0.0, 1.0) * smoothstep(1.0, 0.9, r) * COLOR.a * smoothstep(0.0, 0.15, age) * smoothstep(1.0, 0.7, age);
}
