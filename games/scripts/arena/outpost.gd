class_name Outpost
extends Place
## Аванпост: костёр у ворот, двор, узкий коридор, зал мага. Модель, коллайдеры и места приходят из outpost.glb (tools/build_outpost.py).
## Где край, где проход и как дойти, считает по сетке из тех же коллайдеров, вещи учитывает тоже.

const SH_ROOF := preload("res://assets/shaders/roof.gdshader")
const SH_BANNER := preload("res://assets/shaders/banner.gdshader")

const CELL := 0.4                     ## сторона клетки
const WIDE := 60                      ## клеток по x
const LONG := 123                     ## и по z
const CORNER := Vector2(-12.0, -25.2) ## левый дальний угол сетки
const BODY := 0.42                    ## ближе этого к стене телу не встать
const SEES := 3.0                     ## дальше этого от стены уже всё равно, насколько
const FADE := 0.35                    ## за сколько растворяется крыша
## Вещи, сквозь которые не пройти: насколько высоко они мешают. Выше груди (1.15) ловят и выстрелы, ниже пропускают их над собой.
const HEIGHTS := {"Crate": 1.3, "Barrel": 1.3, "Boom": 1.3, "Shelf": 2.0, "Rack": 1.6, "Dummy": 1.6, "Table": 0.8, "Bench": 0.45, "Sack": 0.5}
## Кто где стоит, выбирают в меню.
const POSTS := ["Двое во дворе, двое у мага", "Все в зале"]
## Места стражи по порядку: первые два рядом с магом и у ворот двора, остальные для больших отрядов.
const YARD := [Vector2(-4.4, 4.6), Vector2(4.6, 3.6), Vector2(-2.6, 8.6), Vector2(2.9, 7.6), Vector2(-7.6, 3.6), Vector2(7.6, 4.6), Vector2(-1.7, 2.2), Vector2(1.9, 1.6)]
const HALL := [Vector2(-2.7, -17.4), Vector2(2.7, -17.4), Vector2(-2.5, -11.7), Vector2(2.5, -11.7), Vector2(-6.2, -18.2), Vector2(6.2, -18.2), Vector2(-6.3, -13.6), Vector2(6.3, -13.6),
	Vector2(-2.6, -14.5), Vector2(2.6, -14.5), Vector2(-4.4, -21.0), Vector2(4.4, -21.0), Vector2(-4.9, -10.8), Vector2(4.9, -10.8), Vector2(-4.7, -15.9), Vector2(4.7, -15.9)]
## Первый маг сидит за столом, остальные у полок, у очага, у жаровни и посреди зала.
const MAGES := [Vector2(0, -21.75), Vector2(-5.9, -22.5), Vector2(5.3, -22.5), Vector2(-7.0, -16.0), Vector2(6.5, -16.2), Vector2(0, -13.2)]
const FLAMES := {"Fire_camp": [1.15, 9.0, 3.6], "Fire_hearth": [1.1, 9.0, 3.4], "Fire_torch_1": [0.5, 6.0, 2.2], "Fire_torch_2": [0.5, 6.0, 2.2], "Fire_hall_1": [1.0, 9.0, 3.2], "Fire_hall_2": [1.0, 9.0, 3.2], "Fire_hall_4": [1.0, 9.0, 3.2]}

var hero: Node3D                      ## за кем следит крыша
var layout := 0                       ## расстановка стражи, номер из POSTS
var in_yard := false                  ## герой прошёл ворота
var inside := false                   ## герой под крышей
var _free := PackedFloat32Array()     ## сколько от клетки до ближайшей стены или вещи
var _walls := PackedFloat32Array()    ## сколько до ближайшей стены, вещи не в счёт
var _near := PackedInt32Array()       ## ближайшая клетка, куда можно дойти от костра; сама она же, если можно сюда
var _land := PackedInt32Array()       ## то же, если бы вещей на полу не было: сюда можно и колдовать
var _map := AStarGrid2D.new()
var _tops := {}                       ## имя узла -> [материал, сколько его уже нет]
var _cloth := {}                      ## знамя -> его материал
var _mine := 0.0                      ## насколько главное знамя уже героя
var _mine_for := 0.0                  ## сколько секунд оно его целиком
var _throne: Node3D
var _throne_at := 0.0
var _sat := 0.0                       ## сидел ли на нём маг в прошлый тик

