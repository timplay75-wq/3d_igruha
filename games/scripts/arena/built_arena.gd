class_name BuiltArena
extends Place
## Арена, которую строит код. Наследник (файл в maps/) описывает место в build(): контур, стены, ямы, лаву, ловушки, украшения.
## Отсюда же берутся столкновения, поле «сколько до края» и обход препятствий, поэтому рисовать и описывать дважды не надо.
## Точки задаются как Vector2(x, z): x вправо, z к камере. Метры.

const CELL := 0.5                     ## шаг сетки для обхода
const BODY := 0.45                    ## сколько места нужно телу от середины до стены
const TALL := 4.0                     ## высота столкновений: выше любого снаряда

var outline := PackedVector2Array()   ## край места, где ходят
var pits: Array[PackedVector2Array] = []
var pools: Array[PackedVector2Array] = []   ## лава
var solids: Array = []                ## [«круг», середина, радиус], [«брус», середина, половины сторон, угол] или [«форма», контур]
var lows: Array = []                  ## низкие ограды: [от, до, толщина]
var spots: Array[Vector3] = []        ## готовые места врагов, первое главное
var traps: Array[Trap] = []
var kit := MapKit.new()               ## рисует камни, пол, стены
var rng := RandomNumberGenerator.new()   ## для форм: одинаково при каждом запуске, с картинкой и без

var _box := Rect2()
var _wide := 0
var _edge := PackedFloat32Array()     ## до контура, ям и оград; внутри них минус
var _room := PackedFloat32Array()     ## до любого препятствия
var _hot := PackedFloat32Array()      ## до лавы; пусто, если её нет
var _grid := AStarGrid2D.new()
var _body: StaticBody3D
var _low_body: StaticBody3D
var _walled := {}                     ## какие отрезки контура закрыты стеной
var _guests := {}                     ## препятствия, которых раньше не было: ледяная стена и похожее

## Переопределить: описать арену. Сначала контур, ямы и лава, потом стены и украшения. Пол, обрывы и землю вокруг положит сама.
func build() -> void: pass

func _ready() -> void:
	maze = true
	rng.seed = hash(get_script().resource_path)
	kit.rng.seed = rng.seed
	kit.arena = self
	_body = _still(Combat.LAYER_WORLD)
	_low_body = _still(Combat.LAYER_LOW)
	build()
	_measure()
	_fences()
	if not kit.on: return
	kit.finish()
	for f in find_children("Fire_*", "Node3D", true, false): _fire(f as Node3D)
	_particle_walls()

func _still(layer: int) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = layer
	b.collision_mask = 0
	add_child(b)
	return b

static func v3(p: Vector2, y := 0.0) -> Vector3: return Vector3(p.x, y, p.y)
static func v2(p: Vector3) -> Vector2: return Vector2(p.x, p.z)

# ================================================================ контуры
## Прямоугольник. turn: поворот в градусах.
static func rect(mid: Vector2, size: Vector2, turn := 0.0) -> PackedVector2Array:
	var h := size * 0.5
	var out := PackedVector2Array()
	for q: Vector2 in [Vector2(-h.x, -h.y), Vector2(h.x, -h.y), h, Vector2(-h.x, h.y)]: out.append(mid + q.rotated(deg_to_rad(turn)))
	return out

## Прямоугольник со срезанными углами.
static func cut_rect(mid: Vector2, size: Vector2, cut := 2.0) -> PackedVector2Array:
	var h := size * 0.5
	var out := PackedVector2Array()
	for q: Vector2 in [Vector2(-h.x + cut, -h.y), Vector2(h.x - cut, -h.y), Vector2(h.x, -h.y + cut), Vector2(h.x, h.y - cut), Vector2(h.x - cut, h.y), Vector2(-h.x + cut, h.y), Vector2(-h.x, h.y - cut), Vector2(-h.x, -h.y + cut)]: out.append(mid + q)
	return out

