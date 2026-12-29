shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// Маг: цвет лежит в вершинах, альфа вершины = светящаяся кайма.
uniform vec3 mana_color : source_color = vec3(0.2, 0.65, 1.0);
uniform float energy = 1.0;                       // сколько маны осталось: кайма тускнеет вместе с ней
uniform vec4 flash : source_color = vec4(1.0, 1.0, 1.0, 0.0);   // вспышка от удара
uniform float burn = 0.0;                         // горит
uniform vec3 rim_color : source_color = vec3(0.45, 0.6, 0.9);
uniform float rim = 0.38;
uniform float lift = 1.45;                         // маг чуть светлее мира, чтобы читался на плитах
uniform float dissolve = 0.0;                     // смерть: рассыпается искрами
uniform vec3 dissolve_color : source_color = vec3(1.0, 0.45, 0.1);
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 tint = vec3(1.0);                       // перекраска одежды для разных противников
uniform vec3 trim_tint = vec3(1.0);                  // и светящейся каймы
uniform float windy = 0.0;                         // маг ветра: красное становится бирюзовым
uniform float windy_trim = 0.0;
uniform float rage = 0.0;                         // ярость: наливается красным
uniform float wet = 0.0;                           // мокрый: темнее и блестит
varying vec3 local;
void vertex() { local = VERTEX; }
void fragment() {
	// грани плоские, поэтому нормаль берём прямо из них: на изнанке ткани записанная врёт. У грани ребром к камере её нет, а делить на ноль нельзя
	vec3 n = cross(dFdx(VERTEX), dFdy(VERTEX));
	float size = length(n);
	n = size > 1e-12 && size < 1e20 ? n / size : VIEW;
	n *= dot(n, VIEW) < 0.0 ? -1.0 : 1.0;
	// на краю треугольника сглаживание берёт цвет чуть за его пределами, а степень отрицательного числа даёт белый шар на пол-экрана
	vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	float e = clamp(1.0 - COLOR.a, 0.0, 1.0);
	c = mix(c, vec3(min(c.g, c.b), c.r * 0.72, c.r * 0.60), mix(windy, windy_trim, step(0.5, e)));
	c *= mix(tint, trim_tint, step(0.5, e));
	float noise = texture(noise_tex, local.xy * 1.3 + local.zx * 0.7).r;
	if (dissolve > 0.0) {
		float edge = noise - dissolve * 1.15 + 0.05;
		if (edge < 0.0) discard;
		EMISSION += dissolve_color * smoothstep(0.10, 0.0, edge) * 9.0;
	}
	float fres = pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(min(c * lift, vec3(0.95)) * (1.0 - e), vec3(0.02), burn * 0.35 * noise);
	ROUGHNESS = 0.86;
	SPECULAR = 0.22;
	ALBEDO *= 1.0 - 0.48 * wet;
	ALBEDO = mix(ALBEDO, vec3(1.0, 0.09, 0.04) * (0.10 + 0.95 * max(ALBEDO.r, max(ALBEDO.g, ALBEDO.b))), rage * 0.8);
	EMISSION += vec3(0.75, 0.03, 0.01) * rage * (0.10 + fres * 0.8);
	ROUGHNESS = mix(ROUGHNESS, 0.46, wet);
	SPECULAR = mix(SPECULAR, 0.42, wet);
	NORMAL = n;
	EMISSION += c * e * mix(0.15, 2.1, energy);
	EMISSION += mix(rim_color, vec3(0.25, 0.75, 0.62), windy) * fres * rim * (1.0 - e);
	EMISSION += vec3(1.0, 0.32, 0.05) * burn * (smoothstep(0.45, 0.8, texture(noise_tex, local.xy * 0.9 - vec2(0.0, TIME * 0.6)).r) * 1.6 + fres * 0.7);
	EMISSION += flash.rgb * flash.a;
}