func _ready() -> void:
	posted = true
	title = "Аванпост"
	hero_at = _spot("At_Hero")
	foe_at = Vector3(hero_at.x, 0, hero_at.z - 5.0)
	stage = Vector3(0, 0, 18.0)
	banner_at = _spot("At_Banner") + Vector3(0, 0, 0.3)
	rest_at = _spot("At_Rest")
	_throne = find_child("Chair_mage", true, false) as Node3D
	_throne_at = _throne.position.z
	covers = covers_of(self)
	for m in find_children("*", "MeshInstance3D", true, false): _harden(m as MeshInstance3D)
	_survey()
	if DisplayServer.get_name() == "headless": return
	_dress()

func _spot(id: String) -> Vector3: return flat((find_child(id, true, false) as Node3D).global_position)

# ------------------------------------------------------------ охрана
func spot(i: int, _n: int, mage: bool) -> Vector3:
	var list: Array = MAGES
	if not mage:
		# первая расстановка чередует двор и зал, во второй все в зале
		list = HALL if layout == 1 or i % 2 == 1 or i >= YARD.size() * 2 else YARD
		if layout == 0 and i < YARD.size() * 2: i /= 2
	var p: Vector2 = list[i % list.size()]
	# мест не хватило: следующие встают на шаг в сторону
	return hold(Vector3(p.x, 0, p.y) + Vector3(0.9, 0, 0.9) * (i / list.size()))

## Во дворе смотрят на ворота, под крышей на дверь зала.
func watch(p: Vector3) -> Vector3: return Vector3(0, 0, 13.4) if p.z > 0.0 and p.z < 13.0 else hero_at if p.z >= 13.0 else Vector3(0, 0, -8.6) if p.z < -9.0 else Vector3(0, 0, 0.4)
func guarded(p: Vector3) -> bool: return p.z < 15.6
func lair() -> Rect2: return Rect2(-8.0, -23.5, 16.0, 13.9)
func at_lair(p: Vector3) -> bool: return roofed(p)
func paint(k: float) -> void:
	_mine = k
	_mine_for = 0.0
	if k > 0.0: return
	for id: String in _cloth: _dye(id, 0.0)
func _dye(id: String, k: float) -> void: (_cloth[id] as ShaderMaterial).set_shader_parameter("mine", k)
func chair(k: float) -> void:
	if k < _sat and _sat == 1.0 and hero and hero.is_inside_tree(): Sfx.play("chair", _throne.global_position)
	_sat = k
	_throne.position.z = _throne_at - 0.6 * (1.0 - smoothstep(0.0, 1.0, k))

# ------------------------------------------------------------ вещи
## У вещей коллайдеров в модели нет: ставим коробку по сетке.
func _harden(m: MeshInstance3D) -> void:
	var kind := str(m.name).get_slice("_", 0)
	if not HEIGHTS.has(kind) or not str(m.name).contains("_"): return
	var box := m.mesh.get_aabb()
	var s := BoxShape3D.new()
	s.size = Vector3(box.size.x, HEIGHTS[kind], box.size.z)
	if kind == "Dummy": s.size = Vector3(0.6, HEIGHTS[kind], 0.6)
	var c := CollisionShape3D.new()
	c.shape = s
	c.position = Vector3(box.get_center().x, HEIGHTS[kind] * 0.5, box.get_center().z)
	var b := StaticBody3D.new()
	b.collision_layer = Combat.LAYER_WORLD
	b.collision_mask = 0
	b.add_child(c)
	m.add_child(b)

# ------------------------------------------------------------ сетка
func _survey() -> void:
	_free.resize(WIDE * LONG); _free.fill(SEES)
	_walls.resize(WIDE * LONG); _walls.fill(SEES)
	for c in find_children("*", "CollisionShape3D", true, false):
		var s := c as CollisionShape3D
		var foot := _footprint(s)
		if foot.is_empty(): continue
		_stamp(_free, foot, 1.6)
		if str(s.get_parent().name).begins_with("Wall"): _stamp(_walls, foot, SEES)
	_map.region = Rect2i(0, 0, WIDE, LONG)
	_map.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_map.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_map.update()
	_near = _flood(_free)
	_land = _flood(_walls)
	for c in WIDE * LONG:
		var id := Vector2i(c % WIDE, c / WIDE)
		_map.set_point_solid(id, _near[c] != c)
		# от стен путь держится чуть поодаль, чтобы не цеплять углы
		_map.set_point_weight_scale(id, 1.0 + 2.5 * clampf(1.0 - (_free[c] - BODY) / 0.5, 0.0, 1.0))