## Круг или овал. rough: насколько край неровный, 0..0.3.
func oval(mid: Vector2, r: Vector2, n := 28, rough := 0.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n: out.append(mid + Vector2(cos(TAU * i / n), sin(TAU * i / n)) * r * (1.0 + rng.randf_range(-rough, rough)))
	return out

## Полоса шириной wide вдоль ломаной: русло лавы, трещина, дорога. rough: неровность краёв в метрах.
func strip(line: Array[Vector2], wide: float, rough := 0.0) -> PackedVector2Array:
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	for i in line.size():
		var way := (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized().orthogonal()
		left.append(line[i] + way * (wide * 0.5 + rng.randf_range(-rough, rough)))
		right.append(line[i] - way * (wide * 0.5 + rng.randf_range(-rough, rough)))
	right.reverse()
	return left + right

## Кусок кольца между радиусами r0 и r1 и углами a0 и a1.
static func ring_piece(mid: Vector2, r0: float, r1: float, a0: float, a1: float, n := 8) -> PackedVector2Array:
	var out := PackedVector2Array()
	if a1 - a0 > TAU - 0.01 and r0 < 0.01:
		for i in n: out.append(mid + Vector2.from_angle(TAU * i / n) * r1)
		return out
	for i in n: out.append(mid + Vector2.from_angle(lerpf(a0, a1, float(i) / (n - 1))) * r1)
	if r0 < 0.01: out.append(mid); return out
	for i in n: out.append(mid + Vector2.from_angle(lerpf(a1, a0, float(i) / (n - 1))) * r0)
	return out

# ================================================================ из чего строят
## Каменная стена: ни пройти, ни прострелить. Бойца прямо за ней от камеры не видно примерно на 0,7 её высоты, поэтому выше 1,8 не делай.
func wall(a: Vector2, b: Vector2, high := 1.7, thick := 0.75) -> void:
	_bar((a + b) * 0.5, Vector2(a.distance_to(b) * 0.5, thick * 0.5), (b - a).angle())
	kit.masonry(a, b, high, thick)

## Стена снаружи контура. high: высота или Callable(середина отрезка) -> высота, обычно north_high. from, to: какие отрезки контура, по умолчанию все.
## Где стены нет, там обрыв: тело не пустит, снаряд улетит.
func rim_wall(high: Variant, from := 0, to := -1) -> void:
	var n := outline.size()
	var side := 1.0 if Geometry2D.is_polygon_clockwise(outline) else -1.0
	for i in range(from, (n if to < 0 else to)):
		var a := outline[i]
		var b := outline[(i + 1) % n]
		var out := (b - a).normalized().orthogonal() * side * -0.42
		if Geometry2D.is_point_in_polygon((a + b) * 0.5 + out * 0.3, outline): out = -out
		var h: float = high.call((a + b) * 0.5) if high is Callable else float(high)
		_walled[i] = true
		var way := (b - a).normalized()
		var more := _joint(i)
		_bar((a - way * more.x + b + way * more.y) * 0.5 + out, Vector2((a.distance_to(b) + more.x + more.y) * 0.5, 0.42), way.angle(), false)
		if h > 0.0: kit.masonry(a + out, b + out, h, 0.75)

## Насколько загородка снаружи отрезка i длиннее его в начале и в конце, чтобы сойтись с соседними и не торчать внутрь в нишах.
func _joint(i: int) -> Vector2:
	var n := outline.size()
	var area := 0.0
	for k in n: area += outline[k].cross(outline[(k + 1) % n])
	var ends: Array[float] = []
	for k: int in [i, i + 1]:
		var bend := (outline[k % n] - outline[(k + n - 1) % n]).angle_to(outline[(k + 1) % n] - outline[k % n]) * signf(area)
		ends.append(minf(0.42 * tan(minf(bend, 2.0) * 0.5), 0.6) if bend > 0.0 else -minf(0.84 * tan(maxf(0.0, -bend - PI * 0.5)), 0.6))
	return Vector2(ends[0], ends[1])

## Высота обычной наружной стены: на севере высокая, у камеры низкая.
func north_high(p: Vector2) -> float:
	var lo := INF
	var hi := -INF
	for q in outline: lo = minf(lo, q.y); hi = maxf(hi, q.y)
	return lerpf(3.0, 0.55, pow(clampf((p.y - lo) / (hi - lo), 0.0, 1.0), 0.6))

## Круглая колонна. broken: верх сколот.
func pillar(at: Vector2, r := 0.62, high := 2.0, broken := true) -> void:
	_round(at, r + 0.04)
	kit.column(at, r, high, broken)

## Каменная глыба: size это ширина, высота, глубина.
func block(at: Vector2, size: Vector3, turn := 0.0, color: Variant = null) -> void:
	_bar(at, Vector2(size.x, size.z) * 0.5, deg_to_rad(turn))
	kit.stone(Transform3D(Basis(Vector3.UP, -deg_to_rad(turn)), v3(at, size.y * 0.5)), size, color, 0.07)

## Валун.
func boulder(at: Vector2, r := 1.0) -> void:
	_round(at, r * 0.92)
	kit.rock(v3(at, r * 0.35), r * 1.12)

## Только столкновение, без картинки: под свои украшения.
func solid_round(at: Vector2, r: float) -> void: _round(at, r)
func solid_box(at: Vector2, size: Vector2, turn := 0.0) -> void: _bar(at, size * 0.5, deg_to_rad(turn))

## Пропасть: не пройти, но снаряды летят насквозь.
func pit(shape: PackedVector2Array) -> void: pits.append(shape)

## Низкая ограда: через неё стреляют, но не ходят.
func parapet(a: Vector2, b: Vector2, high := 0.6) -> void:
	lows.append([a, b, 0.45])
	_shape(_low_body, Vector3(a.distance_to(b), TALL, 0.45), (a + b) * 0.5, (b - a).angle())
	kit.masonry(a, b, high, 0.45, 0.08)

## Лава: зайти можно, но жжёт.
func lava(shape: PackedVector2Array) -> void:
	pools.append(shape)
	var t := LavaPool.new()
	t.shape = shape
	trap(t)

## Плита с шипами. every: раз в сколько секунд бьёт, first: через сколько в первый раз.
func spikes(at: Vector2, size: Vector2, every := 4.0, first := 2.0, turn := 0.0) -> void:
	var t := Spikes.new()
	t.size = size; t.every = every; t.first = first
	t.position = v3(at); t.rotation.y = -deg_to_rad(turn)
	trap(t)

## Пила, которая ездит от a до b и обратно. speed: метров в секунду.
func saw(a: Vector2, b: Vector2, speed := 4.0, r := 0.75) -> void:
	var t := Saw.new()
	t.a = v3(a); t.b = v3(b); t.speed = speed; t.radius = r
	trap(t)

## Гейзеры: по очереди бьют в этих точках тем же столбом огня, что у магов.
func geyser(at: Array[Vector2], every := 5.0, first := 3.0) -> void:
	var t := Geyser.new()
	t.every = every; t.first = first
	for p in at: t.points.append(v3(p))
	trap(t)

## Источник маны: кто стоит в круге, у того она копится быстрее.
func spring(at: Vector2, r := 1.8) -> void:
	var t := ManaSpring.new()
	t.radius = r; t.position = v3(at)
	trap(t)

func trap(t: Trap) -> void:
	traps.append(t)
	add_child(t)

## Жаровня с живым огнём. Больше шести на арену не ставь: каждая бросает тени.
func brazier(at: Vector2, solid := false) -> void:
	kit.brazier(at)
	if solid: _round(at, 0.35)

# ================================================================ столкновения
func _round(at: Vector2, r: float) -> void:
	solids.append(["круг", at, r])
	covers.append(Vector3(at.x, r, at.y))
	var s := CylinderShape3D.new()
	s.radius = r; s.height = TALL
	_add(_body, s, Transform3D(Basis.IDENTITY, v3(at, TALL * 0.5)))

func _bar(at: Vector2, half: Vector2, angle: float, hides := true) -> void:
	solids.append(["брус", at, half, angle])
	# за короткой глыбой прячутся как за колонной
	if hides and maxf(half.x, half.y) < 1.6: covers.append(Vector3(at.x, maxf(half.x, half.y), at.y))
	_shape(_body, Vector3(half.x * 2.0, TALL, half.y * 2.0), at, angle)

func _shape(on: StaticBody3D, size: Vector3, at: Vector2, angle: float) -> void:
	var s := BoxShape3D.new()
	s.size = size
	_add(on, s, Transform3D(Basis(Vector3.UP, -angle), v3(at, TALL * 0.5)))

func _add(on: StaticBody3D, s: Shape3D, at: Transform3D) -> void:
	var c := CollisionShape3D.new()
	c.shape = s
	c.transform = at
	on.add_child(c)

## Невидимый край ям и контура без стен: тело не пустит, снаряд пропустит. Яма твёрдая целиком, в неё не провалиться и рывком.
func _fences() -> void:
	for p in pits:
		for part in Geometry2D.decompose_polygon_in_convex(p):
			var pts := PackedVector3Array()
			for q in part: pts.append(v3(q, 0.0)); pts.append(v3(q, TALL))
			var s := ConvexPolygonShape3D.new()
			s.points = pts
			_add(_low_body, s, Transform3D.IDENTITY)
	var n := outline.size()
	for i in n:
		if _walled.has(i): continue
		var a := outline[i]
		var b := outline[(i + 1) % n]
		var out := (b - a).normalized().orthogonal() * 0.4
		if Geometry2D.is_point_in_polygon((a + b) * 0.5 + out * 0.3, outline): out = -out
		var way := (b - a).normalized()
		var more := _joint(i)
		_shape(_low_body, Vector3(a.distance_to(b) + more.x + more.y, TALL, 0.8), (a - way * more.x + b + way * more.y) * 0.5 + out, way.angle())

# ================================================================ поле и обход
static func _to_line(p: Vector2, a: Vector2, b: Vector2) -> float: return Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p)

## До края многоугольника, внутри минус.
static func _to_poly(p: Vector2, poly: PackedVector2Array) -> float:
	var d := INF
	for i in poly.size(): d = minf(d, _to_line(p, poly[i], poly[(i + 1) % poly.size()]))
	return -d if Geometry2D.is_point_in_polygon(p, poly) else d

static func _to_bar(p: Vector2, at: Vector2, half: Vector2, angle: float) -> float:
	var q := (p - at).rotated(-angle).abs() - half
	return Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0)

