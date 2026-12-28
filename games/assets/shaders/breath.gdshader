shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
// Тело ледяного дыхания: раструб вдоль +Z, по нему прочь ото рта летят морозные струи. Сетка: UV.x поперёк, UV.y от рта к концу, место каждой точки считаем здесь.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 color : source_color = vec3(0.55, 0.85, 1.0);
uniform float rays[7];           // докуда струя достаёт слева направо, м: камень её обрезает
uniform float deg = 26.0;        // на сколько градусов расходится в каждую сторону
uniform float open = 1.0;        // 0 только вырвалась, 1 бьёт в полную длину
uniform float high = 1.55;       // высота рта
uniform float puff = 0.5;        // насколько выгнута: верх раструба вверх, низ вниз (меньше нуля)
uniform float energy = 1.0;
uniform float fade = 1.0;
uniform float gone = 0.0;        // струя оборвалась: такая доля от рта уже пуста
varying float reach;
void vertex() {
	float u = UV.x * 2.0 - 1.0;
	float v = UV.y;
	float at = UV.x * 6.0;
	int i = int(min(at, 5.0));
	float far = mix(rays[i], rays[i + 1], at - float(i)) * open;
	reach = far;
	float a = radians(deg) * u * 1.04;
	float z = v * far;
	float wave = textureLod(noise_tex, vec2(u * 0.35 + 0.2, v * 0.35 - TIME * 0.9), 0.0).r - 0.5;
	float y = -v * (high - 0.72) * 0.75 + puff * sqrt(max(0.0, 1.0 - u * u)) * pow(v, 0.8) * (1.0 + wave * 0.9);
	VERTEX = vec3(sin(a) * z, max(y, 0.06 - high), cos(a) * z);
}
void fragment() {
	float u = UV.x * 2.0 - 1.0;
	float m = UV.y * reach;
	// у рта струи тонкие и быстрые, дальше распухают в клубы
	float hair = texture(noise_tex, vec2(u * 0.75, m * 0.050 - TIME * 0.95)).a;
	float cloud = texture(noise_tex, vec2(u * 0.42 + 0.3, m * 0.21 - TIME * 1.9)).r;
	float curl = texture(noise_tex, vec2(u * 0.9 - 0.2, m * 0.46 - TIME * 3.4)).g;
	float dens = cloud * 0.62 + curl * 0.38;
	float side = 1.0 - abs(u) + (cloud - 0.5) * 0.55;
	float hem = smoothstep(1.0, 0.86, abs(u)) * smoothstep(1.0, 0.80, UV.y);   // край самой сетки не виден никогда
	float tip = 1.0 - UV.y + (dens - 0.5) * 0.75;
	float a = smoothstep(0.02, 0.38, side) * smoothstep(0.0, 0.34, tip) * mix(0.95, smoothstep(0.26, 0.60, dens), smoothstep(0.05, 0.55, UV.y));
	a *= smoothstep(gone - 0.02, gone + 0.25, UV.y + 0.001) * smoothstep(0.0, 0.05, m) * hem;
	float streak = smoothstep(0.55, 0.85, hair);
	float lit = clamp(dens * 1.5 - 0.30 + streak * 0.30, 0.0, 1.0);
	vec3 col = mix(color * vec3(0.12, 0.33, 0.64), color * vec3(0.52, 0.80, 1.0), smoothstep(0.0, 0.55, lit));
	col = mix(col, vec3(0.94, 0.99, 1.0), max(smoothstep(0.62, 1.1, lit), smoothstep(0.35, 0.0, UV.y) * 0.8 * smoothstep(1.0, 0.2, abs(u))));
	ALBEDO = col * energy * (1.0 + 0.35 * smoothstep(0.4, 0.0, UV.y));
	ALPHA = clamp(a * mix(0.92, 0.42, UV.y), 0.0, 1.0) * fade;
}
