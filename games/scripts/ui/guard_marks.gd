class_name GuardMarks
extends Control
## Что игрок видит и слышит от стражи: знак над тем, кто заметил, сколько осталось до крика, тревога, дорога к знамени.

const ALERT := Color(1.0, 0.46, 0.16)
const DOUBT := Color(0.98, 0.88, 0.62)
const RED := Color(1.0, 0.24, 0.16)

var garrison: Garrison
var trophy: Trophy
var camera: Camera3D
var hero: Mage
var _flash := {}                      ## боец -> сколько ещё горит знак после крика
var _big := ""
var _small := ""
var _say := 0.0
var _long := 1.0
var _color := Look.PALE
var _t := 0.0

func setup(g: Garrison, t: Trophy, cam: Camera3D, who: Mage) -> void:
	garrison = g
	trophy = t
	camera = cam
	hero = who
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.noticed.connect(func(f: Fighter) -> void: Sfx.play("notice", f.chest(), 2.0))
	g.alarmed.connect(func(f: Fighter) -> void:
		Sfx.flat("horn", -2.0)
		Fx.ring(f.global_position, 4.0, RED, 0.7, 2.4)
		for q in g.guards: if q.who.alive() and not q.housed: _flash[q.who] = 1.1
		say("Тревога", "Теперь знают все", 1.8, RED))
	g.gave_up.connect(func() -> void: say("", "Стража отстала. На постах они залечат раны", 3.0))

func say(big: String, small: String, time: float, c := Look.PALE) -> void:
	_big = big; _small = small; _say = time; _long = time; _color = c

func _process(dt: float) -> void:
	_t += dt
	_say = maxf(0.0, _say - dt)
	for f: Fighter in _flash.keys():
		_flash[f] -= dt
		if _flash[f] <= 0.0 or not is_instance_valid(f) or not f.alive(): _flash.erase(f)
	queue_redraw()

func _draw() -> void:
	if garrison == null: return
	if hero.alive():
		for g in garrison.guards: _guard(g)
		if trophy.step == Trophy.Step.WAITS: _way()
	if _say <= 0.0: return
	var a := minf(clampf((_long - _say) / 0.12, 0.0, 1.0), clampf(_say / 0.5, 0.0, 1.0))
	var y := size.y * 0.17
	if _big != "": _text(Look.TITLE, Vector2(0, y), _big, 70, Color(_color, a), 10)
	if _small != "": _text(Look.TEXT, Vector2(0, y + (42 if _big != "" else 0)), _small, 29, Color(Look.PALE if _big == "" else Look.DIM, a), 7)

func _text(font: Font, at: Vector2, s: String, px: int, c: Color, outline: int, wide := -1.0) -> void:
	var w := size.x if wide < 0.0 else wide
	draw_string_outline(font, at, s, HORIZONTAL_ALIGNMENT_CENTER, w, px, outline, Color(0.02, 0.03, 0.05, 0.85 * c.a))
	draw_string(font, at, s, HORIZONTAL_ALIGNMENT_CENTER, w, px, c)

## Точка мира на экране, прижатая к его краю.
func _on_screen(p: Vector3, edge: float) -> Vector2:
	if camera.is_position_behind(p): return Vector2(size.x * 0.5, edge)
	return camera.unproject_position(p).clamp(Vector2(edge, edge), size - Vector2(edge, 210.0))

func _guard(g: Garrison.Guard) -> void:
	if not g.who.alive(): return
	var at := g.who.get_global_transform_interpolated().origin
	if Place.now.hidden(at): return
	var p := _on_screen(at + Vector3.UP * 2.05, 46.0) + Vector2(0, -62)
	p.y = maxf(p.y, 46.0)
	if g.shout > 0.0 and not garrison.alarm:
		# «!» и кольцо, которое замыкается к крику
		var k := 1.0 - g.shout / Garrison.SHOUT
		var beat := 1.0 + 0.10 * sin(_t * (9.0 + 16.0 * k))
		var c := ALERT.lerp(RED, k)
		_disc(p, 25.0 * beat, c, k)
		_sign("!", p, int(38 * beat), c)
	elif _flash.has(g.who):
		var a := clampf(_flash[g.who] / 0.5, 0.0, 1.0)
		_disc(p, 25.0, Color(RED, a), 1.0)
		_sign("!", p, 38, Color(RED, a))
	elif g.mood == Garrison.Mood.CALM and g.doubt > 0.06:
		var a := clampf(g.doubt * 3.0, 0.0, 1.0)
		_disc(p, 21.0, Color(DOUBT, a), g.doubt)
		_sign("?", p, 31, Color(DOUBT, a))

func _disc(p: Vector2, r: float, c: Color, k: float) -> void:
	draw_circle(p, r, Color(0.03, 0.035, 0.05, 0.78 * c.a))
	draw_arc(p, r, 0, TAU, 32, Color(c, 0.28 * c.a), 3.0, true)
	if k > 0.01: draw_arc(p, r, -PI * 0.5, -PI * 0.5 + TAU * minf(k, 1.0), 32, c, 5.0, true)

func _sign(s: String, p: Vector2, px: int, c: Color) -> void:
	var w := Look.BOLD.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	draw_string(Look.BOLD, p + Vector2(-w * 0.5, px * 0.33), s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, c)

## Куда идти за знаменем: ромб над ним, а если оно за краем экрана, стрелка у края.
func _way() -> void:
	var at := Place.now.banner_at + Vector3.UP * 2.6
	var c := Color(0.50, 0.78, 1.0)
	var here := hero.get_global_transform_interpolated().origin + Vector3.UP
	var raw := camera.unproject_position(at) if not camera.is_position_behind(at) else Vector2(size.x * 0.5, -400.0)
	if Rect2(Vector2(60, 60), size - Vector2(120, 270)).has_point(raw):
		if trophy.near: return
		var p := raw + Vector2(0, 7.0 * sin(_t * 4.0))
		draw_colored_polygon(PackedVector2Array([p + Vector2(0, 20), p + Vector2(-15, -4), p + Vector2(15, -4)]), c)
		_text(Look.BOLD, p + Vector2(-200, -16), "Знамя", 27, c, 6, 400.0)
		return
	var d := (raw - camera.unproject_position(here)).normalized()
	var half := size * 0.5 - Vector2(100, 100)
	var e := size * 0.5 + d * minf(half.x / maxf(absf(d.x), 0.001), half.y / maxf(absf(d.y), 0.001))
	e.y = minf(e.y, size.y - 230.0)
	var n := Vector2(-d.y, d.x)
	e += d * 6.0 * sin(_t * 4.0)
	draw_colored_polygon(PackedVector2Array([e + d * 26, e - d * 13 + n * 18, e - d * 4, e - d * 13 - n * 18]), c)
	_text(Look.BOLD, e + Vector2(-200, 62), "Знамя", 27, c, 6, 400.0)
