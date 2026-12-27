shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// Мягкий светящийся шарик, всегда лицом к камере.
uniform vec3 color : source_color = vec3(0.3, 0.7, 1.0);
uniform float energy = 2.0;
uniform float power = 2.2;
void vertex() {
	mat4 w = mat4(normalize(INV_VIEW_MATRIX[0]), normalize(INV_VIEW_MATRIX[1]), normalize(INV_VIEW_MATRIX[2]), MODEL_MATRIX[3]);
	float s = length(MODEL_MATRIX[0].xyz);
	w[0].xyz *= s; w[1].xyz *= s; w[2].xyz *= s;
	MODELVIEW_MATRIX = VIEW_MATRIX * w;
	// большой свет придвигаем к камере, на экране он от этого не меняется: иначе пол срезает его нижнюю половину по линейке
	float far = length(MODELVIEW_MATRIX[3].xyz);
	float k = max(far - max(s * 0.5 - 0.6, 0.0), 1.0) / max(far, 1.0);
	MODELVIEW_MATRIX[0].xyz *= k; MODELVIEW_MATRIX[1].xyz *= k; MODELVIEW_MATRIX[2].xyz *= k; MODELVIEW_MATRIX[3].xyz *= k;
}
void fragment() {
	float r = clamp(1.0 - length(UV * 2.0 - 1.0), 0.0, 1.0);
	ALBEDO = color * energy;
	ALPHA = pow(r, power) * COLOR.a;
}
