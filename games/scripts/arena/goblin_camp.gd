class_name GoblinCamp
extends Wildland
## Лагерь гоблинов. Форма: файл maps/camp_<где>_<размер>.gd, в form() он описывает контур, тропы, костры и загородки. Кто в лагере, решает Camps.
## Герой приходит с юга, от камеры. Одна форма каждый раз немного другая: может отразиться слева направо, и мелочи лежат по-разному (look).

enum Where { WOOD, MEADOW, CAVE }

const STAKE: Array[String] = ["6b4f36", "5d4530", "755a40", "54402e"]
const RUST := "7a2f22"

var where := Where.WOOD
var flip := 1.0                       ## -1: лагерь отражён слева направо
var trails: Array = []                ## тропы, каждая список точек
var worn: Array[Vector3] = []         ## вытоптанные круги: x, z середина, y радиус
# --- кому где место, заполняет form()
var fires: Array[Vector2] = []
var seats: Array[Vector2] = []        ## у костров
var thrones: Array[Vector2] = []      ## шаманы, далеко друг от друга: чтобы не задевали своих
var strong: Array[Vector2] = []       ## хобгоблины и орк, вокруг просторно
var far: Array[Vector2] = []          ## с луком и камнями, подальше от входа
var guards: Array[Vector2] = []       ## у входов, смотрят наружу

var _rift := PackedVector2Array()     ## вся расщелина, столкновения у неё с промежутками под мосты

## Переопределить: описать лагерь.
func form() -> void: pass

func build() -> void:
	posted = true
	wild = true
	rng.seed = hash([get_script().resource_path, look])
	kit.rng.seed = rng.seed
	kit._noise.seed = look % 1000
	flip = 1.0 if look % 2 == 0 else -1.0
	kit.look("garden" if where != Where.CAVE else "crypt")
	kit.around = "own"; kit.floor_kind = "none"; kit.rubble = 0.0; kit.tufts = 0.0
	if where == Where.WOOD:
		shade = Color(0.52, 0.70, 0.58)
		kit.grass.assign(["3f5330", "4a5f35", "35482b"].map(func(h: String) -> Color: return MapKit.tint(h)))
	art = Land.new(self)
	form()
	paved = Rect2(outline[0], Vector2.ZERO)
	for p in outline: paved = paved.expand(p)
	paved = paved.grow(6.0)
	rim_wall(0.0)
	foe_at = v3(thrones[0] if not thrones.is_empty() else fires[0] + Vector2(0, -2.6))
	if show_at == Vector3.ZERO: show_at = v3(fires[0] + Vector2(0, 3.4))
	for list: Array[Vector2] in [thrones, strong, far, seats, guards]: for p in list: spots.append(v3(p))
	hello = "Ударишь одного, поднимется весь лагерь"
	match where:
		Where.CAVE: _cavern()
		_: _grow()

func day_at(_p: Vector2) -> float: return 0.0 if where == Where.CAVE else 1.0
func fits_ground(p: Vector2) -> bool: return _rift.is_empty() or _to_poly(p, _rift) > 0.3
func path_at(p: Vector2) -> float:
	var d := INF
	for t: Array in trails: for i in t.size() - 1: d = minf(d, _to_line(p, t[i], t[i + 1]))
	for w in worn: d = minf(d, maxf(0.0, p.distance_to(Vector2(w.x, w.z)) - w.y + 0.95))
	return d

func mood() -> Dictionary:
	if where == Where.CAVE: return {sky = Color(0.004, 0.006, 0.010), ambient = Color(0.62, 0.62, 0.70), ambient_energy = 1.05, fog = Color(0.03, 0.05, 0.08), fog_density = 0.008,
		moon = Color(0.92, 0.88, 0.92), moon_energy = 0.75, moon_from = Vector2(-62, -30)}
	if where == Where.WOOD: return {sky = Color(0.20, 0.27, 0.25), ambient = Color(0.55, 0.68, 0.70), ambient_energy = 0.66, fog = Color(0.22, 0.30, 0.27), fog_density = 0.009,
		moon = Color(1.0, 0.86, 0.62), moon_energy = 1.0, moon_from = Vector2(-52, -42)}
	return {sky = Color(0.50, 0.58, 0.68), ambient = Color(0.66, 0.73, 0.88), ambient_energy = 0.62, fog = Color(0.56, 0.58, 0.60), fog_density = 0.003,
		moon = Color(1.0, 0.86, 0.62), moon_energy = 1.65, moon_from = Vector2(-40, -56)}

