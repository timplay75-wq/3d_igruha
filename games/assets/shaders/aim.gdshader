shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
// Линия выстрела: тонкая черта от лука туда, куда полетит стрела. UV.y вдоль неё: 0 у лука, 1 на конце.
uniform vec3 color : source_color = vec3(1.0, 0.22, 0.16);
uniform float ready = 0.0;                         // 0 только натянул, 1 сейчас выстрелит
uniform float locked = 0.0;                        // больше не доворачивает
uniform float long = 10.0;                         // длина, м
void fragment() {
	float x = abs(UV.x * 2.0 - 1.0);
	float z = UV.y * long;
	float line = smoothstep(1.0, 0.25, x);
	float ends = smoothstep(0.0, 0.4, z) * smoothstep(long, long - 1.5, z);
	ALBEDO = mix(color, vec3(1.0, 0.92, 0.80), locked) * mix(1.4, 2.6, locked);
	ALPHA = line * ends * mix(0.22, 0.70, max(ready, locked));
}