## След вещи на полу. Пусто, если она лежит ниже колена.
func _footprint(s: CollisionShape3D) -> PackedVector2Array:
	var pts := PackedVector3Array()
	if s.shape is BoxShape3D:
		var h := (s.shape as BoxShape3D).size * 0.5
		for x: float in [-h.x, h.x]:
			for z: float in [-h.z, h.z]:
				for y: float in [-h.y, h.y]: pts.append(Vector3(x, y, z))
	else: pts = (s.shape as ConvexPolygonShape3D).points
	var flat_ := PackedVector2Array()
	var top := -INF
	for p in pts:
		var q := s.global_transform * p
		top = maxf(top, q.y)
		flat_.append(Vector2(q.x, q.z))
	return Geometry2D.convex_hull(flat_) if top > 0.3 else PackedVector2Array()

func _stamp(field: PackedFloat32Array, foot: PackedVector2Array, far: float) -> void:
	var lo := foot[0]
	var hi := foot[0]
	for p in foot: lo = lo.min(p); hi = hi.max(p)
	var from := ((lo - Vector2(far, far) - CORNER) / CELL).floor()
	var to := ((hi + Vector2(far, far) - CORNER) / CELL).ceil()
	for z in range(maxi(0, int(from.y)), mini(LONG, int(to.y) + 1)):
		for x in range(maxi(0, int(from.x)), mini(WIDE, int(to.x) + 1)):
			var p := CORNER + Vector2(x + 0.5, z + 0.5) * CELL
			var i := z * WIDE + x
			var d := 0.0
			if not Geometry2D.is_point_in_polygon(p, foot):
				d = INF
				for k in foot.size() - 1: d = minf(d, Geometry2D.get_closest_point_to_segment(p, foot[k], foot[k + 1]).distance_to(p))
			if d < field[i]: field[i] = d

## Куда можно дойти от костра. Для каждой клетки ближайшая такая: она сама, если дойти можно.
func _flood(field: PackedFloat32Array) -> PackedInt32Array:
	var near := PackedInt32Array()
	near.resize(WIDE * LONG); near.fill(-1)
	var line := PackedInt32Array([_index(_id(hero_at))])
	near[line[0]] = line[0]
	var i := 0
	while i < line.size():
		var c := line[i]; i += 1
		for n in _beside(c):
			if near[n] < 0 and field[n] >= BODY: near[n] = n; line.append(n)
	i = 0
	while i < line.size():
		var c := line[i]; i += 1
		for n in _beside(c): if near[n] < 0: near[n] = near[c]; line.append(n)
	return near