func _measure() -> void:
	_box = Rect2(outline[0], Vector2.ZERO)
	for p in outline: _box = _box.expand(p)
	_box = _box.grow(1.5)
	var size := Vector2i((_box.size / CELL).ceil()) + Vector2i.ONE
	_wide = size.x
	_grid.region = Rect2i(Vector2i.ZERO, size)
	_grid.cell_size = Vector2(CELL, CELL)
	_grid.offset = _box.position
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.update()
	_edge.resize(size.x * size.y)
	_room.resize(_edge.size())
	if not pools.is_empty(): _hot.resize(_edge.size())
	_survey(_grid.region)

const BLOCK := 10                     ## поле считаем квадратами по столько клеток
const BIN := 24.0                     ## препятствия разложены по ящикам такого размера
const FAR := 24.0                     ## дальше этого от середины квадрата препятствие не ищем
const PLENTY := 8.0                   ## столько места вокруг хватает всем: точнее не считаем

## Заполняет поле в этих клетках. Для каждого квадрата сначала отбираем то, что вообще может оказаться ближайшим: на длинной карте препятствий сотни.
## Где до всего далеко, пишем одно число на весь квадрат, не больше настоящего расстояния.
func _survey(part: Rect2i) -> void:
	var far := BLOCK * CELL * 0.75                                      # от середины квадрата до любой его клетки
	var area := Rect2(_box.position + Vector2(part.position) * CELL, Vector2(part.size) * CELL)
	var n := outline.size()
	var rims := _bins(range(n), func(i: int) -> Rect2: return Rect2(outline[i], Vector2.ZERO).expand(outline[(i + 1) % n]), area)
	var pit_bins := _bins(pits, _around, area)
	var low_bins := _bins(lows, func(q: Array) -> Rect2: return Rect2(q[0], Vector2.ZERO).expand(q[1]).grow(q[2]), area)
	var solid_bins := _bins(solids, func(q: Array) -> Rect2: return Rect2(q[1], Vector2.ZERO).grow(q[2]) if q[0] == "круг" else _around(q[1]) if q[0] == "форма" else Rect2(q[1], Vector2.ZERO).grow((q[2] as Vector2).length()), area)
	for by in range(part.position.y, part.end.y, BLOCK):
		for bx in range(part.position.x, part.end.x, BLOCK):
			var cells := Rect2i(bx, by, BLOCK, BLOCK).intersection(part)
			var mid := _box.position + (Vector2(cells.position) + Vector2(cells.size - Vector2i.ONE) * 0.5) * CELL
			var bin := Vector2i((mid / BIN).floor())
			var near := [FAR]                                            # сколько от середины до ближайшего
			var rim := _nearest(rims.get(bin, []), func(i: int) -> float: return _to_line(mid, outline[i], outline[(i + 1) % n]), far, near)
			# край далеко от всего квадрата: внутри он или снаружи, хватит спросить один раз
			var deep := rim.is_empty() or rim.all(func(i: int) -> bool: return _to_line(mid, outline[i], outline[(i + 1) % n]) > far)
			var whole_in := deep and Geometry2D.is_point_in_polygon(mid, outline)
			var holes := _nearest(pit_bins.get(bin, []), func(q: PackedVector2Array) -> float: return _to_poly(mid, q), far, near)
			var bars := _nearest(low_bins.get(bin, []), func(q: Array) -> float: return _to_line(mid, q[0], q[1]) - q[2] * 0.5, far, near)
			var things := _nearest(solid_bins.get(bin, []), func(q: Array) -> float: return _to_solid(mid, q), far, near)
			if deep and near[0] - far > PLENTY and traps.is_empty() and pools.is_empty():
				var all: float = near[0] - far if whole_in else far - near[0]
				for y in range(cells.position.y, cells.end.y): for x in range(cells.position.x, cells.end.x): _edge[y * _wide + x] = all; _room[y * _wide + x] = all
				_grid.fill_solid_region(cells, not whole_in)
				_grid.fill_weight_scale_region(cells, 1.0)
				continue
			for y in range(cells.position.y, cells.end.y):
				for x in range(cells.position.x, cells.end.x):
					var c := Vector2i(x, y)
					var p := _box.position + Vector2(c) * CELL
					var e := FAR - far
					for i: int in rim: e = minf(e, _to_line(p, outline[i], outline[(i + 1) % n]))
					if not (whole_in if deep else Geometry2D.is_point_in_polygon(p, outline)): e = -e
					for q: PackedVector2Array in holes: e = minf(e, _to_poly(p, q))
					for q: Array in bars: e = minf(e, _to_line(p, q[0], q[1]) - q[2] * 0.5)
					var r := e
					for q: Array in things: r = minf(r, _to_solid(p, q))
					var k := y * _wide + x
					_edge[k] = e
					_room[k] = r
					var hot := INF
					for q in pools: hot = minf(hot, _to_poly(p, q))
					if not pools.is_empty(): _hot[k] = hot
					_grid.set_point_solid(c, r < BODY + 0.05)
					_grid.set_point_weight_scale(c, 1.0 if r < BODY + 0.05 else (1.5 if r < 0.9 else 1.0) * (14.0 if hot < 0.35 else _dear(p)))

