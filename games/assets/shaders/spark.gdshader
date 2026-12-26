shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// Искра: вытянута вдоль скорости (TRANSFORM_ALIGN у частиц ставит Y по скорости).
uniform vec3 color : source_color = vec3(1.0, 0.6, 0.2);
uniform float energy = 6.0;
varying float age;
void vertex() {
	age = INSTANCE_CUSTOM.y;
	vec3 along = normalize(MODEL_MATRIX[1].xyz);
	vec3 to_cam = normalize(CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz);
	vec3 side = normalize(cross(along, to_cam));
	float s = length(MODEL_MATRIX[0].xyz);
	vec3 wp = MODEL_MATRIX[3].xyz + (side * VERTEX.x + along * VERTEX.y) * s;
	MODELVIEW_MATRIX = VIEW_MATRIX;
	VERTEX = wp;
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float a = clamp(1.0 - abs(p.x), 0.0, 1.0) * clamp(1.0 - abs(p.y), 0.0, 1.0);
	ALBEDO = mix(color, vec3(1.0), a * a * 0.6) * COLOR.rgb * energy;
	ALPHA = a * a * COLOR.a * (1.0 - age * age);
}
