shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, diffuse_burley, specular_schlick_ggx;
// Иней поверх любой модели (material_overlay): поднимается от ног к голове, впереди бегут тонкие прожилки.
uniform vec3 color : source_color = vec3(0.55, 0.85, 1.0);
uniform float level = 0.0;                        // 0 нет, 1 покрыл целиком
uniform float inside = 0.0;                       // 1 стоит в глыбе: иней тоньше, чтобы сквозь лёд было видно самого бойца
uniform float tall = 1.95;                        // рост, м
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
varying vec3 local;
varying float high;
void vertex() {
	local = VERTEX;
	high = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y / tall;
}
void fragment() {
	vec3 n = normalize(FRONT_FACING ? NORMAL : -NORMAL);
	vec2 at = local.xy * 0.9 + local.zx * vec2(0.8, 0.5);
	float cloud = texture(noise_tex, at * 0.7).r;
	float vein = texture(noise_tex, at * 0.95 + 0.3).b;
	float grain = texture(noise_tex, at * 1.7).a;
	float line = level * 1.36 - 0.12 - high + (cloud - 0.5) * 0.28;
	float on = smoothstep(0.0, 0.20, line);
	float lace = smoothstep(0.86, 0.97, vein) * smoothstep(-0.13, 0.04, line);
	float fres = pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 2.0);
	vec3 pale = mix(color, vec3(1.0), 0.6);
	NORMAL = n;
	ALBEDO = mix(color * 0.75, pale, clamp(0.25 + grain * 0.6 + lace, 0.0, 1.0));
	ROUGHNESS = 0.4;
	SPECULAR = 0.6;
	EMISSION = (color * (0.06 + 0.42 * fres) * on + pale * lace * 0.42) * mix(1.0, 0.4, inside);
	ALPHA = clamp(on * (0.36 + 0.30 * grain + 0.35 * fres) + lace * 0.55 + 0.16 * level, 0.0, 0.92) * mix(1.0, 0.62, inside);
}
