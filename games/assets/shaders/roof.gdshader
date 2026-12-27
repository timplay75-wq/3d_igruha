shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// Крыша и верх стен: тот же камень, но растворяется, когда герой под ним. gone: 0 на месте, 1 нет совсем.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float gone = 0.0;
uniform float glow = 0.0;
varying vec3 world;
void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float g = texture(noise_tex, world.xz * 0.21 + world.y * 0.13).r;
	float f = texture(noise_tex, world.xz * 0.9 + world.yy * 0.7).a;
	if (gone > 0.0) {
		float n = texture(noise_tex, world.xz * 0.33 + world.yy * vec2(0.21, 0.37)).r * 0.75 + f * 0.25;
		if (smoothstep(0.15, 0.85, n) < gone * 1.02) discard;
	}
	ALBEDO = COLOR.rgb * (0.80 + 0.28 * g + 0.14 * f);
	EMISSION = COLOR.rgb * glow * (1.0 - gone);
	ROUGHNESS = 0.93;
	SPECULAR = 0.18;
}