static func _around(shape: PackedVector2Array) -> Rect2:
	var out := Rect2(shape[0], Vector2.ZERO)
	for p in shape: out = out.expand(p)
	return out

## Раскладывает препятствия по ящикам: в ящике всё, до чего от любой его точки не больше FAR. size: прямоугольник препятствия.
static func _bins(all: Array, size: Callable, area: Rect2) -> Dictionary:
	var out := {}
	for q: Variant in all:
		var box: Rect2 = (size.call(q) as Rect2).grow(FAR)
		if not box.intersects(area): continue
		box = box.intersection(area)
		for x in range(floori(box.position.x / BIN), floori(box.end.x / BIN) + 1):
			for y in range(floori(box.position.y / BIN), floori(box.end.y / BIN) + 1): (out.get_or_add(Vector2i(x, y), []) as Array).append(q)
	return out

static func _to_solid(p: Vector2, q: Array) -> float: return p.distance_to(q[1]) - q[2] if q[0] == "круг" else _to_poly(p, q[1]) if q[0] == "форма" else _to_bar(p, q[1], q[2], q[3])

## Кто из списка может быть ближайшим к какой-нибудь точке не дальше far от той, до которой меряет dist. В least остаётся наименьшее расстояние.
static func _nearest(all: Array, dist: Callable, far: float, least: Array) -> Array:
	if all.is_empty(): return all
	var d := all.map(dist)
	var best := INF
	for x: float in d: best = minf(best, x)
	least[0] = minf(least[0], best)
	var out := []
	for i in all.size(): if d[i] <= best + far * 2.0: out.append(all[i])
	return out

