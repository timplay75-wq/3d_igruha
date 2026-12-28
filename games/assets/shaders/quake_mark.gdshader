shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
// Куда ударит молот: круг на земле, который заполняется от середины к краю. Полон: удар.
uniform vec3 color : source_color = vec3(1.0, 0.42, 0.14);
uniform float ready = 0.0;
uniform float locked = 0.0;                        // круг больше не сдвинется
void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float edge = smoothstep(0.93, 0.965, r) * smoothstep(1.0, 0.975, r);
	float fill = smoothstep(ready + 0.01, ready - 0.02, r) * mix(0.10, 0.30, r / max(ready, 0.01));
	ALBEDO = mix(color, vec3(1.0, 0.90, 0.75), locked * 0.6) * mix(1.3, 2.0, locked);
	ALPHA = max(edge * mix(0.35, 0.8, ready), fill * smoothstep(1.0, 0.97, r));
}
