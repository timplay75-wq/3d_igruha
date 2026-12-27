shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// Плащ: форму каждый кадр считает MageCape, нормали берём прямо из граней.
uniform vec3 outer : source_color = vec3(0.17, 0.30, 0.50);
uniform vec3 inner : source_color = vec3(0.09, 0.14, 0.24);
uniform vec3 trim : source_color = vec3(0.18, 0.7, 1.0);
uniform float energy = 1.0;
uniform vec4 flash : source_color = vec4(1.0, 1.0, 1.0, 0.0);
void fragment() {
	vec3 n = cross(dFdx(VERTEX), dFdy(VERTEX));
	float l = length(n);
	n = l > 0.0 && l < 1e20 ? n / l : VIEW;              // грань видна ребром: своей нормали у точки нет
	if (n.z < 0.0) n = -n;
	NORMAL = n;
	float hem = smoothstep(0.965, 0.972, UV.y);
	ALBEDO = mix(FRONT_FACING ? outer : inner, vec3(0.0), hem) * mix(1.05, 0.8, UV.y);
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
	EMISSION = trim * hem * mix(0.15, 2.1, energy) + flash.rgb * flash.a * 0.7;
}
