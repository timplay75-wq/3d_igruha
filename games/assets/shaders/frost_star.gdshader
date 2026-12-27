shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, unshaded, shadows_disabled;
// Звезда инея на камне, как от прикосновения мороза: шесть лучей с веточками растут от середины, потом тают.
uniform vec3 color : source_color = vec3(0.55, 0.85, 1.0);
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform float grow = 1.0;
uniform float fade = 1.0;
varying vec2 pos;
void vertex() { pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz; }
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = mod(atan(p.y, p.x), 1.04720) - 0.52360;
	vec2 q = vec2(cos(a), abs(sin(a))) * r;
	float shape = 1.0 - smoothstep(0.02, 0.055, q.y + 0.03 * q.x);
	// веточки: чем дальше от середины, тем короче, к концу снова длиннее
	for (int i = 0; i < 4; i++) {
		float root = 0.22 + 0.17 * float(i);
		float twig = 1.0 - smoothstep(0.015, 0.050, abs(q.y - (q.x - root) * 1.1));
		shape = max(shape, twig * step(root, q.x) * step(q.x, root + 0.13 + 0.05 * float(i % 2)));
	}
	float n = texture(noise_tex, pos * 2.3).r;
	float haze = (1.0 - smoothstep(0.0, 0.85, r)) * (0.35 + 0.4 * n);
	float melt = smoothstep(0.0, 0.25, fade * 1.25 - n * (1.0 - fade));
	ALBEDO = mix(color, vec3(0.92, 0.98, 1.0), 0.35 + 0.5 * shape);
	ALPHA = clamp(shape * 0.95 + haze * 0.55, 0.0, 1.0) * smoothstep(grow, grow - 0.12, r) * melt * fade;
}
