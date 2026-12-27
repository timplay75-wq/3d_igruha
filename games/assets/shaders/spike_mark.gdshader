shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// Метка ледяных клыков: край круга виден сразу, от середины к нему бегут трещины. Добежали, и бьёт.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 color : source_color = vec3(0.55, 0.85, 1.0);
uniform float radius = 1.7;      // м
uniform float t = 0.0;           // 0 только легла, 1 удар
uniform float energy = 2.0;
uniform float fade = 1.0;
void fragment() {
	vec2 p = (UV * 2.0 - 1.0) * 1.12;
	float r = length(p);
	float px = fwidth(r) + 0.008;
	float a = atan(p.y, p.x);
	float rough = texture(noise_tex, p * 0.45).r - 0.5;
	// край: ровная черта и зубцы внутрь
	float rim = smoothstep(px + 0.022, px * 0.4, abs(r - 1.0));
	float teeth = abs(fract(a / 6.28318 * 22.0) - 0.5) * 2.0;
	float tooth = smoothstep(0.0, 0.25, teeth - (1.0 - r) * 8.0) * step(r, 1.0) * step(0.86, r);
	// трещины: девять изломанных лучей
	float bend = rough * 1.1 + (texture(noise_tex, p * 1.3 + 0.3).g - 0.5) * 0.35;
	float ray = abs(fract((a + bend) / 6.28318 * 9.0) - 0.5) / 9.0 * 6.28318 * r;
	float run = smoothstep(0.0, 0.12, t * 1.08 - r);
	float crack = smoothstep(0.030 * (1.1 - r) + px, 0.0, ray) * run * step(r, 1.0);
	float front = smoothstep(0.10, 0.0, abs(r - t * 1.05)) * step(r, 1.0) * 0.45;
	float inside = smoothstep(1.0, 0.2, r) * 0.12 * t;
	float pulse = 0.75 + 0.25 * sin(TIME * (14.0 + 20.0 * t));
	vec3 col = mix(color, vec3(1.0), 0.35 * crack + 0.5 * t * rim);
	ALBEDO = col * energy * (0.6 + 0.9 * t);
	ALPHA = clamp(rim * pulse + tooth * 0.55 + crack + front + inside, 0.0, 1.0) * fade;
}
