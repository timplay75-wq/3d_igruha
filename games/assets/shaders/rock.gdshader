shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;
// Раскалённая глыба: тёмный камень гранями, из трещин светит жар, а сторона, которой она летит, белая.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform float heat = 1.0;
uniform vec3 ahead = vec3(0.0, -1.0, 0.0);
varying vec3 side;
varying vec3 at;
void vertex() {
	side = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	at = VERTEX;
}
void fragment() {
	vec3 b = abs(normalize(at)); b /= b.x + b.y + b.z;
	float n = texture(noise_tex, at.yz * 0.26).r * b.x + texture(noise_tex, at.zx * 0.26 + 0.3).r * b.y + texture(noise_tex, at.xy * 0.26 + 0.6).r * b.z;
	float crack = smoothstep(0.055, 0.010, abs(n - 0.50));
	float lit = 0.5 + 0.5 * dot(side, normalize(vec3(0.35, 0.85, 0.40)));
	vec3 stone = mix(vec3(0.030, 0.014, 0.012), vec3(0.20, 0.095, 0.060), lit * lit);
	float front = pow(clamp(dot(side, normalize(ahead)) * 0.65 + 0.35, 0.0, 1.0), 3.0) * 0.85;
	float glow = clamp(crack * 0.85 + front, 0.0, 1.0) * heat;
	ALBEDO = stone + mix(vec3(1.0, 0.22, 0.02), vec3(1.0, 0.78, 0.38), glow) * glow * 2.4;
}
