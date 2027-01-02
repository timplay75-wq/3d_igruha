extends "res://scripts/arena/maps/garden.gd"
## Деревня: мирное место. Колодец посередине, ворота на западе, сразу за ними лавка, кузница на севере, дома вокруг, внутрь домов не зайти.
## Магия действует только на огороженной площадке с манекенами (YARD), остальное решает VillageLife.

const YARD := Rect2(8.5, -6.5, 11.0, 13.0)
const STALL := Vector2(-9.6, -2.4)
const SMITHY := Vector2(3.6, -10.4)
const DOOR := 1.5                     ## полуширина входа на площадку
## Тропинки: по каким точкам и какой ширины.
const WAYS: Array[Array] = [[[Vector2(-22, 0), Vector2(-12, 0.3), Vector2(-5, -0.2), Vector2(0, 0)], 2.8], [[Vector2(0, 0), Vector2(5, 0.2), Vector2(9.5, 0)], 2.4], [[Vector2(0, 0), Vector2(1.6, -4), Vector2(3.6, -8.6)], 2.4],
	[[Vector2(-14.0, -7.9), Vector2(-7, -8.2), Vector2(0, -7.6), Vector2(7, -8.1), Vector2(13.4, -7.9)], 1.7], [[Vector2(-14.2, -5.6), Vector2(-13.2, -2.6), Vector2(-12.6, 0)], 1.6], [[Vector2(-5, 0), Vector2(-6.6, 4), Vector2(-8.4, 8)], 1.6]]
const WOOD: Array[String] = ["6b4f36", "5d4530", "775a3e", "654a33"]
const DARK := "3d2e22"
const GLOW := Color(0.25, 0.6, 1.0)

func mood() -> Dictionary:
	return {sky = Color(0.30, 0.27, 0.26), ambient = Color(0.62, 0.68, 0.82), ambient_energy = 0.78, fog = Color(0.36, 0.32, 0.29), fog_density = 0.005,
		moon = Color(1.0, 0.86, 0.66), moon_energy = 1.5, moon_from = Vector2(-44, -52)}

func calm(p: Vector3) -> bool: return not YARD.has_point(v2(p))

func build() -> void:
	peaceful = true
	_paints()
	kit.rocks = 40
	outline = cut_rect(Vector2.ZERO, Vector2(40, 26), 3.0)
	hero_at = Vector3(-16.4, 0, 0)
	foe_at = Vector3.ZERO
	show_at = Vector3(0, 0, 5.0)
	rim_wall(0.0)
	_ground()
	_settle()
	_gate(true)
	if kit.on: for q: Vector2 in [Vector2(-22, -14.5), Vector2(-9.4, -16.2), Vector2(-0.8, -16.6), Vector2(8.6, -16.0), Vector2(18.6, -15.4), Vector2(23.4, -7.6), Vector2(23.8, 3.4), Vector2(-24.4, -5.4), Vector2(-24.2, 10.0)]: _leafy(v3(q, kit.ground_at(q) - 0.2), kit.r(1.1, 1.5))
	_people()

func _paints() -> void:
	kit.look("garden")
	kit.grass.assign(["55663a", "637043", "485a33"].map(func(h: String) -> Color: return MapKit.tint(h)))
	kit.dirt = MapKit.tint("6e5c43")
	kit.floor_kind = "none"; kit.missing = 0.0; kit.trees = 0; kit.rocks = 0; kit.rubble = 0.0; kit.cracked = 0.1

## Всё, что в деревне построено.
func _settle() -> void:
	_palisade()
	_paving()
	_well()
	_house(Vector2(-13.0, -10.9), Vector2(5.0, 4.0), 0.0, "7a4a38", "b7a586")
	_house(Vector2(-5.6, -11.2), Vector2(5.0, 3.8), 0.0, "5f5a4a", "c0b195")
	_smithy(SMITHY)
	_house(Vector2(12.6, -10.8), Vector2(5.2, 3.8), 0.0, "56594f", "b7a586")
	_house(Vector2(-17.3, -5.6), Vector2(4.6, 4.2), -90.0, "6b5340", "c0b195")
	_stall(STALL)
	_yard()
	_garden(Vector2(13.6, 10.2), Vector2(8.0, 3.2))
	_garden(Vector2(-15.4, 9.6), Vector2(5.4, 3.0))
	_cart(Vector2(-9.4, 9.8), 24.0)
	for q: Vector2 in [Vector2(-6.0, 11.3), Vector2(-4.8, 11.5), Vector2(-5.5, 10.3)]: _hay(q, kit.r(-20, 20))
	for q: Vector2 in [Vector2(-9.2, -11.6), Vector2(-0.6, -11.8), Vector2(8.4, -11.4)]: _barrel(q)
	_crate(Vector2(8.6, -10.2), 0.8, 12.0); _crate(Vector2(-9.6, -10.5), 0.7, -20.0)
	_wood(Vector2(-1.7, -12.1))
	_plank_bench(Vector2(-4.0, 5.6), -36.0); _plank_bench(Vector2(4.4, 5.3), 40.0)
	for q: Vector2 in [Vector2(0.6, 9.8), Vector2(6.0, 9.6), Vector2(-12.0, 6.4)]: solid_round(q, 0.4); _leafy(v3(q), 0.8, true)
	for q: Vector2 in [Vector2(-3.0, -8.7), Vector2(9.4, -8.5), Vector2(-7.8, -8.9)]: _pot(q, ["96707c", "b3a98c"])
	if kit.on: _motes()

