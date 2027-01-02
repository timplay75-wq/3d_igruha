class_name Hamlet
extends "res://scripts/arena/maps/village.gd"
## Деревня на общей карте: отдельный узел, который карта ставит в HOME. Бывает разрушенной (whole = false) и отстроенной.
## Землю и траву под ней рисует общая карта, здесь дома, частокол, жители и столкновения. Размеры и места те же, что у мирной деревни мастерской.
## Все числа отсчитываются от колодца. Препятствия карта забирает себе через lend().

const BOX := Rect2(-20, -13, 40, 26)
const SOOT := "1f1915"
const CHAR := "2c231c"
const FRESH := "b9935f"               ## новые доски там, где чинили
## Дома: место, размер, куда дверь, крыша, стены и сколько от дома осталось после налёта.
const HOMES: Array[Array] = [[Vector2(-13.0, -10.9), Vector2(5.0, 4.0), 0.0, "7a4a38", "b7a586", 0.75], [Vector2(-5.6, -11.2), Vector2(5.0, 3.8), 0.0, "5f5a4a", "c0b195", 0.35],
	[Vector2(12.6, -10.8), Vector2(5.2, 3.8), 0.0, "56594f", "b7a586", 0.6], [Vector2(-17.3, -5.6), Vector2(4.6, 4.2), -90.0, "6b5340", "c0b195", 0.2]]
const SOUTH := Vector2(3.2, 13.0)     ## вторые ворота, к зелёной зоне (Wilds). В разрушенной деревне завалены
const TO_SOUTH: Array[Vector2] = [Vector2(0, 0), Vector2(2.4, 5.0), Vector2(3.2, 10.0), Vector2(3.2, 15.6)]
const HEALER := Vector2(-2.9, 2.2)    ## здесь лекарь встречает героя
const GUEST := Vector2(-4.7, 3.0)     ## а здесь герой оказывается, когда деревню отстроили

var whole := false

# это не карта, а часть карты: место «где мы сейчас» остаётся за общей
func _enter_tree() -> void: pass
func _exit_tree() -> void: pass

func _ready() -> void:
	rng.seed = hash("hamlet")
	kit.rng.seed = rng.seed
	kit.arena = self
	kit.around = "own"
	_body = _still(Combat.LAYER_WORLD)
	_low_body = _still(Combat.LAYER_LOW)
	_paints()
	# у ворот контур разомкнут
	outline = PackedVector2Array([Vector2(-20, -2.4), Vector2(-20, -10), Vector2(-17, -13), Vector2(17, -13), Vector2(20, -10), Vector2(20, 10), Vector2(17, 13), SOUTH + Vector2(2.3, 0), SOUTH - Vector2(2.3, 0), Vector2(-17, 13), Vector2(-20, 10), Vector2(-20, 2.4)])
	rim_wall(0.0, 0, 7)
	if not whole: rim_wall(0.0, 7, 8)                                    # проём южных ворот завален
	rim_wall(0.0, 8, outline.size() - 1)
	_greens()
	if whole: _settle(); _gate(false); _south_gate(); _people(); _repairs()
	else: _ruin()
	pits.clear()
	if not kit.on: return
	kit.finish()
	for f in find_children("Fire_*", "Node3D", true, false): _fire(f as Node3D)

func _people() -> void:
	super()
	_person("healer_home", HEALER, -75.0, 2.8)

func calm(p: Vector3) -> bool:
	var q := v2(p - position)
	return whole and BOX.grow(0.6).has_point(q) and not YARD.has_point(q)

## Отдать карте препятствия и всё, что она знает о жителях, в её координатах.
func lend(to: BuiltArena) -> void:
	var o := v2(position)
	for q: Array in solids: to.solids.append([q[0], q[1] + o] + q.slice(2))
	for q: Array in lows: to.lows.append([q[0] + o, q[1] + o, q[2]])
	for c in covers: to.covers.append(c + Vector3(o.x, 0, o.y))
	to.folk.append_array(folk)
	to.dummies.append_array(dummies)
	to.hushed = whole

## До ближайшей тропинки, по которой здесь ходят. p от колодца.
static func path_at(p: Vector2) -> float:
	if not BOX.grow_side(SIDE_BOTTOM, 3.0).has_point(p): return INF
	var d := p.length() - 3.4
	for w in WAYS:
		var line: Array = w[0]
		for i in line.size() - 1: d = minf(d, _to_line(p, line[i], line[i + 1]) - (w[1] as float) * 0.5 + 1.0)
	for i in TO_SOUTH.size() - 1: d = minf(d, _to_line(p, TO_SOUTH[i], TO_SOUTH[i + 1]) + 0.1)
	return d if not YARD.has_point(p) else 0.0

func restart() -> void:
	for d in dummies: d.reset(d.global_position, d.global_position + Vector3.LEFT)

