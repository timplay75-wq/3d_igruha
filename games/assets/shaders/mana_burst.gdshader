shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// Всплеск маны по земле: яркий бегущий обод, за ним рваные лучи и рябь, которые быстро гаснут.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 color : source_color = vec3(0.35, 0.55, 1.0);
uniform float size = 8.0;       // от середины листа до края, м
uniform float front = 0.0;      // докуда добежал, м
uniform float fade = 1.0;
uniform float luck = 0.0;
void fragment() {
	vec2 p = (UV * 2.0 - 1.0) * size;
	float r = length(p);
	float a = atan(p.y, p.x) / 6.2831853;
	float rough = texture(noise_tex, vec2(a * 3.0 + luck, r * 0.05)).r - 0.5;
	float behind = front + rough * 0.5 - r;
	if (behind < -0.25) discard;
	float rim = exp(-pow(behind * 3.2, 2.0));                              // сам обод
	float lip = smoothstep(-0.25, 0.0, behind) * exp(-max(behind, 0.0) * 1.1);
	// лучи тянутся за ободом от середины
	float ray = texture(noise_tex, vec2(a * 9.0 + luck, r * 0.09 - front * 0.12)).g;
	ray = smoothstep(0.52, 0.80, ray) * exp(-max(behind, 0.0) * 0.55);
	float wave = pow(0.5 + 0.5 * sin(behind * 6.0), 6.0) * exp(-max(behind, 0.0) * 0.8) * 0.35;
	float k = rim * 1.5 + lip * 0.45 + ray * 0.8 + wave;
	ALBEDO = mix(color, vec3(1.0), clamp(rim * 0.65 + ray * 0.15, 0.0, 1.0)) * (0.7 + 1.5 * rim);
	ALPHA = clamp(k, 0.0, 1.0) * fade * smoothstep(size, size - 0.4, r) * smoothstep(0.2, 0.9, r);
}