func _people() -> void:
	_person("trader", STALL + Vector2(0, -0.9), 0.0, 2.7)
	_person("smith", SMITHY + Vector2(0.2, 0.25), 0.0, 2.7)
	_person("elder", Vector2(-2.6, -4.6), 25.0)
	_person("guard", Vector2(-15.6, 2.6), -110.0)
	_person("mentor", Vector2(7.3, 2.7), -60.0)

# ------------------------------------------------------------ кто здесь живёт
## look: куда смотрит, градусы, 0 к камере.
func _person(who: String, at: Vector2, look: float, reach := 2.4) -> void:
	var p := Villager.new()
	p.id = who
	p.reach = reach
	p.position = v3(at)
	p.home = deg_to_rad(look)
	solid_round(at, 0.38)
	covers.pop_back()
	folk.append(p)
	add_child(p)

func _doll(at: Vector2, buckler: bool) -> void:
	var d := Dummy.new()
	d.buckler = buckler
	d.position = v3(at)
	d.yaw = -PI * 0.5
	dummies.append(d)
	add_child(d)

func restart() -> void:
	super()
	for d in dummies: d.reset(d.global_position, d.global_position + Vector3.LEFT)

# ------------------------------------------------------------ земля
## Утоптанные дорожки, между ними трава.
func _ground() -> void:
	if not kit.on: return
	var walked: Array[PackedVector2Array] = []
	for w: Array in WAYS:
		var line: Array[Vector2] = []
		line.assign(w[0])
		walked.append(strip(line, w[1], 0.22))
	walked.append(rect(YARD.get_center(), YARD.size + Vector2.ONE * 0.5))
	walked.append(ring_piece(Vector2.ZERO, 0.0, 5.0, 0.0, TAU, 28))
	var lawns: Array[PackedVector2Array] = [outline]
	for w in walked:
		var next: Array[PackedVector2Array] = []
		for q in lawns: for p in Geometry2D.clip_polygons(q, w): if not Geometry2D.is_polygon_clockwise(p): next.append(p)
		lawns = next
	for lawn in lawns:
		if MapKit._area(lawn) < 1.0: continue
		_sod(lawn, -0.03, 0.0, 0.9)
		for i in int(MapKit._area(lawn) * 3.2):
			var p := _inside(lawn, 0.0)
			if p == Vector2.INF or kit._noise.get_noise_2d(p.x * 1.2, p.y * 1.2) < -0.25: continue
			if i % 3 != 0: kit.tuft(v3(p, -0.03), kit.r(0.6, 1.2))
			elif kit._noise.get_noise_2d(p.x * 1.5 + 20.0, p.y * 1.5) > 0.05: _bloom(v3(p, kit.r(0.06, 0.14)), Vector3.UP, kit.r(0.045, 0.07), MapKit.tint(kit.pick(["cfc8a4", "b98f9a", "c9ad5a"])), 5)

## Мощёный круг у колодца, край у него неровный.
func _paving() -> void:
	if not kit.on: return
	for q: Array in [[1.3, 2.5, 11], [2.5, 3.6, 17], [3.6, 4.5, 23]]:
		for i in q[2]:
			if q[0] > 3.0 and kit.rng.randf() < 0.22: continue
			var a: float = TAU * (i + q[0] * 0.3) / q[2]
			kit._lay(ring_piece(Vector2.ZERO, q[0], q[1] + kit.r(-0.08, 0.08), a, a + TAU / q[2], 4))

# ------------------------------------------------------------ дерево
func _log(a: Vector3, b: Vector3, r: float, color: Variant = null, sides := 7) -> void:
	if kit.on: kit.drum(Transform3D(Basis(Quaternion(Vector3.UP, (b - a).normalized())), a), r, r * 0.92, a.distance_to(b), MapKit.tint(color if color != null else kit.pick(WOOD)), sides)

## Доска: o место и поворот предмета, at и size внутри него.
func _board(o: Transform3D, at: Vector3, size: Vector3, color: Variant = null, tilt := Basis.IDENTITY) -> void:
	kit.stone(o * Transform3D(tilt, at), size, MapKit.tint(color if color != null else kit.pick(WOOD)), 0.02, 0.008)

func _spot(at: Vector2, turn: float) -> Transform3D: return Transform3D(Basis(Vector3.UP, -deg_to_rad(turn)), v3(at))

