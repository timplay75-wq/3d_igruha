class_name VillageMarks
extends Control
## Всё, что в деревне пишут поверх картинки: имена жителей и «поговорить», цифры урона, здоровье манекена и итог серии, подсказки.

const STEEL := Color(0.72, 0.80, 0.90)
const LIFE := 1.15                    ## сколько живёт цифра
const MERGE := 0.35                   ## мелкий урон чаще этого складывается в одну цифру

class Number:
	var at: Vector3
	var sum := 0.0
	var age := 0.0
	var since := 0.0                  ## сколько не прибавлялось
	var side := 0.0
	var size := 40.0
	var color := Color.WHITE
	var drips := false
	var held := false
	var lift := 0.0                          ## насколько подвинута вверх, чтобы не лечь на новую
	var who: Dummy

var life: VillageLife
var _numbers: Array[Number] = []
var _toast := ""
var _toast_t := 9.0
var _slow := {}                       ## манекен: медленный хвост полоски

func setup(l: VillageLife) -> void:
	life = l
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false

func clear() -> void:
	_numbers.clear()
	_slow.clear()
	_toast_t = 9.0

func toast(s: String) -> void:
	_toast = s
	_toast_t = 0.0

func hit(h: Hit, dealt: float, who: Dummy) -> void:
	if h.source == life.duel.hero and not h.drips(): life.duel.hud._hit_mark = 1.0
	var drips := h.drips()
	if drips:
		for q in _numbers:
			if q.drips and q.who == who and q.since < MERGE:
				q.sum += dealt
				q.since = 0.0
				q.age = minf(q.age, 0.25)
				return
	var n := Number.new()
	n.who = who
	n.at = who.global_position + Vector3.UP * 1.9
	n.sum = dealt
	n.drips = drips
	for q in _numbers: if q.who == who and q.age < 0.45: q.lift += 34.0
	n.held = h.held
	n.side = randf_range(-46.0, 46.0) if not drips else 74.0
	n.size = 30.0 if drips or h.held else clampf(34.0 + dealt * 0.7, 36.0, 74.0)
	n.color = STEEL if h.held else Look.FIRE if h.burns or h.kind in [Hit.Kind.BURN, Hit.Kind.FLAME] else Look.ICE if h.kind == Hit.Kind.ICE or h.chill > 0.0 else Color(1.0, 0.95, 0.82)
	_numbers.append(n)

func _process(dt: float) -> void:
	if not visible: return
	_toast_t += dt
	for q in _numbers: q.age += dt; q.since += dt
	_numbers = _numbers.filter(func(q: Number) -> bool: return q.age < LIFE)
	for d in Place.now.dummies: _slow[d] = maxf(d.hp, move_toward(_slow.get(d, d.hp), d.hp, dt * 45.0))
	queue_redraw()

func _text(font: Font, at: Vector2, s: String, px: int, c: Color, outline := 6) -> void:
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	at.x -= w * 0.5
	draw_string_outline(font, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, outline, Color(0.02, 0.03, 0.05, 0.85 * c.a))
	draw_string(font, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, c)

func _draw() -> void:
	if not life.on or life.duel.state != Duel.State.FIGHT: return
	var cam := life.duel.camera
	for v in Place.now.folk: if not cam.is_position_behind(v.head()): _villager(v, cam.unproject_position(v.head()))
	for d in Place.now.dummies: _dummy(d, cam)
	for q in _numbers:
		var k := q.age / LIFE
		var pop := 1.0 + 0.5 * maxf(0.0, 1.0 - q.age / 0.12)
		var p := cam.unproject_position(q.at) + Vector2(q.side, -46.0 - q.lift - 74.0 * (1.0 - pow(1.0 - k, 2.0)))
		var s := "%d" % roundi(q.sum) if q.sum >= 1.0 else "%.1f" % q.sum if q.sum > 0.04 else "0"
		_text(Look.BOLD, p, s + (" в щит" if q.held else ""), int(q.size * pop), Color(q.color, 1.0 - smoothstep(0.65, 1.0, k)), 8)
	if _toast_t < 2.8 and not life.busy():
		var a := minf(clampf(_toast_t / 0.2, 0.0, 1.0), clampf((2.8 - _toast_t) / 0.4, 0.0, 1.0))
		_text(Look.TEXT, Vector2(size.x * 0.5, 64), _toast, 30, Color(Look.PALE, a), 7)

func _villager(v: Villager, p: Vector2) -> void:
	if not Rect2(Vector2.ZERO, size).grow(60).has_point(p): return
	if v.says != "": _text(Look.BOLD, p + Vector2(0, -14), v.says, 30, Color(1.0, 0.86, 0.62), 7); return
	var mine := v == life.near and not life.busy()
	var far := v.global_position.distance_to(life.duel.hero.global_position)
	var a := 1.0 if mine else 0.85 * (1.0 - smoothstep(6.0, 10.0, far))
	if a <= 0.0 or life.busy(): return
	_text(Look.BOLD, p + Vector2(0, -12), v.title, 27 if mine else 23, Color(1.0, 0.9, 0.72, a), 6)
	if not mine: return
	var key := Settings.hint("use")
	var say := "Поговорить"
	var kw := Look.BOLD.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x + 18.0
	var sw := Look.BOLD.get_string_size(say, HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x
	var x := p.x - (kw + 10.0 + sw) * 0.5
	draw_style_box(_cap(), Rect2(x, p.y - 72, kw, 28))
	draw_string(Look.BOLD, Vector2(x, p.y - 50), key, HORIZONTAL_ALIGNMENT_CENTER, kw, 21, Look.PALE)
	_text(Look.BOLD, Vector2(x + kw + 10.0 + sw * 0.5, p.y - 50), say, 23, Color.WHITE, 6)

var _box: StyleBoxFlat
func _cap() -> StyleBoxFlat:
	if _box == null: _box = Look.box(Color(0.13, 0.17, 0.24, 0.98), Color(0.45, 0.56, 0.70, 0.9), 1, 5)
	return _box

func _dummy(d: Dummy, cam: Camera3D) -> void:
	var p := cam.unproject_position(d.global_position + Vector3.UP * 2.05)
	if not Rect2(Vector2.ZERO, size).grow(80).has_point(p): return
	life.duel.hud.bar_on(self, Rect2(p - Vector2(66, 18), Vector2(132, 12)), d.hp / d.hp_max, Look.HP, _slow.get(d, d.hp) / d.hp_max)
	var a := d.fresh()
	if a <= 0.0 or d.hits == 0: return
	var low := cam.unproject_position(d.global_position) + Vector2(0, 62)
	_text(Look.BOLD, low, "Всего %d" % roundi(d.sum), 28, Color(Look.PALE, a), 7)
	_text(Look.TEXT, low + Vector2(0, 28), "%s, %d в секунду" % [Roster.many(d.hits, ["удар", "удара", "ударов"]), roundi(d.rate())], 22, Color(Look.DIM, a), 6)