func _beside(c: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	var x := c % WIDE
	var z := c / WIDE
	if x > 0: out.append(c - 1)
	if x < WIDE - 1: out.append(c + 1)
	if z > 0: out.append(c - WIDE)
	if z < LONG - 1: out.append(c + WIDE)
	return out

func _id(p: Vector3) -> Vector2i:
	return Vector2i(((Vector2(p.x, p.z) - CORNER) / CELL).floor()).clamp(Vector2i.ZERO, Vector2i(WIDE - 1, LONG - 1))
func _index(id: Vector2i) -> int: return id.y * WIDE + id.x
func _at(c: int) -> Vector3: return Vector3(CORNER.x + (c % WIDE + 0.5) * CELL, 0, CORNER.y + (c / WIDE + 0.5) * CELL)

## Сколько до стены в любой точке, а не только в середине клетки.
func _read(field: PackedFloat32Array, p: Vector3) -> float:
	var u := clampf((p.x - CORNER.x) / CELL - 0.5, 0.0, WIDE - 1.001)
	var v := clampf((p.z - CORNER.y) / CELL - 0.5, 0.0, LONG - 1.001)
	var x := int(u)
	var z := int(v)
	var i := z * WIDE + x
	u -= x; v -= z
	return (field[i] * (1.0 - u) + field[i + 1] * u) * (1.0 - v) + (field[i + WIDE] * (1.0 - u) + field[i + WIDE + 1] * u) * v

func _reachable(p: Vector3) -> bool: return _near[_index(_id(p))] == _index(_id(p))

# ------------------------------------------------------------ ответы о форме карты
func hold(p: Vector3, margin := 0.0) -> Vector3: return _pull(_walls, _land, flat(p), BODY + margin)

## Ближайшее к p место, где до стен не меньше need. Сначала туда, куда вообще можно дойти, потом понемногу от стены.
func _pull(field: PackedFloat32Array, near: PackedInt32Array, p: Vector3, need: float) -> Vector3:
	var c := _index(_id(p))
	var q := p if near[c] == c else _at(near[c])
	for i in 8:
		var now_ := _read(field, q)
		if now_ >= need: return q
		var to := q
		for a in 8:
			var t := q + Vector3(sin(a * PI / 4), 0, cos(a * PI / 4)) * 0.3
			var f := _read(field, t)
			if f > now_ + 0.02: now_ = f; to = t
		if to == q: return q
		q = to
	return q

func over(p: Vector3, margin := 0.0) -> float:
	var c := _index(_id(p))
	var out := maxf(0.0, BODY + margin - _read(_walls, p))
	return out if _land[c] == c else maxf(out, margin) + _at(_land[c]).distance_to(flat(p))

## Можно ли пройти от a до b прямо, не задев ничего телом такого размера. У самых концов стена может быть и ближе.
func straight(a: Vector3, b: Vector3, size := BODY) -> bool:
	var far := a.distance_to(b)
	var n := ceili(far / 0.3)
	var from := _read(_free, a)
	var to := _read(_free, b)
	for i in range(1, n):
		var t := far * i / n
		if _read(_free, a.lerp(b, float(i) / n)) < minf(size, minf(from + t * 0.5, to + (far - t) * 0.5)) - 0.05: return false
	return true

func toward(from: Vector3, goal: Vector3, size: float, _side: float) -> Vector3:
	if straight(from, goal, size): return goal
	var path := _map.get_id_path(_cell(from), _cell(goal), true)
	if path.size() < 2: return goal
	# идём к самой дальней точке пути, до которой дойдём прямо
	var out := _at(_index(path[1]))
	for i in range(2, path.size(), 2):
		var q := _at(_index(path[i]))
		if not straight(from, q, size): break
		out = q
	return out

func _cell(p: Vector3) -> Vector2i:
	var c := _near[_index(_id(p))]
	return Vector2i(c % WIDE, c / WIDE)

## Сколько метров отсюда можно пройти прямо в сторону dir.
func run(p: Vector3, dir: Vector3, far: float) -> float:
	var from := _read(_free, p)
	var t := 0.0
	while t < far:
		t = minf(far, t + 0.3)
		var q := p + dir * t
		if _read(_free, q) < minf(BODY, from + t * 0.5) - 0.05 or not _reachable(q): return maxf(0.0, t - 0.3)
	return far

## В тесноте место сбоку от героя оказывается в стене: тогда берём ближайшую сторону, где столько пройти можно.
func around(p: Vector3, dir: Vector3, far: float) -> Vector3:
	var from := _pull(_free, _near, flat(p), BODY)
	var best := from
	var most := -INF
	for a: float in [0.0, 25.0, -25.0, 50.0, -50.0, 80.0, -80.0, 115.0, -115.0, 155.0, -155.0]:
		var d := dir.rotated(Vector3.UP, deg_to_rad(a))
		var free := run(from, d, far)
		if free >= far: return from + d * far
		var s := free - absf(a) * 0.012
		if s > most: most = s; best = from + d * free
	return best

func ahead(p: Vector3, go: Vector3, t: float) -> Vector3:
	var far := go.length() * t
	return p if far < 0.05 else p + go.normalized() * run(p, go.normalized(), far)

## Столы и скамьи ниже груди, поэтому смотрим от колена.
func room(who: Fighter, dir: Vector3, far: float) -> float: return Combat.free_distance(who, who.global_position + Vector3.UP * 0.42, dir, far)

# ------------------------------------------------------------ крыша
static func roofed(p: Vector3) -> bool: return absf(p.x) < 2.6 and p.z < 0.0 and p.z > -9.4 or absf(p.x) < 9.2 and p.z < -9.0 and p.z > -24.7
func hidden(p: Vector3) -> bool: return not inside and roofed(p)
func in_sight(from: Vector3, to: Vector3) -> Vector3:
	if not hidden(to): return to
	var n := ceili(from.distance_to(to) / 0.2)
	var out := flat(from)
	for i in range(1, n):
		var p := from.lerp(to, float(i) / n)
		if hidden(p): break
		out = p
	return hold(out)

## Крыша и верх ворот пропадают, когда герой под ними, и возвращаются, когда вышел. У порога не мигают.
func _look() -> void:
	if hero == null or not is_instance_valid(hero): return
	var p := hero.global_position
	in_yard = p.z < (14.9 if in_yard else 14.5)
	inside = p.z < (0.9 if inside else 0.35) and (absf(p.x) < 2.6 or p.z < -9.0)

func _process(dt: float) -> void:
	super(dt)
	_look()
	for id: String in _tops:
		var top: Array = _tops[id]
		var gone := in_yard if id.begins_with("Top_Gate") or id.begins_with("Top_Banner") else inside
		var k := move_toward(top[1], 1.0 if gone else 0.0, dt / FADE)
		if k == top[1]: continue
		top[1] = k
		(top[0] as ShaderMaterial).set_shader_parameter("gone", k)
		(top[2] as MeshInstance3D).visible = k < 1.0
	if _mine > 0.0 and _mine_for < 5.0: _flags(dt)

## За главным знаменем меняют цвет остальные, ближние раньше дальних.
func _flags(dt: float) -> void:
	if _mine >= 1.0: _mine_for += dt
	for id: String in _cloth:
		var far := flat((find_child(id, true, false) as Node3D).global_position).distance_to(banner_at) / 14.0
		_dye(id, _mine if id == "Banner_main" else clampf((_mine_for - 0.4 - far) / 1.1, 0.0, 1.0))

# ------------------------------------------------------------ вид
func _dress() -> void:
	var stone := Fx.mat(SH_STONE)
	for n in find_children("*", "MeshInstance3D", true, false):
		var m := n as MeshInstance3D
		var id := str(m.name)
		if id.begins_with("Banner") or id.begins_with("Top_Banner"):
			var cut := m.mesh.get_aabb().size
			_cloth[id] = Fx.mat(SH_BANNER, {size = Vector2(cut.x, cut.y)})
			m.material_override = _cloth[id]
			if id.begins_with("Top"): _tops[id] = [_cloth[id], 0.0, m]
		elif id.begins_with("Top_"):
			var r := Fx.mat(SH_ROOF)
			r.set_shader_parameter("glow", 2.6 if id == "Top_Glow" else 0.0)
			m.material_override = r
			_tops[id] = [r, 0.0, m]
			if id == "Top_Glow": m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; continue
			# тень от крыши остаётся и тогда, когда самой крыши не видно
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var shade := MeshInstance3D.new()
			shade.mesh = m.mesh
			shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			m.get_parent().add_child(shade)
			shade.global_transform = m.global_transform
		else: m.material_override = stone
	for f in find_children("Fire_*", "Node3D", true, false):
		var a: Array = FLAMES.get(str(f.name), [1.0, 7.5, 3.0])
		_fire(f as Node3D, a[0], a[1], a[2], str(f.name) in ["Fire_camp", "Fire_hall_1", "Fire_hall_2", "Fire_hearth"])
	for l in _fires:
		l.distance_fade_enabled = true
		l.distance_fade_begin = 26.0
		l.distance_fade_length = 6.0
		l.distance_fade_shadow = 24.0
	# общий тёплый свет зала, чтобы колонны и середина не терялись в темноте
	var warm := OmniLight3D.new()
	warm.position = Vector3(0, 5.2, -15.5)
	warm.light_color = Color(1.0, 0.68, 0.42)
	warm.light_energy = 1.5
	warm.omni_range = 15.0
	warm.omni_attenuation = 0.7
	warm.light_specular = 0.0
	add_child(warm)
	_flame_walls()

## Стены для струи огнемёта. Больше тридцати таких коробок на одну струю видеокарта не считает, поэтому только большие.
func _flame_walls() -> void:
	for s: float in [-1.0, 1.0]:
		for b: Array in [[2.0, 10.7, 13.0, 13.7], [10.0, 10.7, -0.7, 13.7], [1.7, 10.7, -0.7, 0.0], [1.9, 2.6, -8.3, -0.7], [1.7, 9.2, -9.0, -8.3], [8.5, 9.2, -24.7, -8.3]]:
			_stops_fire(Vector3(b[1] - b[0], 4.0, b[3] - b[2]), Vector3(s * (b[0] + b[1]) * 0.5, 2.0, (b[2] + b[3]) * 0.5))
	_stops_fire(Vector3(18.4, 4.0, 0.7), Vector3(0, 2.0, -24.35))
	_stops_fire(Vector3(24, 1, 50), Vector3(0, -0.5, 0))
	for c in covers: _stops_fire(Vector3(c.y * 1.75, 5.0, c.y * 1.75), Vector3(c.x, 2.5, c.z))