## Частокол вокруг деревни: на севере высокий, у камеры по пояс. Проём для ворот на западе.
func _palisade() -> void:
	if not kit.on: return
	var wall_ := cut_rect(Vector2.ZERO, Vector2(40, 26), 3.0)
	for i in wall_.size():
		var a := wall_[i]
		var b := wall_[(i + 1) % wall_.size()]
		var n := int(a.distance_to(b) / 0.34)
		for k in n:
			var p := a.lerp(b, (k + 0.5) / n)
			if p.x < -19.0 and absf(p.y) < 2.6 or _gap(p): continue
			_post(p + p.normalized() * 0.25, lerpf(2.5, 0.75, smoothstep(-9.0, 9.0, p.y)) + kit.r(-0.1, 0.14))

## Где в частоколе есть ещё проём.
func _gap(_p: Vector2) -> bool: return false

func _post(p: Vector2, high: float, color: Variant = null) -> void:
	_log(v3(p, -0.1), v3(p, high), 0.165, color, 6)
	kit.drum(Transform3D(Basis.IDENTITY, v3(p, high)), 0.15, 0.02, 0.24, MapKit.tint(color if color != null else "8a6d4d"), 6)

## Ворота на западе. shut: створки закрыты, иначе распахнуты внутрь.
func _gate(shut: bool) -> void:
	for s: float in [-1.0, 1.0]:
		_log(Vector3(-20.3, 0, s * 2.5), Vector3(-20.3, 2.1, s * 2.5), 0.24, DARK, 9)
		if kit.on: kit.drum(Transform3D(Basis.IDENTITY, Vector3(-20.3, 2.1, s * 2.5)), 0.28, 0.06, 0.3, MapKit.tint("7a4a38"), 9)
		_leaf(_spot(Vector2(-20.35, s * 1.22), 90.0) if shut else _spot(Vector2(-19.1, s * 2.55), 4.0 * s))
		if not shut: solid_box(Vector2(-19.1, s * 2.55), Vector2(2.4, 0.2)); covers.pop_back()
	for s: float in [-1.0, 1.0]: brazier(Vector2(-18.6, s * 3.5), true)

## Створка ворот: доски и две перекладины.
func _leaf(o: Transform3D) -> void:
	for k in 6: _board(o, Vector3(-0.98 + 0.39 * k, 0.72, 0), Vector3(0.36, 1.42 + 0.05 * (k % 3), 0.09))
	for y: float in [0.35, 1.1]: _board(o, Vector3(0, y, 0.07), Vector3(2.3, 0.12, 0.06), DARK)

## Дом. size: ширина и глубина, turn: куда дверь, 0 к камере.
func _house(at: Vector2, size: Vector2, turn: float, roof: String, wall_: String) -> void:
	solid_box(at, size + Vector2.ONE * 0.2, turn)
	if not kit.on: return
	var o := _spot(at, turn)
	var h := size * 0.5
	const HIGH := 2.35
	kit.stone(o * Transform3D(Basis.IDENTITY, Vector3(0, 0.16, 0)), Vector3(size.x + 0.25, 0.4, size.y + 0.25), MapKit.tint("6d6a60"), 0.05)
	kit.stone(o * Transform3D(Basis.IDENTITY, Vector3(0, HIGH * 0.5 + 0.2, 0)), Vector3(size.x, HIGH, size.y), MapKit.tint(wall_), 0.01, 0.0)
	# брёвна по углам и поясам
	for sx: float in [-1.0, 1.0]: for sz: float in [-1.0, 1.0]: _board(o, Vector3(sx * h.x, 1.4, sz * h.y), Vector3(0.24, 2.4, 0.24), DARK)
	for sz: float in [-1.0, 1.0]: for y: float in [0.45, 2.5]: _board(o, Vector3(0, y, sz * h.y), Vector3(size.x, 0.18, 0.16), DARK)
	for sx: float in [-1.0, 1.0]: for y: float in [0.45, 2.5]: _board(o, Vector3(sx * h.x, y, 0), Vector3(0.16, 0.18, size.y), DARK)
	var door := -h.x * 0.38
	for k in 4: _board(o, Vector3(door - 0.36 + 0.24 * k, 1.15, h.y + 0.05), Vector3(0.23, 1.75, 0.08), "5a3d28")
	for q: Array in [[Vector3(-0.56, 1.2, 0.07), Vector3(0.14, 2.0, 0.14)], [Vector3(0.56, 1.2, 0.07), Vector3(0.14, 2.0, 0.14)], [Vector3(0, 2.13, 0.07), Vector3(1.35, 0.16, 0.16)]]: _board(o, Vector3(door, 0, h.y) + q[0], q[1], DARK)
	kit.stone(o * Transform3D(Basis.IDENTITY, Vector3(door, 0.1, h.y + 0.42)), Vector3(1.3, 0.2, 0.6))
	_window(o, Vector3(h.x * 0.42, 1.45, h.y), 0.0)
	_window(o, Vector3(h.x, 1.45, 0), 90.0)
	_window(o, Vector3(-h.x, 1.45, 0), -90.0)
	# крыша: конёк вдоль ширины, дранка рядами
	var top := HIGH + 0.2 + h.y * 0.85
	for sx: float in [-1.0, 1.0]:
		var side := o.basis * Vector3(sx, 0, 0)
		kit._tri(kit._at(o.origin), o * Vector3(sx * h.x, HIGH + 0.15, -h.y), o * Vector3(sx * h.x, HIGH + 0.15, h.y), o * Vector3(sx * h.x, top, 0), side, MapKit.tint(wall_) * 0.95)
		_board(o, Vector3(sx * (h.x + 0.02), (HIGH + top) * 0.5, 0), Vector3(0.12, top - HIGH - 0.2, 0.16), DARK)
	for sz: float in [-1.0, 1.0]: _shingles(o, size, sz, top, func(_x: float, _t: float) -> Color: return MapKit.tint(roof))
	_board(o, Vector3(0, top + 0.1, 0), Vector3(size.x + 0.75, 0.14, 0.24), DARK)
	for k in 5: kit.stone(o * Transform3D(Basis(Vector3.UP, kit.r(-0.06, 0.06)), Vector3(h.x * 0.55, HIGH + 0.75 + 0.3 * k, -h.y * 0.35)), Vector3(0.72, 0.3, 0.72))
	kit.stone(o * Transform3D(Basis.IDENTITY, Vector3(h.x * 0.55, HIGH + 2.24, -h.y * 0.35)), Vector3(0.9, 0.14, 0.9))

