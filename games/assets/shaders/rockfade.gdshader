shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx, depth_prepass_alpha;
// Камень, который кверху растворяется: колонны и глыбы с потолка не закрывают пол от камеры. Насколько видно, лежит в альфе вершины.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 world;
void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float g = texture(noise_tex, world.xz * 0.21 + world.y * 0.13).r;
	float f = texture(noise_tex, world.xz * 0.9 + world.yy * 0.7).a;
	ALBEDO = COLOR.rgb * (0.80 + 0.28 * g + 0.14 * f);
	ALPHA = clamp(COLOR.a, 0.0, 1.0);
	ROUGHNESS = 0.8;
	SPECULAR = 0.25;
}
