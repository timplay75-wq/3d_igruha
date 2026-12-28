shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// Ряд ледяных кристаллов одной сеткой: рост волной, трещины, подтаивание и развал на куски считает видеокарта.
// CUSTOM0: корень кристалла и его случайное число. CUSTOM1: середина куска и на сколько он запаздывает с ростом, 0..1.
uniform vec3 color : source_color = vec3(0.45, 0.80, 1.0);
uniform vec3 deep : source_color = vec3(0.05, 0.16, 0.34);
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform float grow = 1.0;        // 0 ещё под землёй, 1 стоит целиком
uniform float wave = 0.65;       // какую долю всей волны растёт один кристалл
uniform float stay = 1.0;        // какую долю роста он сохранит, когда волна прошла
uniform float last = 9.0;        // волна дальше не дошла: остального нет
uniform float cracks = 0.0;      // 0 цела, 1 вся в трещинах
uniform float wet = 0.0;         // подтаяла: ниже, светлее, блестит
uniform float sink = 0.0;        // тает сама и оседает
uniform float burst = -1.0;      // сколько секунд назад развалилась; меньше нуля стоит
uniform float over = 1.0;        // за сколько секунд куски пропадут
uniform vec3 blow = vec3(0.0);   // куда разносит куски, м/с
uniform float flash = 0.0;       // вспышка от попадания
uniform float high = 2.2;
uniform vec4 peek = vec4(0.0);   // кого стена заслонила от камеры: где он и насколько его показать
uniform vec4 slit[4];             // наледь: рассечение прорезало от xy до zw
uniform float slit_half[4];
uniform int slits = 0;
varying vec3 local;
varying vec3 world;
varying float rnd;
void vertex() {
	vec3 root = CUSTOM0.xyz;
	vec3 mid = CUSTOM1.xyz;
	rnd = CUSTOM0.w;
	local = VERTEX;
	float ran = grow * (1.0 + wave) - CUSTOM1.w;
	float g = CUSTOM1.w > last ? 0.0 : clamp(ran / wave, 0.0, 1.0);
	vec2 there = (MODEL_MATRIX * vec4(root, 1.0)).xz;
	for (int i = 0; i < slits; i++) {
		vec2 ab = slit[i].zw - slit[i].xy;
		if (length(there - slit[i].xy - ab * clamp(dot(there - slit[i].xy, ab) / dot(ab, ab), 0.0, 1.0)) < slit_half[i]) g = 0.0;
	}
	float q = g - 1.0;
	float up = (1.0 + 2.4 * q * q * q + 1.4 * q * q) * (1.0 - wet * (0.10 + 0.22 * rnd)) * (1.0 - sink * (0.75 + 0.25 * rnd)) * mix(1.0, stay, smoothstep(0.0, 0.2, ran - wave));
	vec2 thin = vec2(mix(0.45, 1.0, g) * (1.0 - 0.14 * wet));
	VERTEX.y = root.y + (VERTEX.y - root.y) * up - 0.4 * step(up * g, 0.001);
	VERTEX.xz = root.xz + (VERTEX.xz - root.xz) * thin;
	if (burst >= 0.0) {
		vec3 r = fract(sin(mid.xyz * vec3(127.1, 311.7, 74.7) + rnd * vec3(43.3, 91.7, 17.9)) * 4375.85) - 0.5;
		mid.y = root.y + (mid.y - root.y) * up;
		vec3 v = blow * (0.55 + 0.9 * (r.x + 0.5)) + vec3(r.x * 3.4, 1.2 + 3.4 * (r.y + 0.5), r.z * 3.4);
		vec3 ax = normalize(r + vec3(0.02, 0.01, 0.03));
		float a = burst * (2.5 + 9.0 * (r.z + 0.5));
		vec3 p = VERTEX - mid;
		p = p * cos(a) + cross(ax, p) * sin(a) + ax * dot(ax, p) * (1.0 - cos(a));
		p *= 1.0 - smoothstep(0.45, 1.0, burst / over + r.y * 0.3);
		vec3 c = mid + v * burst - vec3(0.0, 6.5 * burst * burst, 0.0);
		c.y = max(c.y, 0.07);
		VERTEX = c + p;
	}
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	// тот, кто за стеной, просвечивает сквозь неё в мелкую клетку
	if (peek.w > 0.0) {
		vec3 eye = normalize(world - CAMERA_POSITION_WORLD);
		vec3 to = peek.xyz - CAMERA_POSITION_WORLD;
		float deep_ = dot(to, eye);
		float off = length((to - eye * deep_) * vec3(1.0, 0.62, 1.0));
		float hole = peek.w * (1.0 - smoothstep(0.45, 0.95, off)) * step(distance(world, CAMERA_POSITION_WORLD), deep_);
		vec2 px = mod(floor(FRAGCOORD.xy), 2.0);
		if (hole * 0.8 > (px.x + px.y * 2.0 - px.x * px.y * 2.0 + 0.5) * 0.25 + px.x * px.y * 0.5 - 0.01) discard;
	}
	vec3 n = cross(dFdx(VERTEX), dFdy(VERTEX));
	n = dot(n, n) > 1e-18 ? normalize(n) : VIEW;      // осколок ушёл в точку, граней уже нет: иначе белая вспышка
	n = dot(n, VIEW) < 0.0 ? -n : n;
	vec3 up = (INV_VIEW_MATRIX * vec4(n, 0.0)).xyz;
	// узор у каждого кристалла повёрнут по-своему, иначе трещины лягут полосками
	float a = rnd * 6.28;
	vec2 flat_ = vec2(local.x * 0.8 + local.z * 0.6, local.y * 0.75);
	vec2 at = vec2(flat_.x * cos(a) - flat_.y * sin(a), flat_.x * sin(a) + flat_.y * cos(a)) + rnd * 3.7;
	float cloud = texture(noise_tex, at * 0.6).r;
	if (sink > 0.0) {
		float edge = cloud - sink * 1.1 + 0.25;
		if (edge < 0.0) discard;
	}
	float tall = clamp(local.y / high, 0.0, 1.0);
	float fres = pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 2.4);
	// сверху лёд припорошен инеем: с игровой камеры видно, что это ледяные верхушки, а не стекло
	float rime = smoothstep(0.30, 0.85, up.y) * (1.0 - 0.7 * wet);
	float lines = 1.0 - smoothstep(0.0, 0.045, abs(texture(noise_tex, at * 1.5 + 0.37).r - 0.5));
	float fine = 1.0 - smoothstep(0.0, 0.05, abs(texture(noise_tex, at * 3.1 + 0.11).g - 0.5));
	float split = max(lines * smoothstep(0.05, 0.45, cracks + (cloud - 0.5) * 0.5), fine * smoothstep(0.45, 0.95, cracks + (cloud - 0.5) * 0.4)) * step(0.01, cracks);
	// у каждого кристалла своя глубина цвета, к корню темнее
	vec3 body = mix(deep * 1.5, color, clamp(0.02 + 0.30 * rnd + 0.50 * tall + 0.35 * cloud * cloud + 0.3 * fres, 0.0, 1.0));
	body = mix(body, vec3(0.90, 0.97, 1.0), rime * 0.75);
	body = mix(body, mix(color, vec3(1.0), 0.45), wet * 0.55);
	NORMAL = n;
	ALBEDO = body;
	ROUGHNESS = mix(0.22, 0.05, wet) + 0.5 * rime;
	SPECULAR = mix(0.6, 0.9, wet);
	// изнутри светится у корня и по рёбрам
	EMISSION = color * (0.06 + 0.60 * fres + 0.10 * cloud + 0.22 * (1.0 - tall) * cloud) + vec3(0.80, 0.95, 1.0) * (split * 1.7 + flash * 0.9);
}
