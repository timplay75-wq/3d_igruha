shader_type canvas_item;
// Начало древа: тёмный круг в светящемся ободе, внутри шар маны. От него поднимаются языки, как у огня, но водяные: гладкие, сливаются и рвутся на капли.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 tint : source_color = vec3(0.25, 0.66, 1.0);
uniform float field = 1.5;      // край картинки, в радиусах круга
uniform float lit = 0.0;        // под мышью или выбрано
uniform float shift = 0.0;      // сдвиг времени: чтобы два начала не шевелились в лад
float n(vec2 p) { return textureLod(noise_tex, p, 2.0).r; }
// слить две формы, как две капли
float melt(float a, float b, float k) {
	float h = max(k - abs(a - b), 0.0) / k;
	return min(a, b) - h * h * k * 0.25;
}
// один язык: толстый у шара, острый на конце, гнётся волной снизу вверх. y растёт вверх
float tongue(vec2 p, float x, float tall, float fat, float t, float seed) {
	float u = clamp(p.y / tall, 0.0, 1.0);
	float bend = sin(p.y * 5.5 - t * 2.1 + seed * 5.0) * 0.085 * u + sin(p.y * 2.6 - t * 1.2 + seed * 3.0) * 0.07 * u;
	float mid = x * (1.0 - 0.30 * u) + bend;
	float w = fat * pow(1.0 - u, 0.75);
	return length(vec2(p.x - mid, p.y - clamp(p.y, 0.0, tall))) - w;
}
// расстояние до края маны, внутри меньше нуля
float body(vec2 p, float t, float grow) {
	float d = length(p) - 0.33 - 0.012 * sin(atan(p.y, p.x) * 5.0 + t * 1.4);
	for (int i = 0; i < 6; i++) {
		float k = float(i);
		float x = (k - 2.5) * 0.088;
		float side = abs(k - 2.5) / 2.5;
		float tall = (0.86 - 0.42 * side) * grow * (0.86 + 0.20 * sin(t * (0.9 + 0.13 * k) + k * 2.4));
		d = melt(d, tongue(p, x, tall, 0.125 - 0.02 * side, t, k * 1.7 + grow), 0.085);
	}
	for (int i = 0; i < 6; i++) {                              // капли отрываются от языков и всплывают
		float k = float(i);
		float life = fract(t * (0.16 + 0.015 * k) + k * 0.37);
		vec2 at = vec2(sin(k * 2.7) * 0.34 + 0.04 * sin(t * 1.5 + k), 0.30 + life * 0.62);
		d = melt(d, length((p - at) * vec2(1.0, 0.85)) - 0.040 * smoothstep(0.0, 0.25, life) * (1.0 - life), 0.05);
	}
	return d;
}
void fragment() {
	vec2 p = (UV * 2.0 - 1.0) * field;
	float r = length(p);
	float px = fwidth(r);
	float t = TIME + shift;
	vec3 deep = tint * vec3(0.06, 0.16, 0.42);
	vec3 pale = mix(tint, vec3(1.0), 0.75);
	vec3 c = mix(vec3(0.016, 0.026, 0.055), vec3(0.005, 0.008, 0.018), smoothstep(0.1, 1.0, r));
	vec2 q = vec2(p.x, 0.30 - p.y) / 1.18;
	float back = body(q * vec2(0.86, 0.90), t * 0.8 + 4.0, 1.06);
	float d = body(q, t, 0.94);
	c += tint * 0.20 * exp(-7.0 * max(0.0, d));                                  // свет от воды на тёмном
	c = mix(c, deep * 1.3, smoothstep(px, -px * 2.0, back));                       // дальний слой, темнее
	c += tint * 0.35 * smoothstep(0.022, 0.0, abs(back)) * step(0.0, d);
	float in_ = smoothstep(px, -px, d);
	// вода: сверху прозрачнее, у шара плотнее, по дну бегают блики
	float ball = length(q);
	vec3 water = mix(deep * 1.7, tint * 0.62, smoothstep(0.60, 0.05, ball));
	vec2 flow = q * 0.55 + 0.09 * vec2(n(q * 0.5 + vec2(0.0, -t * 0.05)), n(q * 0.5 + vec2(0.4, -t * 0.06)));
	float web = 1.0 - clamp(abs(n(flow + vec2(0.0, -t * 0.035)) - 0.5) * 11.0, 0.0, 1.0);
	water += tint * web * web * 0.40;
	water += pale * exp(-26.0 * ball * ball) * 0.75;                               // сердцевина
	water += tint * smoothstep(-0.10, 0.0, d) * 0.45;
	water = mix(water, pale, smoothstep(-0.030, -0.008, d) * 0.90);                 // светлая кромка, как у капли
	c = mix(c, water, in_);
	// шар внутри языков: тонкая дуга снизу и блик сверху
	c += pale * smoothstep(0.012, 0.0, abs(ball - 0.265)) * smoothstep(0.05, -0.26, q.y) * 0.45;
	c += vec3(0.85) * smoothstep(1.0, 0.2, length((q - vec2(-0.125, 0.125)) * mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) / vec2(0.035, 0.085)));
	// обод: внутри круга мана, снаружи только свет от обода
	float inside = smoothstep(px, -px, r - 0.955);
	float rim = smoothstep(px, -px, abs(r - 0.965) - 0.034);
	float thin = smoothstep(px, -px, abs(r - 0.895) - 0.005);
	c = mix(c, tint * 0.55, thin * 0.7);
	float turn = 0.82 + 0.18 * sin(atan(p.y, p.x) * 2.0 - t * 0.7);
	c = mix(c, mix(tint, vec3(1.0), 0.05 + 0.30 * lit) * turn * 1.1, rim);
	float halo = exp(-9.0 * max(0.0, r - 0.99)) * smoothstep(field, field * 0.8, r) * (0.42 + 0.3 * lit);
	float solid = max(inside, rim);
	COLOR = vec4(mix(tint, c, solid), max(solid, halo));
}