func _fences() -> void:
	super()
	pits.clear()
	if not _rift.is_empty(): pits.append(_rift)
	if not kit.on: return
	art.ground()
	if where == Where.CAVE: art.teeth()
	art.finish()
	pits.clear()

# ------------------------------------------------------------ охрана
## Ушёл далеко на юг от лагеря, гоблины отстают.
func guarded(p: Vector3) -> bool: return p.z < hero_at.z - 2.0
func seat_at(p: Vector3) -> bool: return seats.any(func(q: Vector2) -> bool: return q.distance_to(v2(p)) < 0.3)
func watch(p: Vector3) -> Vector3:
	var at := v2(p)
	for g in guards: if g.distance_to(at) < 0.3: return p + (p - v3(near_fire(at))).normalized() * 5.0
	return v3(near_fire(at))
func near_fire(p: Vector2) -> Vector2:
	var out := fires[0]
	for f in fires: if f.distance_to(p) < out.distance_to(p): out = f
	return out

## Шаманы у своих лачуг, сильные посередине, стрелки сзади, остальные у входов и у костров.
func posts(crew: Array[Dictionary]) -> Array[Vector3]:
	# у костров поровну: сначала по одному к каждому
	var rest := seats.duplicate()
	var plain: Array[Vector2] = []
	for i in seats.size() + guards.size():
		if i % 3 == 0 and i / 3 < guards.size(): plain.append(guards[i / 3])
		if rest.is_empty(): continue
		var fire := fires[i % fires.size()]
		var k := rest.find_custom(func(p: Vector2) -> bool: return near_fire(p) == fire)
		plain.append(rest.pop_at(maxi(k, 0)))
	var out: Array[Vector3] = []
	out.resize(crew.size())
	out.fill(Vector3.INF)
	var taken: Array[Vector3] = []
	for i in crew.size():
		if crew[i].at != null: out[i] = crew[i].at if fits(crew[i].at) else hold(crew[i].at, 0.6); taken.append(out[i])
	for group: Array in [[["goblin_shaman", Roster.MAGE], [thrones, strong, far]], [["orc", "hobgoblin"], [strong, far, plain]], [Foes.SHOOTERS, [far, plain]], [[], [plain, far, strong]]]:
		for i in crew.size():
			if out[i] != Vector3.INF or not (group[0] as Array).is_empty() and not crew[i].kind in group[0]: continue
			var home := Vector3.INF
			for list: Array in group[1]:
				for q: Vector2 in list: if home == Vector3.INF and taken.all(func(t: Vector3) -> bool: return t.distance_to(v3(q)) > 1.1): home = v3(q)
			if home == Vector3.INF or not fits(home): home = beside(v3(fires[i % fires.size()] + Vector2(0, -3.0)) if home == Vector3.INF else home, taken)
			out[i] = home
			taken.append(home)
	return out

# ------------------------------------------------------------ форма
## Точка лагеря с учётом отражения.
func m(x: float, z: float) -> Vector2: return Vector2(x * flip, z)
func way(points: Array) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for q: Vector2 in points: out.append(Vector2(q.x * flip, q.y))
	return out
func turn_(deg: float) -> float: return deg * flip

## Слить куски в один контур. Ходы пошли по кругу: скала между ними остаётся.
func ground(parts: Array[PackedVector2Array]) -> void:
	outline = parts.pop_front()
	var holes: Array[PackedVector2Array] = []
	while not parts.is_empty():
		var k := parts.find_custom(func(q: PackedVector2Array) -> bool: return not Geometry2D.intersect_polygons(outline, q).is_empty())
		if k < 0: push_error("Кусок лагеря ни с чем не соединён"); break
		var part: PackedVector2Array = parts.pop_at(k)
		var left: Array[PackedVector2Array] = []
		for h in holes: left.append_array(Geometry2D.clip_polygons(h, part))
		holes = left
		for q in Geometry2D.merge_polygons(outline, part):
			if not Geometry2D.is_polygon_clockwise(q): outline = q
			else: q.reverse(); holes.append(q)
	outline = _tidy(outline)
	for h in holes: if MapKit._area(h) > 1.5: _isle(_tidy(h))