## Трава и цветы там, где не ходят и не стоит ничего.
func _greens() -> void:
	if not kit.on: return
	for i in 900:
		var p := Vector2(kit.r(-19.4, 19.4), kit.r(-12.4, 12.4))
		if path_at(p) < 1.2: continue
		if i % 4 != 0: kit.tuft(v3(p, -0.05), kit.r(0.6, 1.2) * (1.0 if whole else 0.8))
		elif whole and kit._noise.get_noise_2d(p.x * 1.5 + 20.0, p.y * 1.5) > 0.05: _spray(v3(p, -0.05), kit.r(0.5, 0.8), MapKit.tint(kit.pick(["cfc8a4", "b98f9a", "c9ad5a"])))

# ================================================================ отстроено
func _gap(p: Vector2) -> bool: return p.y > 12.0 and absf(p.x - SOUTH.x) < 2.5

## Южные ворота распахнуты внутрь, за ними луг.
func _south_gate() -> void:
	for s: float in [-1.0, 1.0]:
		var x := SOUTH.x + s * 2.5
		_log(Vector3(x, 0, 13.3), Vector3(x, 1.5, 13.3), 0.24, DARK, 9)
		if kit.on: kit.drum(Transform3D(Basis.IDENTITY, Vector3(x, 1.5, 13.3)), 0.28, 0.06, 0.3, MapKit.tint("7a4a38"), 9)
		_leaf(_spot(Vector2(x + s * 0.05, 12.0), 90.0 - 4.0 * s))
		solid_box(Vector2(x + s * 0.05, 12.0), Vector2(0.2, 2.4)); covers.pop_back()

## Следы ремонта: светлые заплаты, штабель досок, леса у дома, который ещё не достроили.
func _repairs() -> void:
	solid_box(Vector2(-1.6, -9.4), Vector2(1.9, 0.8)); covers.pop_back()
	if not kit.on: return
	for y in 3: for k in 4 - y % 2: _board(_spot(Vector2(-1.6, -9.4), 0.0), Vector3(0, 0.08 + 0.13 * y, -0.3 + 0.2 * k), Vector3(1.8 + kit.r(-0.1, 0.1), 0.11, 0.18), FRESH)
	# новые колья в частоколе
	for q: Array in [[Vector2(-20, 6.4), 5, Vector2(0, 0.34)], [Vector2(-9, -13), 7, Vector2(0.34, 0)], [Vector2(8, 13), 6, Vector2(0.34, 0)], [Vector2(20, -3), 5, Vector2(0, 0.34)]]:
		for k in int(q[1]):
			var p: Vector2 = q[0] + q[2] * k
			p += p.normalized() * 0.33
			_post(p, lerpf(2.5, 0.75, smoothstep(-9.0, 9.0, p.y)) + kit.r(0.0, 0.2), FRESH)
	# леса у стены среднего дома
	var o := _spot(Vector2(-5.6, -8.45), 0.0)
	for x: float in [0.4, 2.3]:
		_log(o * Vector3(x, 0, 0), o * Vector3(x, 2.7, 0), 0.06, FRESH, 6)
		_board(o, Vector3(x, 1.72, -0.2), Vector3(0.1, 0.1, 0.6), FRESH)
	for z: float in [-0.35, -0.12]: _board(o, Vector3(1.35, 1.8, z), Vector3(2.3, 0.06, 0.22), FRESH)
	_log(o * Vector3(0.4, 0.4, 0), o * Vector3(2.3, 1.6, 0), 0.04, FRESH, 5)

## В отстроенной деревне часть дранки новая.
func _house(at: Vector2, size: Vector2, turn: float, roof: String, wall_: String) -> void:
	_new = {-13: Vector3(0.16, 0.75, 0.2), 13: Vector3(-0.26, 0.3, 0.26), -17: Vector3(0.05, 0.6, 0.17)}.get(roundi(at.x), Vector3.ZERO)
	super(at, size, turn, roof, wall_)
	_new = Vector3.ZERO

var _new := Vector3.ZERO              ## заплата на крыше: x, t середина, z радиус
func _shingles(o: Transform3D, size: Vector2, sz: float, top: float, tone: Callable, bare := false) -> void:
	var patch := _new
	super(o, size, sz, top, tone if patch == Vector3.ZERO or sz < 0.0 else func(x: float, t: float) -> Color:
		return MapKit.tint("a8855a") if maxf(absf(x - patch.x), absf(t - patch.y) * 0.6) + 0.13 * kit._noise.get_noise_2d(x * 17.0, t * 11.0 + patch.x * 50.0) < patch.z * 0.8 else tone.call(x, t), bare)

