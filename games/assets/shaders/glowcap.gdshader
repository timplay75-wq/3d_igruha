shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// Светящиеся грибы и прочая живность пещеры: цвет в вершинах, альфа вершины говорит, насколько она светится.
uniform float energy = 0.85;
varying vec3 world;
void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float breath = 0.86 + 0.14 * sin(TIME * 0.9 + world.x * 1.7 + world.z * 1.3);
	ALBEDO = COLOR.rgb * mix(0.7, 0.10, COLOR.a);
	EMISSION = COLOR.rgb * COLOR.a * energy * breath;
	ROUGHNESS = 0.8;
}