## Скат крыши, sz: к двери 1 или от неё -1. tone(x от -0.5 до 0.5, t от конька 0 до края 1): цвет дранки, у прозрачного цвета дранки нет и видны стропила.
func _shingles(o: Transform3D, size: Vector2, sz: float, top: float, tone: Callable, bare := false) -> void:
	var slope := atan2(0.85, 1.0)
	var long := Vector2(size.y * 0.5 + 0.45, (size.y * 0.5 + 0.45) * 0.85).length()
	var rows := int(long / 0.42)
	var lean := Basis(Vector3.RIGHT, sz * slope)
	if not bare: _board(o, Vector3(0, top - long * 0.5 * sin(slope), sz * long * 0.5 * cos(slope)), Vector3(size.x + 0.6, 0.06, long), DARK, lean)
	else: for k in 7: _board(o, Vector3((k / 6.0 - 0.5) * (size.x + 0.4), top - long * 0.5 * sin(slope), sz * long * 0.5 * cos(slope)), Vector3(0.12, 0.12, long), DARK, lean)
	for row in rows + 1:
		var far := long - row * long / rows
		var n := int((size.x + 0.7) / 0.46)
		for k in n:
			var x := (k + 0.5 + (0.25 if row % 2 == 0 else -0.25)) * (size.x + 0.7) / n - (size.x + 0.7) * 0.5
			var c: Color = tone.call(x / size.x, far / long)
			if c.a > 0.0: kit.stone(o * Transform3D(lean * Basis(Vector3.RIGHT, sz * -0.09) * Basis(Vector3.UP, kit.r(-0.04, 0.04)), Vector3(x, top - far * sin(slope) + 0.08, sz * far * cos(slope))), Vector3(0.44, 0.06, 0.56), c * kit.r(0.66, 0.98), 0.015, 0.012)

## Окно со ставнями, за ним горит свет.
func _window(o: Transform3D, at: Vector3, turn: float) -> void:
	var w := o * Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), at)
	var pane := MeshInstance3D.new()
	pane.mesh = Fx.shared("village_pane", func() -> QuadMesh: var q := QuadMesh.new(); q.size = Vector2(0.72, 0.72); return q)
	pane.material_override = Fx.shared("village_glow", func() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(1.0, 0.70, 0.34)
		return m)
	pane.transform = w * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.03))
	add_child(pane)
	for q: Array in [[Vector3(0, 0, 0.05), Vector3(0.06, 0.74, 0.05)], [Vector3(0, 0, 0.05), Vector3(0.74, 0.06, 0.05)], [Vector3(0, 0.42, 0.06), Vector3(0.95, 0.12, 0.12)], [Vector3(0, -0.42, 0.08), Vector3(0.95, 0.12, 0.18)]]: _board(w, q[0], q[1], DARK)
	for s: float in [-1.0, 1.0]: _board(w, Vector3(s * 0.62, 0, 0.06), Vector3(0.38, 0.8, 0.06), "4d5a48", Basis(Vector3.UP, s * -0.12))