# ================================================================ разрушено
func _ruin() -> void:
	_broken_fence()
	_paving()
	_broken_well()
	for q in HOMES: _burnt(q[0], q[1], q[2], q[3], q[4], q[5])
	_broken_smithy(SMITHY)
	_broken_stall(STALL)
	_broken_yard()
	_trampled(Vector2(13.6, 10.2), Vector2(8.0, 3.2)); _trampled(Vector2(-15.4, 9.6), Vector2(5.4, 3.0))
	_flipped_cart(Vector2(-9.4, 9.8), 24.0)
	_gate_down()
	_south_blocked()
	# сено сгорело, бочки и ящики разбиты
	for q: Vector2 in [Vector2(-6.0, 11.3), Vector2(-4.8, 11.5)]: _ashes(q, 0.9)
	_hay(Vector2(-5.5, 10.0), 15.0)
	_hearth(Vector3(-5.4, 0.5, 11.2), 1.5, 7.0, 2.4)
	for q: Vector2 in [Vector2(-9.2, -11.6), Vector2(8.4, -11.4)]: _barrel(q)
	for q: Vector2 in [Vector2(-1.2, -9.6), Vector2(8.0, -8.0), Vector2(-12.4, 3.2), Vector2(1.6, 7.4), Vector2(6.6, 6.8)]: _smashed(q)
	for q: Vector2 in [Vector2(0.6, 9.8), Vector2(6.0, 9.6)]: solid_round(q, 0.4); _leafy(v3(q), 0.8, true)
	solid_round(Vector2(-12.0, 6.4), 0.35)
	if kit.on: _snag(Vector2(-12.0, 6.4))
	_plank_bench(Vector2(4.4, 5.3), 40.0)
	if not kit.on: return
	# скамья опрокинута
	var o := _spot(Vector2(-4.0, 5.6), -20.0)
	for z: float in [0.1, 0.35]: _board(o, Vector3(0, z, 0.1), Vector3(1.6, 0.22, 0.07), "8a6a48", Basis(Vector3.RIGHT, 0.2))
	for q: Array in [[Vector2(-8.4, 0.6), 1.7], [Vector2(0.9, -3.6), 1.4], [Vector2(-5.5, 10.9), 2.3], [Vector2(-15.0, 1.2), 1.5], [Vector2(7.2, 1.6), 1.6], [Vector2(-14.6, -5.0), 2.2], [Vector2(-5.2, -8.4), 2.0], [Vector2(3.0, -7.6), 2.0], [Vector2(12.0, -8.3), 1.9], [Vector2(12.8, 1.0), 1.8]]: _soot(q[0], q[1])
	for i in 12: _arrow(Vector2(kit.r(-15, 7), kit.r(-6, 7)))
	for i in 160:
		var p := Vector2(kit.r(-17, 17), kit.r(-9, 11))
		if i % 3 == 0: _board(_spot(p, kit.r(0, 180)), Vector3(0, 0.0, 0), Vector3(kit.r(0.2, 0.8), 0.04, kit.r(0.06, 0.16)), kit.pick([SOOT, CHAR, "5d4530"]))
		else: kit.rock(v3(p, -0.01), kit.r(0.03, 0.09), MapKit.tint(kit.pick(["2a2521", "4b453d", "1c1815"])), 0.6)
	_cinders()

