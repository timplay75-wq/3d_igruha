shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// Снежинка: шесть лучей с веточками. Всегда лицом к камере, медленно вертится.
uniform vec3 color : source_color = vec3(0.75, 0.93, 1.0);
uniform float energy = 1.4;
varying float turn;
varying float fade;
void vertex() {
	turn = INSTANCE_CUSTOM.x + TIME * (0.4 + fract(INSTANCE_CUSTOM.x * 7.3));
	fade = COLOR.a;
	float size = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size, INV_VIEW_MATRIX[1] * size, INV_VIEW_MATRIX[2] * size, MODEL_MATRIX[3]);
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = mod(atan(p.y, p.x) + turn, 1.04720) - 0.52360;
	vec2 q = vec2(cos(a), abs(sin(a))) * r;
	float arm = 1.0 - smoothstep(0.03, 0.10, q.y);
	float twig = 1.0 - smoothstep(0.02, 0.08, abs(q.y - (q.x - 0.48) * 0.9)) ;
	twig *= step(0.48, q.x) * step(q.x, 0.76);
	float shape = max(arm * step(q.x, 0.92), twig) + 0.55 * (1.0 - smoothstep(0.0, 0.28, r));
	ALBEDO = color * energy;
	ALPHA = clamp(shape, 0.0, 1.0) * fade * (1.0 - smoothstep(0.80, 1.0, r));
}