func _well() -> void:
	solid_round(Vector2.ZERO, 1.0)
	covers.clear()
	if not kit.on: return
	for row in 3:
		for i in 11:
			var a := TAU * (i + 0.5 * (row % 2)) / 11.0
			kit.stone(Transform3D(Basis(Vector3.UP, a), Vector3(sin(a) * 0.85, 0.14 + 0.27 * row, cos(a) * 0.85)), Vector3(0.5, 0.26, 0.32))
	kit.plate(_arc(Vector2.ZERO, 0.75, 0, 330, 12), 0.35, MapKit.tint("20343c"))
	for s: float in [-1.0, 1.0]: _log(Vector3(s * 0.95, 0, 0), Vector3(s * 0.95, 2.0, 0), 0.08, DARK)
	_log(Vector3(-0.98, 1.45, 0), Vector3(0.98, 1.45, 0), 0.075, null, 8)
	_log(Vector3(0.1, 1.45, 0), Vector3(0.1, 0.95, 0), 0.018, "b59a68", 4)
	kit.drum(Transform3D(Basis.IDENTITY, Vector3(0.1, 0.68, 0)), 0.13, 0.17, 0.27, MapKit.tint("6b4f36"), 9)
	for s: float in [-1.0, 1.0]: for k in 7: _board(Transform3D.IDENTITY, Vector3(-0.99 + 0.33 * k, 2.12, s * 0.27), Vector3(0.32, 0.06, 0.74), "7a4a38", Basis(Vector3.RIGHT, s * 0.65))

# ------------------------------------------------------------ лавка
## Прилавок к камере, продавец за ним, навес у него за спиной, чтобы его не закрывать.
func _stall(at: Vector2) -> void:
	_low(at + Vector2(-1.7, 0), at + Vector2(1.7, 0), 0.7)
	solid_box(at + Vector2(0, -2.7), Vector2(4.2, 1.2))
	for s: float in [-1.0, 1.0]: _low(at + Vector2(s * 2.0, -0.2), at + Vector2(s * 2.0, -2.2), 0.3)
	if not kit.on: return
	var o := _spot(at, 0.0)
	for k in 9: _board(o, Vector3(-1.68 + 0.42 * k, 0.45, 0.3), Vector3(0.4, 0.88, 0.07))
	for k in 3: _board(o, Vector3(0, 0.95, -0.26 + 0.27 * k), Vector3(3.9, 0.08, 0.26), "8a6a48")
	for s: float in [-1.0, 1.0]:
		_board(o, Vector3(s * 2.0, 0.55, -1.2), Vector3(0.1, 0.1, 2.3), DARK)
		_log(o * Vector3(s * 2.05, 0, 0.1), o * Vector3(s * 2.05, 1.05, 0.1), 0.08, DARK)
		for q: Vector2 in [Vector2(-1.7, 2.35), Vector2(-3.2, 2.9)]: _log(o * Vector3(s * 2.1, 0, q.x), o * Vector3(s * 2.1, q.y, q.x), 0.08, DARK)
	# полотняный навес полосами
	for k in 10:
		var c := MapKit.tint("8e3b30" if k % 2 == 0 else "c7b893")
		kit.stone(o * Transform3D(Basis(Vector3.RIGHT, 0.36), Vector3(-2.07 + 0.46 * k, 2.68, -2.45)), Vector3(0.455, 0.04, 1.9), c, 0.01, 0.0)
		kit.stone(o * Transform3D(Basis.IDENTITY, Vector3(-2.07 + 0.46 * k, 2.22, -1.54)), Vector3(0.44, 0.24 + 0.06 * (k % 2), 0.03), c * 0.9, 0.01, 0.0)
	# полки с товаром
	for y: float in [0.5, 1.1, 1.7]: _board(o, Vector3(0, y, -2.8), Vector3(3.9, 0.07, 0.6))
	for s: float in [-1.9, 0.0, 1.9]: _board(o, Vector3(s, 0.95, -2.8), Vector3(0.09, 1.8, 0.6), DARK)
	for i in 16:
		var p := Vector3(-1.75 + 0.23 * i, [0.54, 1.14][i % 2], -2.68)
		if i % 4 == 1 or i % 4 == 2: _ring(o * (p + Vector3(0, 0.12, 0.1)), ["d9a93c", "b9c2cc", "4a86c8"][i % 3])
		else: kit.stone(o * Transform3D(Basis(Vector3.UP, kit.r(-0.3, 0.3)), p + Vector3.UP * 0.12), Vector3(0.18, 0.24, 0.26), MapKit.tint(kit.pick(["7a5a3a", "8e3b30", "40506a", "a5855a"])))
	# на прилавке: свёрток, браслеты, монеты
	kit.drum(o * Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(-0.9, 1.1, 0.02)), 0.12, 0.12, 0.6, MapKit.tint("40506a"), 9)
	for k in 4: _ring(o * Vector3(0.75 + 0.27 * k, 1.09, 0.08 - 0.1 * (k % 2)), ["d9a93c", "b9c2cc", "4a86c8", "d9a93c"][k])
	for k in 9: kit.drum(o * Transform3D(Basis.IDENTITY, Vector3(0.1 + kit.r(-0.14, 0.14), 0.99 + 0.018 * (k % 3), kit.r(-0.05, 0.2))), 0.045, 0.045, 0.018, MapKit.tint("d9a93c"), 8)
	_barrel(at + Vector2(2.75, -1.3)); _crate(at + Vector2(-2.85, -0.7), 0.75, 9.0); _crate(at + Vector2(-2.8, -1.6), 0.8, -5.0)