## Сгоревший дом. left: сколько осталось, от 0 до 1. На том же месте и того же размера, что целый.
func _burnt(at: Vector2, size: Vector2, turn: float, roof: String, wall_: String, left: float) -> void:
	solid_box(at, size + Vector2.ONE * 0.2, turn)
	if not kit.on: return
	var o := _spot(at, turn)
	var h := size * 0.5
	const HIGH := 2.35
	kit.stone(o * Transform3D(Basis.IDENTITY, Vector3(0, 0.16, 0)), Vector3(size.x + 0.25, 0.4, size.y + 0.25), MapKit.tint("57534b"), 0.05)
	kit.stone(o * Transform3D(Basis.IDENTITY, Vector3(0, 0.37, 0)), Vector3(size.x - 0.3, 0.06, size.y - 0.3), MapKit.tint("171310"), 0.01, 0.0)
	var door := -h.x * 0.38
	var plaster := MapKit.tint(wall_)
	# стены кусками разной высоты, у выгоревшего края чёрные. Задняя выше передней
	for w: Array in [[Vector3(-h.x, 0, h.y), Vector3.RIGHT, size.x, 0.72], [Vector3(-h.x, 0, -h.y), Vector3.RIGHT, size.x, 1.25], [Vector3(-h.x, 0, -h.y), Vector3.BACK, size.y, 1.0], [Vector3(h.x, 0, -h.y), Vector3.BACK, size.y, 1.0]]:
		var n := int(w[2] / 0.42)
		var wide: float = w[2] / n
		var way: Vector3 = w[1]
		for i in n:
			var p: Vector3 = w[0] + way * wide * (i + 0.5)
			var edge := pow(absf((i + 0.5) / n - 0.5) * 2.0, 3.0)
			var high := clampf(HIGH * (left * w[3] + 0.30 * edge + 0.5 * kit._noise.get_noise_2d((at.x + p.x) * 3.1, (at.y + p.z) * 3.1)) + kit.r(-0.12, 0.12), 0.18, HIGH)
			if w[3] < 0.9 and absf(p.x - door) < 0.6: continue
			var turned := Basis.IDENTITY if way == Vector3.RIGHT else Basis(Vector3.UP, PI * 0.5)
			var gone := clampf(1.15 - high / HIGH, 0.0, 0.8)
			for y in ceili(high / 0.6):
				var low := y * 0.6
				var tall_ := minf(0.6, high - low)
				var black := clampf(gone * 0.7 + (low + tall_) / high * 0.45 * (1.0 if high < HIGH - 0.05 else 0.4) + kit.r(-0.12, 0.12), 0.0, 0.92)
				kit.stone(o * Transform3D(turned, p + Vector3.UP * (0.36 + low + tall_ * 0.5)), Vector3(wide * 1.01, tall_ * 1.01, 0.2), plaster.lerp(MapKit.tint(SOOT), black), 0.012, 0.0)
	for sx: float in [-1.0, 1.0]: for sz: float in [-1.0, 1.0]:
		var tall_ := minf(2.5, HIGH * (left + 0.35) + kit.r(-0.3, 0.4) + (0.3 if sz < 0.0 else 0.0))
		_board(o, Vector3(sx * h.x, 0.3 + tall_ * 0.5, sz * h.y), Vector3(0.24, tall_, 0.24), SOOT, Basis(Vector3.BACK, kit.r(-0.04, 0.04)))
	# косяк и сорванная дверь
	for s: float in [-0.6, 0.6]: _board(o, Vector3(door + s, 1.1, h.y), Vector3(0.14, 1.7, 0.18), CHAR)
	if left > 0.3: _board(o, Vector3(door, 1.98, h.y), Vector3(1.4, 0.16, 0.18), CHAR, Basis(Vector3.BACK, 0.07))
	for k in 4: _board(o, Vector3(door + 0.5 + 0.22 * k, 0.06, h.y + 1.05), Vector3(0.21, 0.07, 1.7), "4a3323", Basis(Vector3.UP, 0.35))
	# крыша: у крепкого дома задний скат с дырой, иначе упавшие балки
	var top := HIGH + 0.2 + h.y * 0.85
	if left > 0.5:
		for sx: float in [-1.0, 1.0]: _board(o, Vector3(sx * h.x, (HIGH + top) * 0.5, 0), Vector3(0.16, top - HIGH + 0.2, 0.18), SOOT)
		_board(o, Vector3(0, top, 0), Vector3(size.x + 0.5, 0.16, 0.2), SOOT)
		for sz: float in [-1.0, 1.0]:
			var hole := Vector2((0.2 if at.x < 0.0 else -0.22) * sz, 0.5)
			var wide := (0.34 if sz > 0.0 else 0.22) * (1.7 - left)
			_shingles(o, size, sz, top, func(x: float, t: float) -> Color:
				var d := Vector2(x - hole.x, (t - hole.y) * 0.6).length() + 0.16 * kit._noise.get_noise_2d(x * 14.0 + at.x, t * 9.0)
				return Color(0, 0, 0, 0) if d < wide else MapKit.tint(roof).lerp(MapKit.tint(SOOT), clampf(1.0 - (d - wide) * 3.2, 0.15, 0.95)), true)
	else:
		for i in 7:
			var s := -1.0 if i % 2 == 0 else 1.0
			_log(o * Vector3(kit.r(-0.8, 0.8) * h.x, 0.4, kit.r(-0.6, 0.6) * h.y), o * Vector3(kit.r(-0.95, 0.95) * h.x, kit.r(1.0, 2.3) * (left + 0.55), s * h.y * 0.98), 0.085, SOOT, 6)
		for i in 9: _board(_spot(at, turn + kit.r(-50, 50)), Vector3(kit.r(-0.7, 0.7) * h.x, 0.45 + kit.r(0, 0.25), kit.r(-0.6, 0.6) * h.y), Vector3(kit.r(0.7, 1.6), 0.07, 0.2), kit.pick([SOOT, CHAR]), Basis(Vector3.BACK, kit.r(-0.3, 0.3)))
	# труба стоит и на пепелище
	for k in (8 if left > 0.5 else 6): kit.stone(o * Transform3D(Basis(Vector3.UP, kit.r(-0.08, 0.08)), Vector3(h.x * 0.55 + kit.r(-0.03, 0.03), 0.55 + 0.4 * k, -h.y * 0.35)), Vector3(0.8, 0.4, 0.8), MapKit.tint("5d5850").lerp(MapKit.tint(SOOT), 0.25 + 0.08 * k))
	# у стен дранка и обломки
	for i in 26:
		var a := kit.r(0, TAU)
		var p := Vector3(cos(a) * (h.x + kit.r(0.15, 1.0)), 0.02, sin(a) * (h.y + kit.r(0.15, 1.1)))
		if i % 2 == 0: kit.stone(o * Transform3D(Basis(Vector3.UP, a * 3.0) * Basis(Vector3.RIGHT, kit.r(-0.3, 0.3)), p), Vector3(0.4, 0.05, 0.5), MapKit.tint(roof).lerp(MapKit.tint(SOOT), kit.r(0.2, 0.9)), 0.012)
		else: kit.rock(o * p, kit.r(0.08, 0.24), MapKit.tint(kit.pick([SOOT, "4b453d", "6d6a60"])), 0.7)
	_smoke(o * Vector3(0, 1.2, 0), 1.0)
	if left < 0.7: _hearth(o * Vector3(-h.x * 0.35, 0.55, h.y * 0.2), 1.5, 7.5, 2.6)
	if left < 0.3: _hearth(o * Vector3(h.x * 0.6, 0.5, h.y * 0.55), 1.1, 5.0, 1.6)
	if left > 0.5: _hearth(o * Vector3(h.x * 0.25, top - 0.75, h.y * 0.35), 1.2, 6.0, 2.0)

