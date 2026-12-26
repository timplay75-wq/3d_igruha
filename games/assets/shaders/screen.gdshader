shader_type canvas_item;
// Виньетка, краснеет от ран
uniform float hurt = 0.0;
uniform float low = 0.0;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p * vec2(0.82, 0.95));
	float v = smoothstep(0.62, 1.45, r);
	float beat = 0.75 + 0.25 * sin(TIME * 5.5);
	float red = clamp(hurt + low * 0.45 * beat, 0.0, 1.0);
	COLOR = vec4(mix(vec3(0.0), vec3(0.55, 0.02, 0.0), red), clamp(v * (0.55 + red * 0.55), 0.0, 1.0));
}