## Кузница: каменная стена с горном под навесом, перед ней наковальня. Кузнец стоит между ними, навес его не закрывает.
func _smithy(at: Vector2) -> void:
	solid_box(at + Vector2(0, -1.1), Vector2(6.0, 1.7))
	solid_round(at + Vector2(0.2, 1.25), 0.36)
	covers.pop_back()
	_barrel(at + Vector2(-2.1, 0.75))
	_rack(at + Vector2(2.6, 0.65))
	if not kit.on: return
	var o := _spot(at, 0.0)
	for row in 4: for k in 8 - row % 2: kit.stone(o * Transform3D(Basis.IDENTITY, Vector3(-2.63 + 0.75 * (k + 0.5 * (row % 2)), 0.2 + 0.4 * row, -1.75)), Vector3(0.73, 0.39, 0.42))
	# горн: каменный стол, угли, труба
	for x: float in [-0.5, 0.5]: for y: float in [0.2, 0.58]: kit.stone(o * Transform3D(Basis.IDENTITY, Vector3(-1.4 + x, y, -0.85)), Vector3(0.98, 0.38, 1.3))
	for i in 14: kit.rock(o * Vector3(-1.4 + kit.r(-0.6, 0.6), 0.82, -0.8 + kit.r(-0.35, 0.35)), kit.r(0.08, 0.13), MapKit.tint(kit.pick(["2a1a14", "7a2c10", "1c1512"])))
	for k in 6: kit.stone(o * Transform3D(Basis(Vector3.UP, kit.r(-0.05, 0.05)), Vector3(-1.4, 1.72 + 0.36 * k, -1.6)), Vector3(1.05 - 0.07 * k, 0.36, 0.8 - 0.03 * k))
	_hearth(o * Vector3(-1.4, 0.8, -0.8))
	# навес: столбы, скат, дранка
	for x: float in [-2.95, 2.95]: for q: Vector2 in [Vector2(-0.35, 2.35), Vector2(-1.95, 3.0)]: _log(o * Vector3(x, 0, q.x), o * Vector3(x, q.y, q.x), 0.1, DARK)
	_log(o * Vector3(-3.1, 2.33, -0.35), o * Vector3(3.1, 2.33, -0.35), 0.09, DARK)
	for row in 5: for k in 14:
		if k in [2, 3, 4] and row > 2: continue                             # здесь труба
		kit.stone(o * Transform3D(Basis(Vector3.RIGHT, 0.39) * Basis(Vector3.UP, kit.r(-0.04, 0.04)), Vector3(-3.05 + 0.47 * k, 2.42 + 0.17 * row, -0.25 - 0.41 * row)), Vector3(0.45, 0.06, 0.56), MapKit.tint("5a4a3c") * kit.r(0.7, 1.0), 0.015, 0.012)
	# наковальня на пне
	kit.drum(o * Transform3D(Basis.IDENTITY, Vector3(0.2, 0, 1.25)), 0.32, 0.29, 0.5, MapKit.tint("6b4f36"), 10)
	var iron := MapKit.tint("4b4f57")
	kit.stone(o * Transform3D(Basis.IDENTITY, Vector3(0.2, 0.57, 1.25)), Vector3(0.34, 0.16, 0.24), iron, 0.02, 0.0)
	kit.stone(o * Transform3D(Basis.IDENTITY, Vector3(0.2, 0.73, 1.25)), Vector3(0.62, 0.17, 0.28), iron * 1.25, 0.03, 0.0)
	kit.drum(o * Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(-0.1, 0.74, 1.25)), 0.09, 0.02, 0.3, iron * 1.2, 7)
	# мечи у стены и щит на ней
	for k in 4: _blade(o * Transform3D(Basis(Vector3.RIGHT, -0.24), Vector3(0.75 + 0.42 * k, 0.05, -1.05)))
	kit.drum(o * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(2.5, 1.15, -1.5)), 0.36, 0.36, 0.06, MapKit.tint("8e3b30"), 14)
	kit.drum(o * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(2.5, 1.15, -1.45)), 0.12, 0.05, 0.09, iron * 1.6, 10)

## Меч остриём вниз.
func _blade(o: Transform3D) -> void:
	kit.stone(o * Transform3D(Basis.IDENTITY, Vector3(0, 0.45, 0)), Vector3(0.09, 0.9, 0.025), MapKit.tint("a9b2bf"), 0.01, 0.0)
	kit.stone(o * Transform3D(Basis.IDENTITY, Vector3(0, 0.92, 0)), Vector3(0.28, 0.05, 0.05), MapKit.tint("b08a3c"), 0.01, 0.0)
	kit.stone(o * Transform3D(Basis.IDENTITY, Vector3(0, 1.05, 0)), Vector3(0.045, 0.22, 0.045), MapKit.tint("3d2e22"), 0.01, 0.0)

## Небольшой огонь без теней: таких можно сколько угодно.
func _hearth(at: Vector3, size := 0.7, reach := 5.0, energy := 1.6) -> void:
	if not kit.on: return
	var n := Node3D.new()
	n.position = at
	add_child(n)
	_fire(n, size, reach, energy, false, 0.55)