## Во сколько раз неохотнее враги выбирают путь через эту точку.
func _dear(p: Vector2) -> float:
	var k := 1.0
	for t in traps: k = maxf(k, t.dear(v3(p)))
	return k

func _read(f: PackedFloat32Array, p: Vector2) -> float:
	var q := (p - _box.position) / CELL
	var x := clampf(q.x, 0.0, _wide - 1.001)
	var y := clampf(q.y, 0.0, f.size() / _wide - 1.001)
	var i := int(y) * _wide + int(x)
	var fx := x - int(x)
	var out := lerpf(lerpf(f[i], f[i + 1], fx), lerpf(f[i + _wide], f[i + _wide + 1], fx), y - int(y))
	return out if q.x == x and q.y == y else out - q.distance_to(Vector2(x, y)) * CELL

func _slope(f: PackedFloat32Array, p: Vector2) -> Vector2:
	const E := 0.3
	return Vector2(_read(f, p + Vector2(E, 0)) - _read(f, p - Vector2(E, 0)), _read(f, p + Vector2(0, E)) - _read(f, p - Vector2(0, E))).normalized()

func bounds() -> Rect2: return _box

## Сколько свободного места вокруг точки до любого препятствия.
func space(p: Vector3) -> float: return _read(_room, v2(p))
func heat(p: Vector3) -> float: return _read(_hot, v2(p)) if not _hot.is_empty() else INF

