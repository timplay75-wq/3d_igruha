shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// Камень, земля, трава: цвет в вершинах, чуть зерна, чтобы плиты не были пластиковыми.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float beyond = 0.0;                       // общая карта: из пещеры видно, что снаружи день
varying vec3 world;
void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float g = texture(noise_tex, world.xz * 0.21 + world.y * 0.13).r;
	float f = texture(noise_tex, world.xz * 0.9 + world.yy * 0.7).a;
	ALBEDO = COLOR.rgb * (0.80 + 0.28 * g + 0.14 * f);
	if (beyond > 0.0) {
		vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
		EMISSION = ALBEDO * vec3(1.08, 1.02, 0.86) * beyond * smoothstep(29.4, 32.4, world.x) * (0.72 + 0.55 * clamp(dot(n, normalize(vec3(0.5, 0.75, 0.4))), 0.0, 1.0));
	}
	ROUGHNESS = 0.93;
	SPECULAR = 0.18;
}
