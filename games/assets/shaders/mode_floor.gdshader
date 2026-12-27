shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// Отсвет режима под ногами. Узор лежит на земле и стоит на месте, а проступает только рядом с магом.
// cold 0: тлеющие трещины и тёплый круг света. cold 1: иней из перекрещенных игл, край рваный.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 color : source_color = vec3(1.0, 0.42, 0.10);
uniform float cold = 0.0;
uniform float k = 1.0;             // 0 погас, 1 горит
uniform float energy = 1.0;
varying vec2 w;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz; }
void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float v = 0.0;
	vec3 c = color;
	if (cold < 0.5) {
		vec4 a = texture(noise_tex, w * 0.24);
		vec4 b = texture(noise_tex, w.yx * 0.63 + 0.31);
		float d = abs(a.r - 0.52 + (b.g - 0.5) * 0.30);
		// жилы рвутся на угольки, каждый дышит сам
		float live = smoothstep(0.38, 0.62, b.r + 0.18 * sin(TIME * 4.0 + a.b * 21.0));
		float near = smoothstep(k, k * 0.35, r);
		float vein = smoothstep(0.13, 0.02, d) * live * near;
		v = vein + pow(max(0.0, 1.0 - r), 1.6) * 0.55 * k;
		c = mix(color, vec3(1.0, 0.66, 0.26), smoothstep(0.06, 0.0, d) * live);
	} else {
		float needle = 0.0;
		for (int i = 0; i < 3; i++) {
			float q = float(i) * 1.0472 + 0.3;
			vec2 u = vec2(w.x * cos(q) - w.y * sin(q), w.x * sin(q) + w.y * cos(q));
			needle = max(needle, smoothstep(0.60, 0.92, texture(noise_tex, u * vec2(0.30, 2.7) + float(i) * 0.37).r));
		}
		float patch_ = texture(noise_tex, w * 0.5).g;
		float in_ = k * 0.80 - r + needle * 0.30 + (patch_ - 0.5) * 0.55;      // иглы торчат за край, край рваный
		v = smoothstep(0.0, 0.45, in_) * (0.17 + 0.42 * needle);
		c = mix(color, vec3(0.92, 0.98, 1.0), needle * 0.6);
	}
	ALBEDO = c * energy;
	ALPHA = clamp(v, 0.0, 1.0) * smoothstep(1.0, 0.94, r);
}