## Браслет стоймя.
func _ring(at: Vector3, color: String) -> void:
	for i in 8:
		var a := TAU * i / 8.0
		kit.stone(Transform3D(Basis(Vector3.BACK, a), at + Vector3(cos(a), sin(a), 0) * 0.09), Vector3(0.035, 0.08, 0.07), MapKit.tint(color), 0.008, 0.0)

# ------------------------------------------------------------ площадка
func _yard() -> void:
	var a := YARD.position
	var b := YARD.end
	_rail(Vector2(a.x, -DOOR), a); _rail(a, Vector2(b.x, a.y)); _rail(Vector2(b.x, a.y), b); _rail(b, Vector2(a.x, b.y)); _rail(Vector2(a.x, b.y), Vector2(a.x, DOOR))
	_doll(Vector2(15.2, -2.9), false)
	_doll(Vector2(15.2, 2.9), true)
	for z: float in [-5.4, 5.4]: brazier(Vector2(18.4, z), true)
	if not kit.on: return
	# у входа кристаллы: до них камень под колодцем не достаёт
	for s: float in [-1.0, 1.0]:
		_log(Vector3(a.x, 0, s * DOOR), Vector3(a.x, 1.3, s * DOOR), 0.15, DARK, 8)
		kit.crystal(Vector3(a.x, 1.28, s * DOOR), 0.42, GLOW, 1.2)
	# порог и черта для стрельбы
	kit.stone(Transform3D(Basis.IDENTITY, Vector3(a.x, -0.02, 0)), Vector3(0.4, 0.12, DOOR * 2.0 - 0.3), MapKit.tint("8f8a7a"))
	for z: float in [-2.9, 2.9]:
		kit.plate(ring_piece(Vector2(15.2, z), 0.0, 1.35, 0.0, TAU, 20), -0.04, MapKit.tint("7d6b4e"))
		for k in 16: _log(Vector3(15.2 + kit.r(-1, 1), -0.03, z + kit.r(-1, 1)), Vector3(15.2 + kit.r(-1.1, 1.1), 0.0, z + kit.r(-1.1, 1.1)), 0.012, "d9b765", 3)
	for z: float in [-5.6, 5.6]: _rack(Vector2(11.4, z))

## Деревянная ограда: столбы и две жерди.
func _rail(a: Vector2, b: Vector2) -> void:
	_low(a, b, 0.3)
	if not kit.on: return
	var n := ceili(a.distance_to(b) / 1.7)
	for i in n + 1:
		var p := a.lerp(b, float(i) / n)
		_log(v3(p, -0.1), v3(p, 1.0 + kit.r(-0.05, 0.08)), 0.095, null, 7)
		if i == n: break
		for y: float in [0.42, 0.8]: _log(v3(p, y + kit.r(-0.04, 0.04)), v3(a.lerp(b, (i + 1.0) / n), y + kit.r(-0.04, 0.04)), 0.055, null, 6)

## Стойка с тренировочными палками.
func _rack(at: Vector2) -> void:
	_low(at + Vector2(-0.8, 0), at + Vector2(0.8, 0), 0.4)
	for s: float in [-0.9, 0.9]: _log(v3(at + Vector2(s, 0)), v3(at + Vector2(s, 0), 1.0), 0.06, DARK)
	_log(v3(at + Vector2(-0.95, 0), 0.9), v3(at + Vector2(0.95, 0), 0.9), 0.045, DARK)
	for k in 5: _log(v3(at + Vector2(-0.62 + 0.31 * k, 0.22)), v3(at + Vector2(-0.62 + 0.31 * k, -0.1), 1.45 + 0.1 * (k % 3)), 0.03, "8a6a48", 5)

# ------------------------------------------------------------ мелочи
func _barrel(at: Vector2) -> void:
	solid_round(at, 0.36)
	covers.pop_back()
	if not kit.on: return
	var c := MapKit.tint(kit.pick(WOOD))
	kit.drum(Transform3D(Basis.IDENTITY, v3(at)), 0.29, 0.36, 0.42, c, 12)
	kit.drum(Transform3D(Basis.IDENTITY, v3(at, 0.42)), 0.36, 0.29, 0.42, c * 1.06, 12)
	for y: float in [0.1, 0.38, 0.66]: kit.drum(Transform3D(Basis.IDENTITY, v3(at, y)), 0.35 if y != 0.38 else 0.375, 0.35 if y != 0.38 else 0.375, 0.06, MapKit.tint("3a3b3f"), 12)

func _crate(at: Vector2, s: float, turn: float) -> void:
	solid_box(at, Vector2(s, s), turn)
	covers.pop_back()
	var o := _spot(at, turn)
	_board(o, Vector3(0, s * 0.5, 0), Vector3.ONE * s * 0.94)
	for x: float in [-0.5, 0.5]: for z: float in [-0.5, 0.5]: _board(o, Vector3(x, 0.5, z) * s, Vector3(0.09, s, 0.09), DARK)
	for y: float in [0.05, 0.96]:
		for q: float in [-0.5, 0.5]: _board(o, Vector3(0, y, q) * s, Vector3(s, 0.09, 0.09), DARK); _board(o, Vector3(q, y, 0) * s, Vector3(0.09, 0.09, s), DARK)