func _broken_fence() -> void:
	if not kit.on: return
	for i in outline.size() - 1:
		var a := outline[i]
		var b := outline[i + 1]
		var n := int(a.distance_to(b) / 0.34)
		for k in n:
			var p := a.lerp(b, (k + 0.5) / n)
			var bad := kit._noise.get_noise_2d(p.x * 0.75 + 7.0, p.y * 0.75)
			p += p.normalized() * 0.25
			var high := lerpf(2.5, 0.75, smoothstep(-9.0, 9.0, p.y)) + kit.r(-0.1, 0.14)
			if bad < 0.10: _post(p, high, null if bad < -0.05 else CHAR); continue
			# обломан и обгорел; рядом лежит верхушка
			var stub := kit.r(0.15, 0.55) * high
			_log(v3(p, -0.1), v3(p + Vector2(kit.r(-0.1, 0.1), kit.r(-0.1, 0.1)), stub), 0.165, SOOT, 6)
			if k % 2 == 0:
				var q := p - p.normalized() * kit.r(0.7, 1.5)
				var way := Vector2.from_angle(kit.r(0, TAU)) * high * 0.33
				_log(v3(q - way, 0.13), v3(q + way, 0.13), 0.15, kit.pick([CHAR, "5d4530"]), 6)

## Ворота выбиты: одна створка лежит, другая висит на петле.
func _gate_down() -> void:
	for s: float in [-1.0, 1.0]: _log(Vector3(-20.3, 0, s * 2.5), Vector3(-20.3 + 0.1 * s, 2.1 if s < 0.0 else 1.2, s * 2.5), 0.24, SOOT, 9)
	if not kit.on: return
	_leaf(Transform3D(Basis(Vector3.UP, 0.5) * Basis(Vector3.RIGHT, PI * 0.5), Vector3(-17.8, 0.06, 0.2)))
	_leaf(Transform3D(Basis(Vector3.UP, -0.5) * Basis(Vector3.BACK, 0.22), Vector3(-19.5, 0.0, -2.3)))

## Южные ворота завалены: брёвна, камни, обгорелая створка.
func _south_blocked() -> void:
	if not kit.on: return
	for i in 9: kit.rock(v3(SOUTH + Vector2(kit.r(-2.2, 2.2), kit.r(-0.5, 0.7)), 0.1), kit.r(0.3, 0.6), MapKit.tint(kit.pick(["57534b", "4b453d", "6d6a60"])))
	for q: Array in [[Vector2(-2.3, -0.7), Vector2(1.9, 0.5), 0.35], [Vector2(2.2, -0.6), Vector2(-1.6, 0.6), 0.62], [Vector2(-1.4, -1.0), Vector2(2.4, 0.1), 0.25]]: _log(v3(SOUTH + q[0], q[2] * 0.4), v3(SOUTH + q[1], q[2] * 1.5), 0.17, CHAR, 7)
	_leaf(Transform3D(Basis(Vector3.UP, 0.3) * Basis(Vector3.RIGHT, PI * 0.5 - 0.35), v3(SOUTH + Vector2(0.4, -0.6), 0.35)))

func _broken_well() -> void:
	solid_round(Vector2.ZERO, 1.0); covers.pop_back()
	if not kit.on: return
	for row in 3:
		for i in 11:
			if row == 2 and i in [2, 3, 4, 7] or row == 1 and i == 3: continue
			var a := TAU * (i + 0.5 * (row % 2)) / 11.0
			kit.stone(Transform3D(Basis(Vector3.UP, a), Vector3(sin(a) * 0.85, 0.14 + 0.27 * row, cos(a) * 0.85)), Vector3(0.5, 0.26, 0.32))
	for i in 5: kit.rock(Vector3(kit.r(0.9, 1.7), 0.1, kit.r(-0.4, 1.2)), kit.r(0.14, 0.24))
	kit.plate(_arc(Vector2.ZERO, 0.75, 0, 330, 12), 0.35, MapKit.tint("20343c"))
	_log(Vector3(-0.95, 0, 0), Vector3(-0.95, 2.0, 0), 0.08, DARK)
	_log(Vector3(0.95, 0, 0), Vector3(1.0, 0.95, 0.05), 0.08, SOOT)
	_log(Vector3(-0.98, 1.45, 0), Vector3(0.9, 0.8, 0.25), 0.075, null, 8)
	for k in 4: _board(Transform3D.IDENTITY, Vector3(1.5 + 0.3 * k, 0.05, 1.5 + 0.1 * k), Vector3(0.28, 0.06, 0.74), "7a4a38", Basis(Vector3.UP, 0.5 + 0.2 * k))