func over(p: Vector3, spare := 0.0) -> float: return maxf(0.0, spare - (_read(_edge, v2(p)) - BODY))

func hold(p: Vector3, spare := 0.0) -> Vector3:
	var q := v2(p)
	for i in 12:
		var lack := spare + BODY - _read(_edge, q)
		if lack <= 0.01: return v3(q)
		var up := _slope(_edge, q)
		if up == Vector2.ZERO: break
		q += up * (lack + 0.02)
	if _read(_edge, q) > BODY * 0.5: return v3(q)              # в узком месте весь запас не набрать, и так хорошо
	return v3(_grid.get_point_position(_open(v2(p))))

func edge(p: Vector3, dir: Vector3) -> Vector3:
	var q := v2(p)
	# над ямой ветер идёт свободно, держит его только внешний край
	if -_to_poly(q, outline) > 0.6: return Vector3.ZERO
	var near := Vector2.ZERO
	var d := INF
	for i in outline.size():
		var c := Geometry2D.get_closest_point_to_segment(q, outline[i], outline[(i + 1) % outline.size()])
		if c.distance_to(q) < d: d = c.distance_to(q); near = c
	var n := v3(((q - near) if Geometry2D.is_point_in_polygon(q, outline) else (near - q)).normalized())
	return n if n.dot(dir) < 0.0 else Vector3.ZERO

## Сколько метров можно пройти в эту сторону, пока не кончится земля. Стены тут не считаются, их видит луч.
func _walk(from: Vector3, dir: Vector3, far: float) -> float:
	var a := v2(from)
	var way := v2(dir)
	var t := 0.0
	while t < far:
		var e := _read(_edge, a + way * t) - BODY
		# уже у самого края: пускаем только от него
		if e < 0.03 and (t > 0.2 or _read(_edge, a + way * 0.25) - BODY < e): return t
		t += maxf(e, 0.2)
	return far

func land(p: Vector3, dir: Vector3, far: float, cold := false) -> float:
	var t := 0.0
	while t < far:
		var q := v2(p + dir * t)
		var free := _read(_edge, q)
		if cold and not _hot.is_empty(): free = minf(free, _read(_hot, q))
		if free < 0.15: return t
		t += maxf(free - 0.1, 0.1)
	return far

func chasm(p: Vector3) -> bool: return _read(_edge, v2(p)) < 0.0 and not lows.any(func(q: Array) -> bool: return _to_line(v2(p), q[0], q[1]) < q[2] * 0.5 + 0.2)

