shader_type spatial;
render_mode unshaded, shadows_disabled;
// Лава: тёмная корка с раскалёнными трещинами, медленно течёт. Узор привязан к миру, поэтому озёра разной формы не тянут картинку.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 crust : source_color = vec3(0.09, 0.022, 0.012);
uniform vec3 warm : source_color = vec3(0.95, 0.16, 0.02);
uniform vec3 hot : source_color = vec3(1.0, 0.46, 0.10);
varying vec3 world;
void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = world.xz;
	vec2 bend = vec2(texture(noise_tex, p * 0.05 + TIME * 0.006).r, texture(noise_tex, p * 0.05 + 0.5 - TIME * 0.007).g) - 0.5;
	float a = texture(noise_tex, p * 0.10 + bend * 0.35 + vec2(TIME * 0.010, 0.0)).r;
	float b = texture(noise_tex, p * 0.23 - bend * 0.45 - vec2(0.0, TIME * 0.014)).g;
	float vein = 1.0 - smoothstep(0.0, 0.16, abs(a - b));
	float pool = smoothstep(0.64, 1.0, a * 0.6 + b * 0.5 + 0.06 * sin(TIME * 0.8 + a * 9.0));
	float heat = clamp(vein * 0.75 + pool, 0.0, 1.0);
	vec3 c = mix(crust, warm, smoothstep(0.08, 0.55, heat));
	c = mix(c, hot, smoothstep(0.60, 1.0, heat));
	ALBEDO = c * (0.85 + 0.95 * heat);
}