func _broken_smithy(at: Vector2) -> void:
	solid_box(at + Vector2(0, -1.1), Vector2(6.0, 1.7))
	solid_round(at + Vector2(0.2, 1.25), 0.36); covers.pop_back()
	if not kit.on: return
	var o := _spot(at, 0.0)
	for row in 4: for k in 8 - row % 2:
		if row * 0.4 > 1.1 + 1.6 * kit._noise.get_noise_2d(k * 2.1, 5.0): continue
		kit.stone(o * Transform3D(Basis.IDENTITY, Vector3(-2.63 + 0.75 * (k + 0.5 * (row % 2)), 0.2 + 0.4 * row, -1.75)), Vector3(0.73, 0.39, 0.42), MapKit.tint("4d4942"))
	for x: float in [-0.5, 0.5]: for y: float in [0.2, 0.58]: kit.stone(o * Transform3D(Basis.IDENTITY, Vector3(-1.4 + x, y, -0.85)), Vector3(0.98, 0.38, 1.3))
	for k in 3: kit.stone(o * Transform3D(Basis(Vector3.UP, kit.r(-0.1, 0.1)), Vector3(-1.4, 1.0 + 0.36 * k, -1.6)), Vector3(1.05, 0.36, 0.8), MapKit.tint("3b3631"))
	for i in 12: kit.rock(o * Vector3(kit.r(-2.8, 1.0), 0.12, kit.r(-0.1, 0.9)), kit.r(0.12, 0.28), MapKit.tint("4d4942"))
	# навес рухнул на горн
	_log(o * Vector3(-2.95, 0, -0.35), o * Vector3(-2.95, 1.1, -0.35), 0.1, SOOT)
	_log(o * Vector3(2.95, 0, -1.95), o * Vector3(2.95, 2.9, -1.95), 0.1, SOOT)
	for k in 6: _log(o * Vector3(0.3 + 0.5 * k, 0.1, 0.2 + kit.r(-0.2, 0.3)), o * Vector3(0.1 + 0.52 * k, 1.5 + kit.r(-0.3, 0.3), -1.7), 0.07, SOOT, 6)
	for i in 12: kit.stone(o * Transform3D(Basis(Vector3.RIGHT, 0.75) * Basis(Vector3.UP, kit.r(-0.4, 0.4)), Vector3(kit.r(0.2, 2.9), 0.75 + kit.r(-0.3, 0.3), -0.65)), Vector3(0.45, 0.06, 0.56), MapKit.tint(kit.pick(["5a4a3c", CHAR, SOOT])), 0.015)
	kit.drum(o * Transform3D(Basis.IDENTITY, Vector3(0.2, 0, 1.25)), 0.32, 0.29, 0.5, MapKit.tint("4a3828"), 10)
	var iron := MapKit.tint("4b4f57")
	kit.stone(o * Transform3D(Basis(Vector3.UP, 0.4), Vector3(0.2, 0.57, 1.25)), Vector3(0.34, 0.16, 0.24), iron, 0.02, 0.0)
	kit.stone(o * Transform3D(Basis(Vector3.UP, 0.4), Vector3(0.2, 0.73, 1.25)), Vector3(0.62, 0.17, 0.28), iron * 1.25, 0.03, 0.0)
	for q: Array in [[Vector3(1.6, 0.03, 1.5), 0.7], [Vector3(-1.2, 0.03, 1.7), 2.2]]: _blade(o * Transform3D(Basis(Vector3.UP, q[1]) * Basis(Vector3.RIGHT, PI * 0.5), q[0]))
	_hearth(o * Vector3(1.4, 0.5, -0.5), 1.5, 7.0, 2.4)
	_smoke(o * Vector3(0.8, 1.2, -1.0), 0.9)

func _broken_stall(at: Vector2) -> void:
	_low(at + Vector2(-1.7, 0), at + Vector2(1.7, 0), 0.7)
	solid_box(at + Vector2(0, -2.7), Vector2(4.2, 1.2))
	if not kit.on: return
	var o := _spot(at, 0.0)
	for k in 9: if not k in [3, 4, 7]: _board(o, Vector3(-1.68 + 0.42 * k, 0.40, 0.3), Vector3(0.4, 0.78 - 0.3 * float(k % 3 == 1), 0.07), null, Basis(Vector3.BACK, kit.r(-0.08, 0.08)))
	for s: float in [-1.0, 1.0]: for k in 3: _board(o, Vector3(s * 0.95, 0.72 - 0.10 * k, -0.26 + 0.27 * k), Vector3(1.95, 0.08, 0.26), "8a6a48", Basis(Vector3.BACK, s * 0.22))
	# навес упал: полотно лежит на полках
	for s: float in [-1.0, 1.0]: _log(o * Vector3(s * 2.1, 0, -3.2), o * Vector3(s * 2.0, 1.9 + 0.6 * s, -3.1), 0.08, SOOT)
	for y: float in [0.5, 1.1]: _board(o, Vector3(0, y, -2.8), Vector3(3.9, 0.07, 0.6), null, Basis(Vector3.BACK, 0.06))
	for k in 10:
		if k in [4, 7]: continue
		var c := MapKit.tint("8e3b30" if k % 2 == 0 else "c7b893").lerp(MapKit.tint(SOOT), kit.r(0.25, 0.8))
		kit.stone(o * Transform3D(Basis(Vector3.RIGHT, 0.62 + kit.r(-0.08, 0.08)), Vector3(-2.07 + 0.46 * k, 1.25 + 0.03 * k, -2.05)), Vector3(0.455, 0.04, 1.9 - 0.5 * float(k % 4 == 1)), c, 0.01, 0.0)
	for i in 16:
		var p := Vector3(kit.r(-2.3, 2.3), 0.08, kit.r(0.6, 2.0))
		if i % 3 == 0: _ring(o * p, kit.pick(["d9a93c", "b9c2cc"]))
		else: kit.stone(o * Transform3D(Basis(Vector3.UP, kit.r(0, 3)), p), Vector3(0.2, 0.14, 0.28), MapKit.tint(kit.pick(["7a5a3a", "8e3b30", "40506a", "a5855a"])))
	_smashed(at + Vector2(2.9, -1.0)); _smashed(at + Vector2(-2.9, -1.1))