func room(who: Fighter, dir: Vector3, far: float) -> float: return minf(Combat.free_distance(who, who.chest(), dir, far), _walk(who.global_position, dir, far))

## Идём от точки a в сторону way, пока свободно и не лава. Сколько метров вышло.
func _reach(a: Vector2, way: Vector2, far: float) -> float:
	var out := 0.0
	var was := _read(_room, a)
	while out < far:
		var t := minf(far, out + 0.4)
		var q := a + way * t
		var r := _read(_room, q)
		# от стены отойти можно, к стене нельзя
		if r < BODY + 0.1 and r <= was or not _hot.is_empty() and _read(_hot, q) < 0.3: break
		was = r
		out = t
	return out

## Место в far метрах от p. Прямо туда не пройти: берём ближнюю сторону, где столько места есть.
func around(p: Vector3, dir: Vector3, far: float) -> Vector3:
	var a := v2(p)
	var way := v2(dir).normalized()
	var most := -INF
	var out := a
	for turn: float in [0.0, 25.0, -25.0, 50.0, -50.0, 80.0, -80.0, 115.0, -115.0, 155.0, -155.0]:
		var d := way.rotated(deg_to_rad(turn))
		var free := _reach(a, d, far)
		if free >= far: return v3(a + d * far)
		var s := free - absf(turn) * 0.012
		if s > most: most = s; out = a + d * free
	return v3(out)

## Ближайшая клетка, где можно стоять.
func _open(p: Vector2) -> Vector2i:
	var c := Vector2i(((p - _box.position) / CELL).round()).clamp(Vector2i.ZERO, _grid.region.size - Vector2i.ONE)
	if not _grid.is_point_solid(c): return c
	var best := c
	var far := INF
	for r in range(1, 60):
		for dy in range(-r, r + 1):
			for dx: int in ([-r, r] if absi(dy) != r else range(-r, r + 1)):
				var q := c + Vector2i(dx, dy)
				if not _grid.is_in_boundsv(q) or _grid.is_point_solid(q): continue
				var d := _grid.get_point_position(q).distance_to(p)
				if d < far: far = d; best = q
		if far < INF: return best
	return best

## Можно ли пройти прямо, не задев ни стен, ни лавы.
func straight(a: Vector2, b: Vector2) -> bool:
	var long := a.distance_to(b)
	for g: Array in _guests.values(): if Geometry2D.segment_intersects_segment(a, b, g[0], g[1]) != null: return false
	var t := minf(0.3, long)
	while true:
		var p := a.lerp(b, t / long) if long > 0.0 else b
		var r := _read(_room, p) - BODY
		if r < 0.02: return false
		if not _hot.is_empty():
			var h := _read(_hot, p) - 0.25
			if h < 0.0: return false
			r = minf(r, h)
		if t >= long: return true
		t = minf(long, t + maxf(r, 0.2))
	return true

func path(from: Vector3, to: Vector3) -> PackedVector2Array: return _grid.get_point_path(_open(v2(from)), _open(v2(to)))
func steps(from: Vector3, to: Vector3) -> float:
	if straight(v2(from), v2(to)): return from.distance_to(to)
	var p := path(from, to)
	if p.is_empty(): return INF
	var out := 0.0
	for i in range(1, p.size()): out += p[i].distance_to(p[i - 1])
	return out
## Дойдёт ли туда враг вообще.
func reaches(from: Vector3, to: Vector3) -> bool: return not path(from, to).is_empty()

func toward(from: Vector3, to: Vector3, _size := BODY, _side := 1.0) -> Vector3:
	var a := v2(from)
	if straight(a, v2(to)): return to
	var p := path(from, to)
	if p.size() < 2: return to
	# самая дальняя точка пути, до которой видно по прямой
	for i in range(mini(p.size() - 1, 18), 1, -1): if straight(a, p[i]): return v3(p[i])
	return v3(p[1])

func block_way(id: Variant, a: Vector3, b: Vector3, thick := 0.6) -> void:
	_guests[id] = [v2(a), v2(b), thick]
	_refresh(v2(a), v2(b), thick)