func _hay(at: Vector2, turn: float) -> void:
	solid_box(at, Vector2(1.1, 0.75), turn)
	covers.pop_back()
	if not kit.on: return
	var o := _spot(at, turn)
	kit.stone(o * Transform3D(Basis.IDENTITY, Vector3(0, 0.33, 0)), Vector3(1.15, 0.68, 0.78), MapKit.tint("b8994f"), 0.1, 0.04)
	for x: float in [-0.3, 0.3]: kit.stone(o * Transform3D(Basis.IDENTITY, Vector3(x, 0.33, 0)), Vector3(0.05, 0.71, 0.81), MapKit.tint("6b5139"), 0.02, 0.0)
	for i in 22: var p := o * Vector3(kit.r(-0.7, 0.7), kit.r(0.05, 0.68), kit.r(-0.45, 0.45)); _log(p, p + Vector3(kit.r(-0.2, 0.2), kit.r(-0.05, 0.12), kit.r(-0.2, 0.2)), 0.012, "d2b565", 3)

func _cart(at: Vector2, turn: float) -> void:
	solid_box(at, Vector2(2.6, 1.5), turn)
	covers.pop_back()
	if not kit.on: return
	var o := _spot(at, turn)
	for k in 5: _board(o, Vector3(0, 0.62, -0.5 + 0.25 * k), Vector3(2.3, 0.07, 0.24))
	for s: float in [-1.0, 1.0]:
		for y: float in [0.8, 1.02]: _board(o, Vector3(0, y, s * 0.64), Vector3(2.4, 0.17, 0.06))
		_board(o, Vector3(1.9, 0.5, s * 0.4), Vector3(1.6, 0.09, 0.09), DARK, Basis(Vector3.BACK, -0.22))
		var hub := o * Vector3(-0.2, 0.5, s * 0.82)
		var axis := o.basis * Vector3(0, 0, 1)
		for i in 12:
			var a := TAU * i / 12.0
			_board(o, Vector3(-0.2 + cos(a) * 0.46, 0.5 + sin(a) * 0.46, s * 0.82), Vector3(0.1, 0.27, 0.09), DARK, Basis(Vector3.BACK, a))
			if i % 2 == 0: _log(hub, o * Vector3(-0.2 + cos(a) * 0.44, 0.5 + sin(a) * 0.44, s * 0.82), 0.028, null, 4)
		_log(hub - axis * 0.1, hub + axis * 0.1, 0.09, DARK, 8)
	for i in 6: kit.rock(o * Vector3(kit.r(-0.9, 0.8), 0.86, kit.r(-0.35, 0.35)), kit.r(0.24, 0.32), MapKit.tint(kit.pick(["a5906a", "97835f"])), 0.85)

## Поленница у стены.
func _wood(at: Vector2) -> void:
	for row in 3: for k in 5 - row: _log(v3(at + Vector2(0.2 * row + 0.4 * k - 0.8, -0.4), 0.16 + 0.3 * row), v3(at + Vector2(0.2 * row + 0.4 * k - 0.8, 0.45), 0.16 + 0.3 * row), 0.17, null, 8)
	solid_box(at, Vector2(2.0, 0.9))
	covers.pop_back()

func _plank_bench(at: Vector2, turn: float) -> void:
	var way := Vector2.from_angle(deg_to_rad(turn))
	_low(at - way * 0.6, at + way * 0.6, 0.45)
	var o := _spot(at, turn)
	for x: float in [-0.6, 0.6]: _board(o, Vector3(x, 0.2, 0), Vector3(0.12, 0.42, 0.4), DARK)
	for z: float in [-0.12, 0.12]: _board(o, Vector3(0, 0.45, z), Vector3(1.6, 0.07, 0.22), "8a6a48")

## Огород: грядки с капустой за низкой оградой.
func _garden(mid: Vector2, size: Vector2) -> void:
	var c := rect(mid, size)
	for i in 4: _rail(c[i], c[(i + 1) % 4])
	solid_box(mid, size - Vector2.ONE * 0.6)

	if not kit.on: return
	for row in 3:
		var z := mid.y - size.y * 0.5 + (row + 0.5) * size.y / 3.0
		_sod(rect(Vector2(mid.x, z), Vector2(size.x - 0.8, 0.7)), 0.02, 0.25, 0.0)
		for k in 11:
			var p := Vector2(mid.x - size.x * 0.5 + 0.8 + k * (size.x - 1.6) / 10.0, z)
			if row == 1: _spray(v3(p, 0.16), 1.1, MapKit.tint("c9ad5a"))
			else: _blob(v3(p, 0.27), kit.r(0.16, 0.22), MapKit.tint("6f8a52" if row == 0 else "5d7a4a"), false, 0.75)