func _broken_yard() -> void:
	var a := YARD.position
	var b := YARD.end
	for q: Array in [[a, Vector2(12.4, a.y)], [Vector2(15.5, a.y), Vector2(b.x, a.y)], [Vector2(b.x, a.y), b], [b, Vector2(14.0, b.y)], [Vector2(a.x, b.y), Vector2(a.x, 3.4)]]: _rail(q[0], q[1])
	if not kit.on: return
	for q: Array in [[Vector2(8.6, -3.6), 1.4], [Vector2(9.6, -1.4), 0.4], [Vector2(12.2, 6.8), 0.2], [Vector2(13.9, -6.9), 0.3], [Vector2(9.2, 2.6), 1.0]]:
		var way := Vector2.from_angle(q[1]) * 0.95
		_log(v3(q[0] - way, 0.06), v3(q[0] + way, 0.08), 0.06, null, 6)
	# от манекенов остались столбы и солома
	for z: float in [-2.9, 2.9]:
		kit.plate(ring_piece(Vector2(15.2, z), 0.0, 1.35, 0.0, TAU, 20), -0.03, MapKit.tint("5f523d"))
		_log(Vector3(15.2, 0, z), Vector3(15.25, 0.6, z), 0.09, SOOT)
		for k in 40: _log(Vector3(15.2 + kit.r(-1.6, 1.4), 0.02, z + kit.r(-1.3, 1.5)), Vector3(15.2 + kit.r(-1.7, 1.5), 0.06, z + kit.r(-1.4, 1.6)), 0.014, "c9a75a", 3)
	kit.rock(Vector3(13.6, 0.24, -1.9), 0.25, MapKit.tint("b8994f"), 0.95)
	_board(_spot(Vector2(14.3, -3.6), 30.0), Vector3(0, 0.1, 0), Vector3(1.3, 0.1, 0.1), CHAR)

func _trampled(mid: Vector2, size: Vector2) -> void:
	var c := rect(mid, size)
	_rail(c[1], c[2]); _rail(c[2], c[3])
	solid_box(mid, size - Vector2.ONE * 0.6)
	if not kit.on: return
	for row in 3:
		var z := mid.y - size.y * 0.5 + (row + 0.5) * size.y / 3.0
		_sod(rect(Vector2(mid.x, z), Vector2(size.x - 0.8, 0.7)), 0.02, 0.16, -0.4)
		for k in 7: _blob(v3(Vector2(mid.x + kit.r(-0.45, 0.45) * size.x, z + kit.r(-0.3, 0.3)), 0.12), kit.r(0.08, 0.16), MapKit.tint("4d5a38"), false, 0.5)
	for k in 5: _log(v3(mid + Vector2(kit.r(-0.5, 0.5) * size.x, -size.y * 0.5 + kit.r(-0.3, 0.3)), 0.06), v3(mid + Vector2(kit.r(-0.5, 0.5) * size.x, -size.y * 0.5 + kit.r(-0.5, 0.3)), 0.1), 0.055, null, 6)

func _flipped_cart(at: Vector2, turn: float) -> void:
	solid_box(at, Vector2(2.6, 1.5), turn); covers.pop_back()
	if not kit.on: return
	var o := Transform3D(_spot(at, turn).basis * Basis(Vector3.RIGHT, 1.35), v3(at, 0.55))
	for k in 5: _board(o, Vector3(0, 0.0, -0.5 + 0.25 * k), Vector3(2.3 - 0.6 * float(k == 3), 0.07, 0.24), CHAR if k > 2 else null)
	for s: float in [-1.0, 1.0]:
		_board(o, Vector3(0, 0.18, s * 0.64), Vector3(2.4, 0.17, 0.06), CHAR if s > 0.0 else null)
		_board(o, Vector3(1.9, -0.1, s * 0.4), Vector3(1.6, 0.09, 0.09), DARK)
	for i in 12:
		var a := TAU * i / 12.0
		_board(o, Vector3(-0.2 + cos(a) * 0.46, -0.1 + sin(a) * 0.46, -0.82), Vector3(0.1, 0.27, 0.09), DARK, Basis(Vector3.BACK, a))
		if i % 2 == 0: _log(o * Vector3(-0.2, -0.1, -0.82), o * Vector3(-0.2 + cos(a) * 0.44, -0.1 + sin(a) * 0.44, -0.82), 0.028, null, 4)
	for i in 8: kit.rock(o * Vector3(kit.r(-1.2, 1.0), 0.0, kit.r(-0.6, 0.6)) * Vector3(1, 0, 1) + Vector3(0, 0.1, kit.r(0.7, 1.5)), kit.r(0.16, 0.28), MapKit.tint(kit.pick(["a5906a", "97835f"])), 0.7)