func free_way(id: Variant) -> void:
	if not _guests.has(id): return
	var g: Array = _guests[id]
	_guests.erase(id)
	_refresh(g[0], g[1], g[2])

func _refresh(a: Vector2, b: Vector2, thick: float) -> void:
	var box := Rect2(a, Vector2.ZERO).expand(b).grow(thick + 1.5)
	var from := Vector2i(((box.position - _box.position) / CELL).floor()).clamp(Vector2i.ZERO, _grid.region.size)
	var to := Vector2i(((box.end - _box.position) / CELL).ceil()).clamp(Vector2i.ZERO, _grid.region.size)
	for y in range(from.y, to.y):
		for x in range(from.x, to.x):
			var p := _grid.get_point_position(Vector2i(x, y))
			var shut := _room[y * _wide + x] < BODY + 0.05
			for g: Array in _guests.values(): shut = shut or _to_line(p, g[0], g[1]) < g[2] * 0.5 + BODY
			_grid.set_point_solid(Vector2i(x, y), shut)

func ahead(at: Vector3, run: Vector3, t: float) -> Vector3:
	var out := at
	for i in 6:
		var p := out + run * t / 6.0
		if space(p) < BODY: break
		out = p
	return out

func danger(me: Vector3, vel: Vector3) -> float:
	var sum := 0.0
	for t in traps: sum += t.danger(me, vel)
	if _hot.is_empty(): return sum
	var now_ := heat(me)
	if now_ > 3.5: return sum
	if now_ < 0.0:
		# уже внутри: туда, где край ближе
		return sum + clampf(3.0 + (now_ - heat(me + vel * 0.3)) * 3.0, 0.0, 6.0)
	var worst := 0.0
	for k: float in [0.15, 0.35, 0.6]:
		var h := heat(me + vel * k)
		if h < 0.3: worst = maxf(worst, (7.0 - 5.0 * k) * clampf(1.0 - h / 0.3, 0.25, 1.0))
	return sum + worst

func well(me: Vector3) -> Vector3:
	var out := Vector3.INF
	for t in traps: if t is ManaSpring and t.global_position.distance_to(me) < out.distance_to(me): out = t.global_position
	return out

func restart() -> void:
	for id: Variant in _guests.keys(): free_way(id)
	for t in traps: t.restart()

## Места для n врагов: сначала готовые точки арены, потом свободные вокруг главной, сперва просторно, не хватило, так плотнее.
func places(n: int) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for s in spots: if out.size() < n: out.append(s)
	for apart: float in [2.4, 1.9, 1.5, 1.2]:
		for ring in range(1, 18):
			for i in 6 * ring:
				if out.size() >= n: return out
				var a := TAU * i / (6.0 * ring)
				var p := foe_at + Vector3(sin(a), 0, -cos(a)) * 0.9 * ring
				# только на своей половине, то есть ближе к главному врагу, чем к герою, и не в ловушке
				if p.distance_to(hero_at) < maxf(6.0, p.distance_to(foe_at)) or not fits(p) or _dear(v2(p)) > 1.0: continue
				if out.all(func(q: Vector3) -> bool: return q.distance_to(p) > apart): out.append(p)
	while out.size() < n: out.append(foe_at)
	return out

## Можно ли поставить сюда бойца: не в стене, не в яме, не в лаве.
func fits(p: Vector3) -> bool: return space(p) > BODY + 0.05 and heat(p) > 0.2

## Струя огнемёта и искры разбиваются о стены.
func _particle_walls() -> void:
	for q: Array in solids:
		if q[0] == "форма": continue                                      # у таких свои коробки
		var b := GPUParticlesCollisionBox3D.new()
		if q[0] == "круг": b.size = Vector3(q[2] * 1.75, 5.0, q[2] * 1.75)
		else: b.size = Vector3(q[2].x * 2.0, 5.0, q[2].y * 2.0); b.rotation.y = -q[3]
		b.position = v3(q[1], 2.5)
		add_child(b)
	var floor_box := GPUParticlesCollisionBox3D.new()
	floor_box.size = Vector3(_box.size.x, 1.0, _box.size.y)
	floor_box.position = v3(_box.get_center(), -0.5)
	add_child(floor_box)