## Без крошечных отрезков: на них стена вывернулась бы наизнанку.
static func _tidy(shape: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in shape: if out.is_empty() or out[-1].distance_to(p) > 0.6: out.append(p)
	while out[-1].distance_to(out[0]) < 0.6: out.remove_at(out.size() - 1)
	return out

func _isle(shape: PackedVector2Array) -> void:
	isles.append(shape)
	solids.append(["форма", shape])
	for part in Geometry2D.decompose_polygon_in_convex(shape):
		var pts := PackedVector3Array()
		for q in part: pts.append(v3(q)); pts.append(v3(q, TALL))
		var s := ConvexPolygonShape3D.new()
		s.points = pts
		_add(_body, s, Transform3D.IDENTITY)

## Место у костра: огонь, n брёвен вокруг и вытоптанная земля. from: угол первого бревна, 90 к камере.
func hearth(at: Vector2, n := 4, from := 45.0, spit := true, r := 2.05) -> void:
	fires.append(at)
	worn.append(Vector3(at.x, r + 1.5, at.y))
	_low(at - Vector2(0.3, 0), at + Vector2(0.3, 0), 0.9)
	if kit.on: _bonfire(at)
	else: kit.fire(v3(at))
	if spit and kit.on: _spit(at)
	for i in n:
		var a := from + 360.0 * i / n + rng.randf_range(-9.0, 9.0)
		var p := at + Vector2.from_angle(deg_to_rad(a)) * r
		seats.append(p)
		_seat(p, a + 90.0)
	for i in 2: _bones(at + Vector2.from_angle(kit.r(0, TAU)) * kit.r(1.1, r + 1.4))

## Кольцо из кольев с проходами. gaps: [угол середины, ширина прохода в метрах], угол 90 к камере, -90 на север.
func ring_of_stakes(mid: Vector2, r: Vector2, gaps: Array, k := 1.0) -> void:
	var n := 72
	var line: Array[Vector2] = []
	var runs: Array = []
	var open := func(a: float) -> bool: return gaps.any(func(g: Array) -> bool:
		var p := Vector2.from_angle(a) * r
		var q := Vector2.from_angle(deg_to_rad(g[0])) * r
		return p.distance_to(q) < g[1] * 0.5)
	var start := 0
	while not open.call(TAU * start / n): start += 1
	for i in n + 1:
		var a := TAU * (start + i) / n
		if open.call(a):
			if line.size() > 1: runs.append(line.duplicate())
			line.clear()
		else: line.append(mid + Vector2.from_angle(a) * r * (1.0 + 0.012 * sin(a * 7.0 + look)))
	for run: Array in runs:
		var pts: Array[Vector2] = []
		pts.assign(run)
		stakes(pts, k)
		for p: Vector2 in [pts[0], pts[-1]]: _gatepost(p)

## Частокол по ломаной: колья вкривь и вкось, на севере высокие, у камеры по пояс.
func stakes(line: Array[Vector2], k := 1.0) -> void:
	for i in line.size() - 1: _bar((line[i] + line[i + 1]) * 0.5, Vector2(line[i].distance_to(line[i + 1]) * 0.5 + 0.1, 0.24), (line[i + 1] - line[i]).angle(), false)
	if not kit.on: return
	for i in line.size() - 1:
		var a := line[i]
		var b := line[i + 1]
		var n := maxi(1, roundi(a.distance_to(b) / 0.33))
		var side := (b - a).normalized().orthogonal()
		for q in n:
			var p := a.lerp(b, (q + 0.5) / n) + side * kit.r(-0.07, 0.07)
			var high := stake_high(p.y) * k * (kit.r(0.82, 1.12) if kit.rng.randf() > 0.1 else 0.55)
			_stake(v3(p, -0.1), v3(p + Vector2(kit.r(-0.14, 0.14), kit.r(-0.1, 0.1)), high), kit.r(0.13, 0.18))
		for y: float in [0.3, 0.72]: if y < stake_high(a.y) * k: _log(v3(a + side * 0.19, stake_high(a.y) * k * y), v3(b + side * 0.19, stake_high(b.y) * k * y), 0.05, DARK, 5)
		if kit.rng.randf() < 0.16: _skull((a + b) * 0.5, kit.r(-30, 30), stake_high(a.y) * k * 1.02)

static func stake_high(z: float) -> float: return lerpf(2.1, 0.85, smoothstep(-9.0, 5.0, z))

func _stake(a: Vector3, b: Vector3, r: float) -> void:
	_log(a, b, r, kit.pick(STAKE), 6)
	var way_ := (b - a).normalized()
	kit.drum(Transform3D(Basis(Quaternion(Vector3.UP, way_)), b), r * 0.92, 0.015, r * 2.3, MapKit.tint("9a7b58"), 6)

## Столб у прохода: толще остальных, на нём череп и тряпка.
func _gatepost(at: Vector2) -> void:
	solid_round(at, 0.28)
	covers.pop_back()
	if not kit.on: return
	var high := stake_high(at.y) + 0.55
	_log(v3(at, -0.1), v3(at, high), 0.2, DARK, 8)
	_skull(at, kit.r(-25, 25), high - 0.02, 1.7)
	_rag(v3(at + Vector2(0, 0.21), high - 0.25), 0.0, 0.34, 0.75)

func _rag(at: Vector3, turn: float, wide := 0.4, long := 0.8, color := RUST) -> void:
	var o := Transform3D(Basis(Vector3.UP, -deg_to_rad(turn)), at)
	var c := MapKit.tint(color) * kit.r(0.8, 1.1)
	for k in 3: kit.stone(o * Transform3D(Basis(Vector3.RIGHT, kit.r(-0.08, 0.02)), Vector3((k - 1) * wide * 0.34, -long * 0.5 * (1.0 if k == 1 else kit.r(0.6, 0.9)), 0)), Vector3(wide * 0.34, long * (1.0 if k == 1 else kit.r(0.6, 0.9)), 0.03), c, 0.01, 0.01)

## Ёж: колья крест-накрест, остриями наружу. Пройти нельзя, стрелять можно.
func hedgehog(at: Vector2, turn: float, long := 2.2) -> void:
	var d := Vector2.from_angle(deg_to_rad(turn))
	_low(at - d * (long * 0.5 - 0.2), at + d * (long * 0.5 - 0.2), 0.5)
	if not kit.on: return
	_log(v3(at - d * long * 0.5, 0.42), v3(at + d * long * 0.5, 0.42), 0.09, DARK, 6)
	var n := roundi(long / 0.34)
	for i in n:
		var p := at + d * ((i + 0.5) / n - 0.5) * long
		var s := d.orthogonal() * (0.62 if i % 2 == 0 else -0.62)
		_stake(v3(p - s * 0.75, 0.0), v3(p + s, 0.98 + kit.r(-0.1, 0.1)), 0.07)

## Упавшее дерево: укрытие от снарядов. Комель с корнями в a.
func fallen(a: Vector2, b: Vector2, r := 0.55) -> void:
	_bar((a + b) * 0.5, Vector2(a.distance_to(b) * 0.5, r * 0.85), (b - a).angle(), false)
	if not kit.on: return
	var d := v3((b - a).normalized())
	var bark := ["4e3e2f", "57463a", "463729"][kit.rng.randi() % 3] as String
	_log(v3(a, r * 0.8), v3(b, r * 0.72), r, bark, 11)
	kit.drum(Transform3D(Basis(Quaternion(Vector3.UP, d)), v3(b, r * 0.72)), r * 0.8, r * 0.78, 0.04, MapKit.tint("a5855a"), 11)
	# вывороченные корни
	for i in 11:
		var q := TAU * i / 11.0
		var out := Vector3.UP * sin(q) + d.cross(Vector3.UP) * cos(q)
		_log(v3(a, r * 0.8) + out * r * 0.5, v3(a, r * 0.8) - d * kit.r(0.15, 0.6) + out * r * kit.r(1.5, 2.3), 0.11 * r / 0.55, bark, 5)
	for i in 5:
		var p := a.lerp(b, kit.r(0.25, 0.95))
		var out := d.cross(Vector3.UP) * (1.0 if i % 2 == 0 else -1.0) * kit.r(0.2, 0.8) + Vector3.UP * kit.r(0.5, 1.0)
		_log(v3(p, r * 0.9), v3(p, r * 0.9) + out.normalized() * r * kit.r(1.4, 2.2), 0.08, bark, 5)
	for i in int(a.distance_to(b) * 1.6): _blob(v3(a.lerp(b, kit.rng.randf()), r * 1.52) + d.cross(Vector3.UP) * kit.r(-0.25, 0.25), kit.r(0.14, 0.28), MapKit.tint(kit.pick(["4f6a34", "5d7a3c", "3f5a30"])), false, 0.4)

## Лачуга шамана: круглая, из жердей и шкур, над входом рогатый череп, внутри зелёный свет. turn: куда вход, 0 к камере.
func hut(at: Vector2, turn := 0.0) -> void:
	solid_round(at, 1.75)
	covers.pop_back()
	thrones.append(at + Vector2.from_angle(deg_to_rad(90.0 + turn)) * 3.0)
	worn.append(Vector3(at.x, 3.4, at.y))
	if not kit.on: return
	var o := _spot(at, turn)
	var hide: Array[String] = ["6f5a3e", "7d6646", "5f4c36", "87704e"]
	const N := 12
	for i in N:
		var a := TAU * i / N
		var b := TAU * (i + 1) / N
		var p := Vector3(sin(a), 0, cos(a))
		var q := Vector3(sin(b), 0, cos(b))
		var c := MapKit.tint(hide[(i * 7 + i / 3) % 4])
		if i != 0 and i != N - 1: kit._quad(kit._at(o.origin), o * (p * 1.62), o * (q * 1.62), o * (q * 1.68 + Vector3.UP * 1.1), o * (p * 1.68 + Vector3.UP * 1.1), o.basis * (p + q), c * 0.8)
		# свес из соломы и верх из шкур
		kit._quad(kit._at(o.origin), o * (p * 2.1 + Vector3.UP * 0.92), o * (q * 2.1 + Vector3.UP * 0.92), o * (q * 1.1 + Vector3.UP * 1.75), o * (p * 1.1 + Vector3.UP * 1.75), o.basis * (p + q + Vector3.UP * 2), MapKit.tint("8a7342") * kit.r(0.7, 1.0))
		kit._quad(kit._at(o.origin), o * (p * 1.22 + Vector3.UP * 1.68), o * (q * 1.22 + Vector3.UP * 1.68), o * (q * 0.2 + Vector3.UP * 2.75), o * (p * 0.2 + Vector3.UP * 2.75), o.basis * (p + q + Vector3.UP), c)
		if i % 2 == 0: _log(o * (p * 1.3 + Vector3.UP * 1.62), o * (-p * 0.34 + Vector3.UP * 3.25), 0.045, DARK, 5)
		if i % 3 == 1: _rag(o * (p * 2.04 + Vector3.UP * 0.95), rad_to_deg(-a) + turn, 0.3, 0.42, ["5b4632", RUST][i % 2])
	for s: float in [-1.0, 1.0]: _log(o * Vector3(s * 0.72, 0, 1.78), o * Vector3(s * 0.55, 1.75, 1.62), 0.1, DARK, 7)
	kit._quad(kit._at(o.origin), o * Vector3(-0.66, 0, 1.56), o * Vector3(0.66, 0, 1.56), o * Vector3(0.58, 1.2, 1.56), o * Vector3(-0.58, 1.2, 1.56), o.basis * Vector3.BACK, MapKit.tint("0d120c"))
	var skull := o * Vector3(0, 1.45, 1.98)
	_skull(v2(skull), turn, skull.y, 2.3)
	for s: float in [-1.0, 1.0]:
		_log(skull + o.basis * Vector3(s * 0.28, 0.42, 0), skull + o.basis * Vector3(s * 0.72, 0.62, 0.05), 0.07, "b9b199", 6)
		_log(skull + o.basis * Vector3(s * 0.72, 0.62, 0.05), skull + o.basis * Vector3(s * 0.86, 1.02, 0.12), 0.05, "d3ccb6", 6)
	kit.stone(o * Transform3D(Basis(Vector3.UP, 0.1), Vector3(0, 0.02, 2.7)), Vector3(1.9, 0.05, 1.3), MapKit.tint("5b2f2a"))
	kit.stone(o * Transform3D(Basis(Vector3.UP, 0.1), Vector3(0, 0.035, 2.7)), Vector3(1.5, 0.05, 0.9), MapKit.tint("4a3a2c"))
	for s: float in [-1.0, 1.0]: _totem_lamp(v2(o * Vector3(s * 1.75, 0, 2.3)))
	var l := OmniLight3D.new()
	l.light_color = Color(0.45, 1.0, 0.35); l.light_energy = 1.5; l.omni_range = 4.2; l.light_specular = 0.0
	l.position = o * Vector3(0, 0.9, 2.1)
	add_child(l)

## Череп на колу, в глазницах зелёный огонёк.
func _totem_lamp(at: Vector2) -> void:
	_log(v3(at, -0.05), v3(at, 0.95), 0.05, DARK, 5)
	_skull(at, kit.r(-20, 20), 0.9, 1.25)
	for s: float in [-1.0, 1.0]: art.glow_bead(v3(at + Vector2(s * 0.07, 0.17), 1.095), 0.045, Color(0.35, 1.0, 0.25))

func skull_pole(at: Vector2) -> void:
	solid_round(at, 0.16)
	covers.pop_back()
	if not kit.on: return
	var high := kit.r(1.5, 1.9)
	_log(v3(at, -0.1), v3(at + Vector2(kit.r(-0.1, 0.1), 0), high), 0.07, DARK, 6)
	_log(v3(at + Vector2(-0.4, 0.05), high - 0.35), v3(at + Vector2(0.4, 0.05), high - 0.28), 0.04, DARK, 5)
	_skull(at, kit.r(-30, 30), high - 0.04, 1.35)
	_rag(v3(at + Vector2(0, 0.09), high - 0.32), 0.0, 0.5, 0.7)

## Факел на шесте.
func torch(at: Vector2) -> void:
	solid_round(at, 0.16)
	covers.pop_back()
	if not kit.on: return
	_log(v3(at, -0.1), v3(at, 1.35), 0.07, DARK, 6)
	kit.drum(Transform3D(Basis.IDENTITY, v3(at, 1.3)), 0.09, 0.15, 0.2, MapKit.tint("2a211a"), 7)
	_hearth(v3(at, 1.45), 0.42, 5.0, 1.5)

## Место вожака: валун со шкурой, за спиной бивни и черепа.
func throne(at: Vector2) -> void:
	solid_box(at, Vector2(2.4, 1.3))
	covers.pop_back()
	strong.push_front(at + Vector2(0, 1.9))
	worn.append(Vector3(at.x, 3.2, at.y + 1.0))
	if not kit.on: return
	for q: Array in [[Vector2(-0.75, -0.1), 0.62], [Vector2(0.75, -0.05), 0.6], [Vector2(0, -0.35), 0.8]]: kit.rock(v3(at + q[0], 0.25), q[1], art.pick(Land.ROCK if where == Where.CAVE else Land.CLIFF))
	kit.stone(Transform3D(Basis.IDENTITY, v3(at + Vector2(0, 0.2), 0.42)), Vector3(1.15, 0.3, 0.9), MapKit.tint("5d4530"))
	kit.stone(Transform3D(Basis(Vector3.RIGHT, 0.06), v3(at + Vector2(0, 0.32), 0.6)), Vector3(1.0, 0.07, 0.95), MapKit.tint("7d6646"))
	for s: float in [-1.0, 1.0]:
		for k in 3: _log(v3(at + Vector2(s * (0.3 + 0.28 * k), -0.45), 0.2), v3(at + Vector2(s * (0.42 + 0.5 * k), -0.6), 2.2 - 0.35 * k), 0.085 - 0.012 * k, "cfc7ae", 6)
		_skull(at + Vector2(s * 0.78, 0.35), s * 20.0, 0.62, 1.3)
	_skull(at + Vector2(0, -0.5), 0.0, 1.75, 2.4)
	for i in 3: _skull(at + Vector2(kit.r(-1.4, 1.4), kit.r(0.85, 1.2)), kit.r(-60, 60))

## Куча награбленного: ящики, бочка, мешки.
func loot(at: Vector2, big := false) -> void:
	_crate(at, 0.85, kit.r(-15, 15))
	_barrel(at + m(1.0, 0.1) - m(0, 0))
	if big: _crate(at + m(-0.95, 0.15), 0.7, kit.r(-25, 25)); _barrel(at + m(0.5, -0.85)); _crate(at + m(-0.45, -0.85), 0.8, kit.r(-10, 10))
	if not kit.on: return
	for i in (5 if big else 3):
		var p := at + Vector2(kit.r(-1.3, 1.5), kit.r(0.65, 1.15))
		var s := kit.r(0.24, 0.34)
		kit.rock(v3(p, s * 0.45), s, MapKit.tint(kit.pick(["8a7450", "97835f", "7a6444"])), 0.85)
		kit.drum(Transform3D(Basis.IDENTITY, v3(p, s)), 0.08, 0.13, 0.12, MapKit.tint("6d5a3c"), 6)

## Шкуры сушатся на жерди.
func hides(at: Vector2, turn := 0.0) -> void:
	var d := Vector2.from_angle(deg_to_rad(turn))
	_low(at - d, at + d, 0.3)
	if not kit.on: return
	for s: float in [-1.0, 1.0]: for z: float in [-0.25, 0.25]: _log(v3(at + d * s * 1.15 + d.orthogonal() * z), v3(at + d * s * 1.1 - d.orthogonal() * z * 0.25, 1.45), 0.045, DARK, 5)
	_log(v3(at - d * 1.3, 1.32), v3(at + d * 1.3, 1.32), 0.045, DARK, 5)
	for k in 3: _rag(v3(at + d * (k - 1) * 0.72, 1.32), turn, 0.56, kit.r(0.7, 1.0), ["7a5d3f", "8f7450", "5f4636"][k])

func shroom_spot(at: Vector2, n := 8, lamp := 1.2) -> void: art.patch(at, n, kit.r(0.28, 0.4), lamp)

# ------------------------------------------------------------ природа
## Трава, деревья вокруг, у камеры только низкое: высокое закрыло бы бой.
func _grow() -> void:
	if not kit.on: return
	var wood := where == Where.WOOD
	var bloom: Array[String] = ["c96f8e", "e8e2c4"]
	if wood: bloom = ["6f8b3e", "527033"]
	var yard := paved.grow(-4.5)
	var box := yard.grow_individual(8.0, 9.0, 8.0, 4.0)
	for i in int(box.get_area() * (1.5 if wood else 1.9)):
		var p := Vector2(kit.r(box.position.x, box.end.x), kit.r(box.position.y, box.end.y))
		if path_at(p) < 1.15: continue
		var o := _to_poly(p, outline)
		var y := art.height(p, o, 99.0) if o > 0.0 else -0.05
		if not wood and i % 4 == 0 and kit._noise.get_noise_2d(p.x * 1.1 + 15.0, p.y * 1.1) > 0.0: _spray(v3(p, y), kit.r(0.6, 1.0), MapKit.tint(["e8e2c4", "e3c04a", "c96f8e", "8f86d6"][int(absf(kit._noise.get_noise_2d(p.x * 0.5, p.y * 0.5 + 90.0)) * 14.0) % 4]))
		elif wood and i % 9 == 0: art.fern(p, kit.r(0.8, 1.5), ["4c6f34", "3d6132", "587a3a"]) if o <= 0.0 else kit.tuft(v3(p, y), 1.8)
		else: kit.tuft(v3(p, y - 0.02), kit.r(0.8, 1.6))
	var line := outline
	for i in line.size():
		var a := line[i]
		var b := line[(i + 1) % line.size()]
		var d := (b - a).normalized()
		var out := d.orthogonal()
		if Geometry2D.is_point_in_polygon((a + b) * 0.5 + out * 0.2, line): out = -out
		var x := kit.r(0.0, 0.6)
		while x < a.distance_to(b):
			var near := out.y > 0.3
			var s := kit.r(0.3, 0.55) if near else kit.r(0.45, 0.95)
			var p := a + d * x + out * (s * 0.8 + kit.r(0.1, 0.5))
			x += s * kit.r(1.5, 2.6)
			if trails.any(func(t: Array) -> bool: return _to_line(p, t[0], t[1]) < 1.6): continue
			if kit.rng.randf() < 0.55: _bush(v3(p, 0.0), kit.r(0.35, 0.55) if near else kit.r(0.5, 0.95), bloom)
			else: kit.rock(v3(p, s * 0.2), s, art.pick(Land.CLIFF))
	# лес: в чаще плотно, на лугу редкие деревья вдалеке
	var all: Array[Vector2] = []
	var wide := yard.grow_individual(12.0, 14.0, 12.0, 0.0)
	for i in (1500 if wood else 170):
		var p := Vector2(kit.r(wide.position.x, wide.end.x), kit.r(wide.position.y, wide.end.y))
		var o := _to_poly(p, outline)
		if o < (1.3 if wood else 4.0) or o > 13.0 or all.any(func(q: Vector2) -> bool: return q.distance_to(p) < (2.3 if wood else 5.0)): continue
		# к югу от дерева должно быть чисто: камера смотрит оттуда
		if range(1, 9).any(func(k: int) -> bool: return Geometry2D.is_point_in_polygon(p - Vector2(0, k), outline)): continue
		if trails.any(func(t: Array) -> bool: return _to_line(p, t[0], t[1]) < 2.2): continue
		all.append(p)
		var k := kit.r(1.15, 1.75)
		if wood and i % 5 < 2: _pine(v3(p, art.height(p, o, 99.0) - 0.2), k)
		else: _leafy(v3(p, art.height(p, o, 99.0) - 0.2), k)
	_motes()

func _pine(at: Vector3, k: float) -> void:
	kit.drum(Transform3D(Basis.IDENTITY, at), 0.24 * k, 0.16 * k, 1.2 * k, MapKit.tint("46382b"), 7)
	var c := MapKit.tint(kit.pick(["2f4a33", "35533a", "2a4230"]))
	for i in 4: kit.drum(Transform3D(Basis(Vector3.UP, kit.r(0, 1)), at + Vector3.UP * (0.8 + 0.72 * i) * k), (1.3 - 0.27 * i) * k, 0.1 * k, 1.15 * k, c * (0.72 + 0.13 * i), 8)

## Дерево внутри лагеря: ствол твёрдый.
func tree_in(at: Vector2, k := 1.2) -> void:
	solid_round(at, 0.34 * k)
	if kit.on: _leafy(v3(at, -0.1), k)

## Пещера: мелкие камни, папоротник у стен, светящиеся грибы ставит form().
func _cavern() -> void:
	if not kit.on: return
	for i in 260:
		var p := Vector2(kit.r(paved.position.x, paved.end.x), kit.r(paved.position.y, paved.end.y))
		var o := out_of(p)
		if o > -0.15 or not fits_ground(p): continue
		if o > -1.3 and i % 3 == 0: art.fern(p, kit.r(0.6, 1.0))
		elif i % 2 == 0: var s := kit.r(0.05, 0.16); kit.rock(v3(p, s * 0.2), s, art.pick(Land.ROCK), 0.6)

## Расщелина поперёк пещеры, через неё дощатые мосты [середина, ширина]. Снаряды летят над ней.
func rift(line: Array[Vector2], wide: float, bridges: Array) -> void:
	_rift = strip(line, wide, 0.3)
	var parts: Array[PackedVector2Array] = [_rift]
	for b: Array in bridges:
		var next: Array[PackedVector2Array] = []
		for q in parts: next.append_array(Geometry2D.clip_polygons(q, rect(b[0], Vector2(b[1], wide + 4.0))))
		parts = next
		if not kit.on: continue
		var half := Vector2(0, wide * 0.5 + 0.75)
		kit.boards(b[0] - half, b[0] + half, b[1] + 0.3)
		for s: float in [-1.0, 1.0]:
			var x := Vector2(s * (b[1] * 0.5 + 0.12), 0)
			for e: float in [-1.0, 1.0]: _log(v3(b[0] + x + half * e, -0.1), v3(b[0] + x + half * e, 1.0), 0.09, DARK, 6)
			_log(v3(b[0] + x - half, 0.85), v3(b[0] + x, 0.62), 0.03, "857556", 4); _log(v3(b[0] + x, 0.62), v3(b[0] + x + half, 0.85), 0.03, "857556", 4)
			_log(v3(b[0] + x * 0.8 - half, -0.12), v3(b[0] + x * 0.8 + half, -0.12), 0.1, DARK, 6)
	for q in parts: pit(q)
	if not kit.on: return
	kit.cliff(_rift, true, 11.0, -0.04)
	art.skirt(_rift)
	for i in _rift.size():
		for k in 4:
			var p := _rift[i].lerp(_rift[(i + 1) % _rift.size()], kit.rng.randf())
			if _to_poly(p, outline) < 0.0 and bridges.all(func(b: Array) -> bool: return absf(p.x - b[0].x) > b[1] * 0.5 + 0.2): kit.rock(v3(p, 0.0), kit.r(0.1, 0.26), art.pick(Land.ROCK), 0.6)