# ------------------------------------------------------------ мелочи разгрома
## Бочка или ящик в щепках, под ногами не мешают.
func _smashed(at: Vector2) -> void:
	if not kit.on: return
	for i in 9: _board(_spot(at + Vector2(kit.r(-0.7, 0.7), kit.r(-0.6, 0.6)), kit.r(0, 180)), Vector3(0, 0.05 + 0.04 * (i % 3), 0), Vector3(kit.r(0.4, 0.8), 0.05, 0.13), kit.pick(WOOD), Basis(Vector3.BACK, kit.r(-0.25, 0.25)))
	for i in 10:
		var a := TAU * i / 10.0
		kit.stone(_spot(at, 0.0) * Transform3D(Basis(Vector3.UP, a), Vector3(sin(a), 0, cos(a)) * 0.34 + Vector3.UP * 0.05), Vector3(0.22, 0.05, 0.03), MapKit.tint("3a3b3f"), 0.005, 0.0)

func _ashes(at: Vector2, r_: float) -> void:
	solid_round(at, r_ * 0.55); covers.pop_back()
	if not kit.on: return
	for i in 12: kit.rock(v3(at + Vector2.from_angle(kit.r(0, TAU)) * kit.r(0.0, r_), 0.03), kit.r(0.15, 0.35), MapKit.tint(kit.pick([SOOT, "35302b", "4a443d"])), 0.45)

## Обгорелое дерево.
func _snag(at: Vector2) -> void:
	_log(v3(at, -0.1), v3(at + Vector2(0.12, 0), 1.5), 0.17, SOOT, 7)
	for q: Array in [[0.9, 0.7, 2.1], [1.2, -0.6, 2.2], [1.45, 0.25, 2.7]]: _log(v3(at + Vector2(0.1, 0), q[0]), v3(at + Vector2(q[1], 0.1), q[2]), 0.07, SOOT, 5)

func _arrow(at: Vector2) -> void:
	var to := Vector3(kit.r(0.25, 0.5), 0.62, kit.r(-0.2, 0.2))
	_log(v3(at, -0.04), v3(at) + to, 0.016, "c8b48a", 4)
	for s: float in [-1.0, 1.0]: _board(Transform3D(Basis(Quaternion(Vector3.UP, to.normalized())), v3(at) + to * 0.9), Vector3(0.03 * s, 0, 0), Vector3(0.05, 0.14, 0.01), "a33a30")

func _soot(at: Vector2, r_: float) -> void:
	var d := Decal.new()
	d.texture_albedo = Fx.SCORCH
	d.size = Vector3(r_ * 2.0, 0.6, r_ * 2.0)
	d.rotation.y = kit.r(0, TAU)
	d.upper_fade = 0.02
	d.lower_fade = 0.02
	d.cull_mask = 1
	d.position = v3(at)
	add_child(d)

## Столб дыма, ветер сносит его на северо-восток, от героя.
func _smoke(at: Vector3, k: float) -> void:
	if not kit.on: return
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.7 * k
	pm.direction = Vector3(0.15, 1, -0.2)
	pm.spread = 9.0
	pm.initial_velocity_min = 1.0
	pm.initial_velocity_max = 1.7
	pm.gravity = Vector3(0.22, 0.1, -0.30)
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	pm.scale_min = 1.6 * k
	pm.scale_max = 2.6 * k
	pm.scale_curve = Fx.curve([Vector2(0, 0.35), Vector2(0.5, 0.8), Vector2(1, 1.3)])
	var p := Fx.particles(18, 5.0, Fx.quad(Vector2.ONE), Fx.mat(Fx.SH_DUST, {color = Color(0.13, 0.12, 0.12), opacity = 0.42}), pm)
	p.position = at
	p.preprocess = 5.0
	p.visibility_aabb = AABB(Vector3(-5, -1, -8), Vector3(12, 14, 12))
	add_child(p)

## Искры и пепел в воздухе над всей деревней.
func _cinders() -> void:
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(18, 1.6, 11)
	pm.direction = Vector3(0.4, 1, -0.2)
	pm.spread = 40.0
	pm.initial_velocity_min = 0.3
	pm.initial_velocity_max = 0.9
	pm.gravity = Vector3(0.2, 0.12, 0)
	pm.scale_min = 0.6
	pm.scale_max = 1.5
	pm.scale_curve = Fx.curve([Vector2(0, 0), Vector2(0.2, 1), Vector2(1, 0)])
	var p := Fx.particles(70, 4.0, Fx.quad(Vector2(0.05, 0.05)), Fx.spark_mat(Color(1.0, 0.45, 0.12), 3.0), pm)
	p.position = Vector3(0, 1.6, 0)
	p.preprocess = 4.0
	p.visibility_aabb = AABB(Vector3(-20, -3, -13), Vector3(40, 9, 26))
	add_child(p)
