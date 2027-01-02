class_name MiniMap
extends Control
## Мини-карта обычной игры, круг в правом верхнем углу. Север всегда вверху, как и на экране. Рисунок местности даёт сама карта (OpenWorld.chart).
## Пока черновик: без большой карты и без тумана.

const R := 112.0
const SPAN := 27.0                    ## столько метров от героя до края круга
const RED := Color(1.0, 0.30, 0.20)

var duel: Duel
var _pic: ImageTexture
var _of: Place                        ## с какой карты снят рисунок
var _frame := Rect2()                 ## какой кусок мира на рисунке
var _t := 0.0

func setup(d: Duel) -> void:
	duel = d
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

func _process(dt: float) -> void:
	_t += dt
	visible = Story.on and duel.journey.on() and duel.journey.world != null and duel.hud.visible and not duel.village.busy()
	if visible: queue_redraw()

func _mid() -> Vector2: return Vector2(size.x - 40.0 - R, 96.0 + R)

## Точка мира на карте; край: прижать к ободку, если дальше.
func _at(p: Vector3, edge := false) -> Vector2:
	var off := BuiltArena.v2(p - duel.hero.global_position) / SPAN * R
	return _mid() + (off.limit_length(R - 9.0) if edge else off)
func _seen(p: Vector3, spare := 6.0) -> bool: return _at(p).distance_to(_mid()) < R - spare

## Снять рисунок заново: на карте что-то построили.
func retake() -> void:
	_of = duel.arena
	_frame = (_of as OpenWorld).chart_frame()
	_pic = ImageTexture.create_from_image((_of as OpenWorld).chart())

func _draw() -> void:
	if duel.journey.world == null: return
	var w := duel.journey.world
	if w == null: return
	if _of != w: retake()
	var mid := _mid()
	var here := BuiltArena.v2(duel.hero.global_position)
	draw_circle(mid, R + 5.0, Color(0.02, 0.025, 0.035, 0.72))
	var pts := PackedVector2Array()
	var uv := PackedVector2Array()
	for i in 64:
		var d := Vector2.from_angle(TAU * i / 64.0)
		pts.append(mid + d * R)
		uv.append((here + d * SPAN - _frame.position) / _frame.size)
	draw_colored_polygon(pts, Color(1, 1, 1, 0.92), uv, _pic)
	for i: int in w.road.stones:
		var p := BuiltArena.v3(OpenWorld.RESTS[i].stone)
		if _seen(p): _gem(_at(p), 6.5, Road.VEIN if (w.road.stones[i] as Road.Waystone).lit else Color(0.30, 0.42, 0.58))
	for f in w._fires: if _seen(f.global_position): draw_circle(_at(f.global_position), 4.0, Color(1.0, 0.60, 0.22))
	if _seen(BuiltArena.v3(Wilds.CAMP_FIRE)): draw_circle(_at(BuiltArena.v3(Wilds.CAMP_FIRE)), 4.0, Color(1.0, 0.60, 0.22))
	if _seen(w.banner_at): _gem(_at(w.banner_at), 7.0, Road.VEIN if Story.taken.has(Fort.ID) else RED)
	for v in w.folk: if v.visible and _seen(v.global_position): _dot(v.global_position, 5.0, Color(0.98, 0.90, 0.62))
	for f in duel.enemies(): if f.alive() and duel.journey.bands.awake(f) and _seen(f.global_position): _dot(f.global_position, 5.0, RED)
	var g := duel.journey.guide
	if g.on:
		var to := BuiltArena.v3(g.line[-1])
		_gem(_at(to, true), 8.0 + sin(_t * 3.0), Guide.COLOR)
	_arrow(mid)
	draw_arc(mid, R + 2.0, 0, TAU, 72, Color(0.62, 0.56, 0.44, 0.95), 3.0, true)

func _dot(p: Vector3, r: float, c: Color) -> void:
	draw_circle(_at(p), r + 1.5, Color(0.02, 0.02, 0.03, 0.8))
	draw_circle(_at(p), r, c)

func _gem(p: Vector2, r: float, c: Color) -> void:
	for q: Array in [[r + 2.0, Color(0.02, 0.02, 0.03, 0.8)], [r, c]]:
		var k: float = q[0]
		draw_colored_polygon(PackedVector2Array([p + Vector2(0, -k), p + Vector2(k * 0.75, 0), p + Vector2(0, k), p + Vector2(-k * 0.75, 0)]), q[1])

func _arrow(p: Vector2) -> void:
	var d := BuiltArena.v2(duel.hero.facing()).normalized()
	var n := d.orthogonal()
	for q: Array in [[1.35, Color(0.02, 0.02, 0.03, 0.85)], [1.0, Color(0.85, 0.95, 1.0)]]:
		var k: float = q[0]
		draw_colored_polygon(PackedVector2Array([p + d * 12 * k, p - d * 8 * k + n * 8 * k, p - d * 4 * k, p - d * 8 * k - n * 8 * k]), q[1])
