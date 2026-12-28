shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
// Клуб морозного тумана: плотный, светлый сверху и синий снизу, рвётся шумом. В отличие от пыли не просвечивает насквозь, поэтому струя из них объёмная.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 color : source_color = vec3(0.55, 0.85, 1.0);
uniform float energy = 1.0;
uniform float opacity = 0.8;
uniform float stretch = 1.0;
varying float age;
varying float rnd;
varying vec2 up_uv;                // где в клубе верх экрана: свет падает оттуда
void vertex() {
	age = INSTANCE_CUSTOM.y;
	rnd = fract(float(INSTANCE_ID) * 0.61803);
	// клуб вытянут туда, куда летит (ось Y частицы), и к концу жизни округляется
	vec3 right = normalize(INV_VIEW_MATRIX[0].xyz);
	vec3 top = normalize(INV_VIEW_MATRIX[1].xyz);
	vec2 way = vec2(dot(MODEL_MATRIX[1].xyz, right), dot(MODEL_MATRIX[1].xyz, top));
	float s = length(MODEL_MATRIX[0].xyz);
	float run = length(way) / max(s, 1e-4);
	way = run > 1e-3 ? normalize(way) : vec2(0.0, 1.0);
	float pull = 1.0 + 1.1 * run * (1.0 - smoothstep(0.0, 0.62, age)) * stretch;
	vec3 y = (right * way.x + top * way.y) * s * pull;
	vec3 x = (right * way.y - top * way.x) * s / sqrt(pull);
	up_uv = vec2(-way.x, way.y);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(x, 0.0), vec4(y, 0.0), INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	vec2 q = vec2(p.x, p.y * 0.62);
	vec2 up = normalize(vec2(up_uv.x, -up_uv.y));
	vec2 o = vec2(rnd * 7.3, rnd * 3.7);
	float big = texture(noise_tex, q * 0.16 + o).r;
	float small = texture(noise_tex, q * 0.42 - o.yx + vec2(0.0, TIME * 0.12)).g;
	// та же толща чуть выше по экрану: где она гуще, туда свет сверху не дошёл
	vec2 ql = up * vec2(0.16, 0.10);
	float above = texture(noise_tex, (q + ql) * 0.16 + o).r;
	float body = 1.0 - length(p) + (big - 0.5) * 1.0 + (small - 0.5) * 0.45;
	float cut = mix(0.16, 0.95, pow(age, 1.7));
	float dens = smoothstep(cut, cut + 0.55, body) * smoothstep(1.0, 0.72, length(p));
	float lit = clamp(0.46 + dot(p, up) * 0.50 + (big - above) * 1.7 + (small - 0.5) * 0.18, 0.0, 1.0);
	vec3 col = mix(color * vec3(0.05, 0.20, 0.50), color * vec3(0.50, 0.78, 1.0), smoothstep(0.08, 0.60, lit));
	col = mix(col, vec3(0.88, 0.97, 1.0), smoothstep(0.58, 1.0, lit) * mix(1.0, 0.45, age));
	float d = texture(depth_tex, SCREEN_UV).r;
	vec4 vp = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
	float soft = clamp((VERTEX.z - vp.z / vp.w) / 0.35, 0.0, 1.0);
	ALBEDO = col * energy;
	ALPHA = dens * opacity * soft * COLOR.a * (1.0 - smoothstep(0.70, 1.0, age)) * smoothstep(0.0, 0.05, age);
}
