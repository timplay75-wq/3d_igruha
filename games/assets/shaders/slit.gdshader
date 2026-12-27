shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled;
// Разрез воздуха: ровная черта, которая раскрывается узким веретеном и смыкается. Всегда развёрнут к камере, поэтому отовсюду это чистая линия.
// Сетка: квадрат 1×1, x вдоль черты. Внутри веретена темно, по кромке свет.
uniform vec3 color : source_color = vec3(0.62, 1.0, 0.86);
uniform float far = 6.0;      // длина, м
uniform float span = 2.0;     // ширина листа, м: сколько места отсвету
uniform float reach = 1.0;    // докуда черта дошла от середины к концам, 0..1
uniform float open = 0.0;     // на сколько метров разошлись края в середине
uniform float thin = 0.016;   // половина толщины черты, м
uniform float dark = 0.92;    // насколько темно внутри
uniform float energy = 5.0;
uniform float halo = 0.35;    // отсвет вокруг
uniform float fade = 1.0;
varying float px;             // сколько метров в одной точке экрана: черта не бывает тоньше неё
void vertex() {
	vec3 along = normalize(MODEL_MATRIX[0].xyz);
	vec3 at = MODEL_MATRIX[3].xyz + along * VERTEX.x * far;
	vec3 to_cam = CAMERA_POSITION_WORLD - at;
	px = length(to_cam) * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	at += normalize(cross(along, to_cam)) * VERTEX.y * span;
	MODELVIEW_MATRIX = VIEW_MATRIX;
	VERTEX = at;
}
void fragment() {
	float x = abs(UV.x * 2.0 - 1.0) / max(reach, 0.001);
	float y = abs(UV.y - 0.5) * span;
	float tip = max(0.0, 1.0 - x * x);
	float w = open * pow(tip, 1.5);                       // край веретена
	float t = max(thin * tip, px * 0.7) * smoothstep(0.0, 0.10, tip); // к концам сходит на остриё
	float edge = smoothstep(t * 1.6, t * 0.4, abs(y - w)) * step(0.0001, tip);
	float inside = smoothstep(px, -px, y - w) * step(0.0001, w);
	float glow = ((1.0 - inside) * exp(-max(y - w, 0.0) * 11.0) + inside * exp(-max(w - y, 0.0) * 26.0) * 0.6) * halo * tip;
	float hot = edge * 0.8 * smoothstep(1.0, 4.0, energy * fade);  // яркая черта белая, гаснущая возвращает себе цвет
	ALBEDO = (mix(color, vec3(1.0), hot) * edge + color * glow) * energy * fade;
	ALPHA = clamp(inside * dark + edge * 0.6, 0.0, 1.0) * fade;
}
