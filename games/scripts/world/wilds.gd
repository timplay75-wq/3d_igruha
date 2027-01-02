class_name Wilds
extends RefCounted
## Большая зелёная зона за южными воротами деревни: луг, рощи, пруд, развалины. От ворот тропа ведёт к развилке:
## левая к аванпосту (Fort), правая на поляну, куда потом придёт орда гоблинов.
## Травы и деревьев тут тысячи, поэтому каждое растение рисуется один раз (заготовка), а на карту ставятся копии.

const GATE := Vector2(207.2, -29.0)    ## южные ворота деревни
const FORK := Vector2(238.0, -11.0)    ## развилка
const FORT := Vector2(322.0, -78.0)    ## начало координат аванпоста
const CAMP := FORT + Vector2(0.2, 17.6)   ## у костра перед его воротами, здесь герой начинает заново
const CAMP_FIRE := FORT + Vector2(-2.7, 18.3)
const GLADE := Vector2(352.0, 13.0)    ## поляна орды
const POND := Vector2(276.0, -76.0)
const RUINS := Vector2(281.0, 27.0)
const TRAILS: Array[Array] = [
	[Vector2(207.2, -28.0), Vector2(207.6, -23.0), Vector2(214.0, -17.0), Vector2(226.0, -12.6), FORK],
	[FORK, Vector2(250, -18), Vector2(263, -31), Vector2(280, -38), Vector2(298, -40), Vector2(313, -45), Vector2(320.5, -53), Vector2(322, -59), Vector2(322, -64)],
	[FORK, Vector2(252, -1), Vector2(268, 9), Vector2(288, 14.5), Vector2(310, 11), Vector2(330, 15.5), GLADE],
]
const BOX := Rect2(176, -142, 236, 204)   ## где рисуем землю
const DONE := Rect2(90, -73, 148, 56)     ## здесь землю уже положила дорога
const STEP := 1.3
const FINE := 0.65
const CHUNK := 30.0                    ## копии рисуются кусками такого размера
const FORT_BOX := Rect2(310.5, -104, 23, 46)

var map: OpenWorld
var kit: MapKit
var zone := PackedVector2Array()       ## где ходят
var pond := PackedVector2Array()
var _protos := {}                      ## имя -> сетка
var _beds := {}                        ## [имя, кусок] -> места копий
static var _paths := {}                ## квадраты по 8 метров, рядом с которыми есть тропа

func _init(m: OpenWorld) -> void:
	map = m
	kit = m.kit
	zone = shape()
	pond = m.oval(POND, Vector2(9.5, 6.0), 20, 0.10)

## Край зоны. Деревня вдаётся в неё с запада, с ней зону соединяет только проём ворот.
static func shape() -> PackedVector2Array:
	var out := PackedVector2Array([Vector2(187, -27.6), Vector2(204.9, -27.6), Vector2(204.9, -29.6), Vector2(209.5, -29.6), Vector2(209.5, -27.6), Vector2(225.6, -27.6), Vector2(225.8, -42), Vector2(225.6, -57)])
	var turns: Array[Vector2] = [Vector2(226, -62), Vector2(232, -96), Vector2(252, -113), Vector2(300, -119), Vector2(350, -117), Vector2(379, -102), Vector2(388, -60), Vector2(384, -10), Vector2(387, 24), Vector2(366, 43), Vector2(310, 47), Vector2(262, 44), Vector2(222, 36), Vector2(196, 18), Vector2(186, -8)]
	for i in turns.size() - 1:
		var a := turns[i]
		var b := turns[i + 1]
		var n := ceili(a.distance_to(b) / 8.0)
		var side := (b - a).normalized().orthogonal()
		for k in n: out.append(a.lerp(b, float(k) / n) + side * (1.5 * sin((i * 7 + k) * 1.9) + 0.9 * sin((i * 5 + k) * 4.3)) * (0.0 if k == 0 else 1.0))
	out.append(turns[-1])
	return out

## Сколько метров до ближайшей тропы. Далеко от всех троп: INF, мерить незачем.
static func path_at(p: Vector2) -> float:
	if _paths.is_empty():
		for t: Array in TRAILS:
			for i in t.size() - 1:
				var box := Rect2(t[i], Vector2.ZERO).expand(t[i + 1]).grow(8.0)
				for x in range(floori(box.position.x / 8.0), floori(box.end.x / 8.0) + 1): for y in range(floori(box.position.y / 8.0), floori(box.end.y / 8.0) + 1): _paths[Vector2i(x, y)] = true
	if not _paths.has(Vector2i((p / 8.0).floor())): return INF
	var d := maxf(0.0, p.distance_to(GLADE) - 9.0)
	for t: Array in TRAILS: for i in t.size() - 1: d = minf(d, BuiltArena._to_line(p, t[i], t[i + 1]))
	return d

func in_pond(p: Vector2) -> bool: return p.distance_to(POND) < 11.0 and Geometry2D.is_point_in_polygon(p, pond)

func build() -> void:
	map.pits.append(pond)
	kit.look("garden")                                                  # камень и трава тут теплее, чем в пещере
	_signpost(FORK + Vector2(1.9, 0.4))
	_ruins()
	_glade()
	_woods()
	if not kit.on: kit.look("crypt"); return
	_ground()
	_water()
	_edges()
	_grass()
	_bed_down()
	kit.look("crypt")

# ------------------------------------------------------------ земля
func _height(p: Vector2, o: float) -> float:
	var n := kit._noise.get_noise_2d(p.x * 2.2, p.y * 2.2)
	if o <= 0.0: return -0.09 + 0.02 * n
	return -0.07 + 0.02 * n + (0.35 + 0.9 * kit._noise.get_noise_2d(p.x * 0.45 + 20.0, p.y * 0.45)) * minf(o * 0.35, 1.0) + maxf(0.0, o - 5.0) * 0.14 * smoothstep(44.0, 20.0, p.y)

## Сколько метров за край: внутри 0.
func _out(p: Vector2) -> float: return 0.0 if Geometry2D.is_point_in_polygon(p, zone) else BuiltArena._to_poly(p, zone)

func _ground() -> void:
	var wide := ceili(BOX.size.x / STEP) + 1
	var tall := ceili(BOX.size.y / STEP) + 1
	var bed: PackedVector2Array = Geometry2D.offset_polygon(pond, -0.9)[0]
	var at := PackedVector3Array()
	var tone := PackedColorArray()
	at.resize(wide * tall); tone.resize(at.size())
	for j in tall:
		for i in wide:
			var p := BOX.position + Vector2(i + kit.r(-0.3, 0.3), j + kit.r(-0.3, 0.3)) * STEP
			var k := j * wide + i
			if DONE.has_point(p) and DONE.grow(-3.0).has_point(p): at[k].y = INF; continue
			var o := _out(p)
			if o > 26.0: at[k].y = INF; continue
			var h := _height(p, o)
			if o <= 0.0 and Geometry2D.is_point_in_polygon(p, bed): h = -1.3
			at[k] = Vector3(p.x, h, p.y)
			tone[k] = map.art.colour(p, h, -1.0)
	for j in tall - 1:
		for i in wide - 1:
			var a := j * wide + i
			var q: Array[int] = [a, a + 1, a + wide + 1, a + wide]
			if is_inf(maxf(maxf(at[q[0]].y, at[q[1]].y), maxf(at[q[2]].y, at[q[3]].y))): continue
			for t: Array in ([[0, 1, 2], [0, 2, 3]] if (i + j) % 2 == 0 else [[1, 2, 3], [1, 3, 0]]):
				kit._tri(kit._at(at[a]), at[q[t[0]]], at[q[t[1]]], at[q[t[2]]], Vector3.UP, tone[q[t[0]]], tone[q[t[1]]], tone[q[t[2]]])
	_tread()

## Тропы мельче: на крупной сетке края вышли бы ступеньками. Лежат чуть выше луга.
func _tread() -> void:
	var at := {}
	var tone := {}
	for c: Vector2i in _paths:
		for x in 13:
			for y in 13:
				var id := Vector2i(c.x * 12 + x, c.y * 12 + y)             # 8 метров это 12 клеток
				if at.has(id): continue
				var p := Vector2(id) * 8.0 / 12.0
				if path_at(p) > 2.6 or DONE.grow(-3.0).has_point(p) or p.y < -27.0 and p.x < 226.0 or FORT_BOX.grow(-1.0).has_point(p) and p.y < -64.0: continue
				p += Vector2(kit.r(-0.18, 0.18), kit.r(-0.18, 0.18))
				at[id] = BuiltArena.v3(p, -0.055 + 0.02 * kit._noise.get_noise_2d(p.x * 2.2, p.y * 2.2))
				tone[id] = map.art.colour(p, 0.0, -1.0)
	for id: Vector2i in at:
		var q: Array[Vector2i] = [id, id + Vector2i(1, 0), id + Vector2i(1, 1), id + Vector2i(0, 1)]
		if not (at.has(q[1]) and at.has(q[2]) and at.has(q[3])): continue
		for t: Array in [[0, 1, 2], [0, 2, 3]]: kit._tri(kit._at(at[id]), at[q[t[0]]], at[q[t[1]]], at[q[t[2]]], Vector3.UP, tone[q[t[0]]], tone[q[t[1]]], tone[q[t[2]]])

func _water() -> void:
	map.art.pool(Geometry2D.offset_polygon(pond, 1.0)[0], -0.22, [], {speed = 0.15, across = 7.0, glow = 0.05, deep = Color(0.05, 0.20, 0.26), cover = 0.95})
	for i in pond.size():
		var a := pond[i]
		var b := pond[(i + 1) % pond.size()]
		for k in 3:
			var p := a.lerp(b, kit.rng.randf())
			kit.rock(BuiltArena.v3(p + (p - POND).normalized() * kit.r(0.1, 0.6), 0.0), kit.r(0.22, 0.5), map.art.pick(Land.CLIFF))

# ------------------------------------------------------------ копии
## Рисует заготовку в сторонке и отдаёт её сеткой с началом в нуле.
func _proto(id: String, draw: Callable) -> void:
	var k := MapKit.new()
	k.rng.seed = hash(id)
	k.arena = map
	k.grass = kit.grass
	map.kit = k
	var o := Vector3(5, 0, 5)
	draw.call(k, o)
	map.kit = kit
	var all := MapKit.Batch.new()
	for b: MapKit.Batch in k._batches.values():
		for v in b.v: all.v.append(v - o)
		all.n.append_array(b.n); all.c.append_array(b.c)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = all.v; arr[Mesh.ARRAY_NORMAL] = all.n; arr[Mesh.ARRAY_COLOR] = all.c
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_protos[id] = mesh

func _protos_all() -> void:
	var bloom: Array[String] = ["c96f8e", "e8e2c4"]
	for i in 3:
		_proto("tuft%d" % i, func(k: MapKit, o: Vector3) -> void: for q in 3: k.tuft(o + Vector3(k.r(-0.4, 0.4), 0, k.r(-0.4, 0.4)), k.r(0.9, 1.6)))
		_proto("tree%d" % i, func(_k: MapKit, o: Vector3) -> void: map._leafy(o, 1.0, true))
		_proto("bush%d" % i, func(_k: MapKit, o: Vector3) -> void: map._bush(o, 0.7, bloom))
		_proto("rock%d" % i, func(k: MapKit, o: Vector3) -> void: k.rock(o, 1.0, MapKit.tint(Land.CLIFF[i])))
	for i in 4: _proto("bloom%d" % i, func(k: MapKit, o: Vector3) -> void: for q in 3: map._spray(o + Vector3(k.r(-0.5, 0.5), 0, k.r(-0.5, 0.5)), k.r(0.7, 1.0), MapKit.tint(["e8e2c4", "e3c04a", "c96f8e", "8f86d6"][i])))

func _plant(id: String, p: Vector3, k: float, tone := 1.0) -> void:
	var key := [id, floori(p.x / CHUNK), floori(p.z / CHUNK)]
	if not _beds.has(key): _beds[key] = []
	var b := Basis(Vector3.UP, kit.r(0, TAU)).scaled(Vector3.ONE * k)
	(_beds[key] as Array).append([Transform3D(b, p), tone])

func _bed_down() -> void:
	for key: Array in _beds:
		var list: Array = _beds[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = _protos[key[0]]
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i][0])
			mm.set_instance_color(i, Color(list[i][1], list[i][1], list[i][1]))
		var m := MultiMeshInstance3D.new()
		m.multimesh = mm
		m.material_override = Fx.shared("wilds", func() -> ShaderMaterial: return Fx.mat(MapKit.SH_STONE))
		if (key[0] as String).begins_with("tuft") or (key[0] as String).begins_with("bloom"):
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			m.visibility_range_end = 75.0                                # от середины куска: дальше камера травы не видит
		map.add_child(m)
	_beds.clear()

# ------------------------------------------------------------ что растёт
func _grass() -> void:
	for i in 27000:
		var p := Vector2(kit.r(186, 389), kit.r(-122, 49))
		if not Geometry2D.is_point_in_polygon(p, zone) or FORT_BOX.has_point(p) and p.y < -63.5: continue
		if path_at(p) < 1.2 or Geometry2D.is_point_in_polygon(p, pond): continue
		var patchy := kit._noise.get_noise_2d(p.x * 1.1 + 15.0, p.y * 1.1)
		if i % 3 == 0 and patchy > 0.02: _plant("bloom%d" % (int(absf(kit._noise.get_noise_2d(p.x * 0.5, p.y * 0.5 + 90.0)) * 14.0) % 4), BuiltArena.v3(p, -0.07), kit.r(0.8, 1.2))
		else: _plant("tuft%d" % (i % 3), BuiltArena.v3(p, -0.09), kit.r(0.8, 1.35), kit.r(0.85, 1.15))

## Деревья и валуны внутри зоны стоят рощами, не ближе чем в четырёх метрах от троп. Места одинаковы с картинкой и без.
func _woods() -> void:
	if kit.on: _protos_all()
	var all: Array[Vector2] = []
	var rng := map.rng
	var inner: PackedVector2Array = Geometry2D.offset_polygon(zone, -3.0)[0]
	var free := func(p: Vector2, gap: float) -> bool:
		return Geometry2D.is_point_in_polygon(p, inner) and path_at(p) > 4.0 and not FORT_BOX.grow(7.0).has_point(p) and p.distance_to(GLADE) > 15.0 and p.distance_to(GATE) > 9.0 and p.distance_to(POND) > 13.0 and p.distance_to(RUINS) > 9.0 and all.all(func(q: Vector2) -> bool: return q.distance_to(p) > gap)
	for i in 30:
		var mid := Vector2(rng.randf_range(194, 384), rng.randf_range(-114, 42))
		for k in rng.randi_range(3, 6):
			var p := mid + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.0, 7.0)
			if not free.call(p, 3.6): continue
			all.append(p)
			map.solid_round(p, 0.5)
			if kit.on: _plant("tree%d" % (k % 3), BuiltArena.v3(p, -0.1), kit.r(1.15, 1.7), kit.r(0.85, 1.1))
	for i in 46:
		var p := Vector2(rng.randf_range(192, 384), rng.randf_range(-114, 42))
		if not free.call(p, 4.0): continue
		all.append(p)
		if i % 2 == 0: map.boulder(p, rng.randf_range(0.7, 1.3))
		elif kit.on: _plant("bush%d" % (i % 3), BuiltArena.v3(p, -0.05), kit.r(0.9, 1.4))

## Вдоль края камни и кусты, за ними лес. С южной стороны деревьев нет: они закрыли бы героя от камеры.
func _edges() -> void:
	for i in range(7, zone.size()):
		var a := zone[i]
		var b := zone[(i + 1) % zone.size()]
		var way := (b - a).normalized()
		var out := way.orthogonal()
		if Geometry2D.is_point_in_polygon((a + b) * 0.5 + out * 0.3, zone): out = -out
		var x := 0.0
		while x < a.distance_to(b):
			var near := out.y > 0.3
			var s := kit.r(0.3, 0.6) if near else kit.r(0.5, 1.15)
			var p := a + way * x + out * (s * 0.7 + kit.r(0.0, 0.4))
			if kit.rng.randf() < 0.3: _plant("bush%d" % (kit.rng.randi() % 3), BuiltArena.v3(p + out * 0.3, 0.0), kit.r(0.6, 0.9) if near else kit.r(0.9, 1.5))
			else: _plant("rock%d" % (kit.rng.randi() % 3), BuiltArena.v3(p, s * 0.25), s, kit.r(0.85, 1.1))
			x += s * kit.r(1.3, 2.2)
	for i in 2600:
		var p := Vector2(kit.r(BOX.position.x + 2.0, BOX.end.x - 2.0), kit.r(BOX.position.y + 2.0, BOX.end.y - 2.0))
		if DONE.grow(3.0).has_point(p) or Geometry2D.is_point_in_polygon(p, zone): continue
		var south := Geometry2D.is_point_in_polygon(p - Vector2(0, 14), zone) or Geometry2D.is_point_in_polygon(p - Vector2(0, 26), zone)
		var o := _out(p)
		if o < 2.6 or o > 24.0: continue
		if south: if i % 3 == 0: _plant("bush%d" % (i % 3), BuiltArena.v3(p, _height(p, o)), kit.r(0.6, 1.1))
		if south or o < 5.0: continue
		_plant("tree%d" % (i % 3), BuiltArena.v3(p, _height(p, o) - 0.25), kit.r(1.2, 2.0), kit.r(0.75, 1.05))

# ------------------------------------------------------------ приметные места
## Указатель на развилке: одна доска смотрит на аванпост, другая на поляну.
func _signpost(at: Vector2) -> void:
	map.solid_round(at, 0.22)
	map.covers.pop_back()
	if not kit.on: return
	map._log(BuiltArena.v3(at, -0.1), BuiltArena.v3(at, 2.0), 0.09, "4d3d2e", 7)
	for q: Array in [[Vector2(12, -7), 1.65, "8a6a48"], [Vector2(14, 10), 1.25, "7c5f40"]]:
		var turn := Basis(Vector3.UP, -(q[0] as Vector2).angle())
		var o := Transform3D(turn, BuiltArena.v3(at, q[1]))
		map._board(o, Vector3(0.50, 0, 0.11), Vector3(1.15, 0.26, 0.06), q[2])
		map._board(o, Vector3(1.10, 0, 0.11), Vector3(0.20, 0.20, 0.06), q[2], Basis(Vector3.BACK, PI * 0.25))

func _ruins() -> void:
	for i in 7:
		if i == 2: continue
		map.pillar(RUINS + Vector2.from_angle(TAU * i / 7.0 + 0.2) * 5.6, 0.55, [1.9, 0.9, 0.0, 1.5, 2.0, 0.7, 1.3][i])
	map.wall(RUINS + Vector2(-3.4, -7.6), RUINS + Vector2(1.2, -8.2), 1.2)
	map.wall(RUINS + Vector2(7.6, -2.6), RUINS + Vector2(7.9, 1.6), 0.9)

## Вытоптанная поляна со старым кострищем. Гоблинов тут пока нет.
func _glade() -> void:
	if not kit.on: return
	for i in 11: kit.rock(BuiltArena.v3(GLADE + Vector2.from_angle(TAU * i / 11.0) * 0.8, 0.03), kit.r(0.14, 0.22), MapKit.tint("4a4a4e"))
	kit.rock(BuiltArena.v3(GLADE, -0.05), 0.55, MapKit.tint("1c1815"), 0.25)
	for q: Array in [[Vector2(-2.2, 0.6), 75.0], [Vector2(1.6, 1.9), -35.0], [Vector2(1.2, -2.2), 20.0]]:
		var way := Vector2.from_angle(deg_to_rad(q[1])) * 0.9
		map._log(BuiltArena.v3(GLADE + q[0] - way, 0.17), BuiltArena.v3(GLADE + q[0] + way, 0.17), 0.2, "4b3829", 8)
	for q: Vector2 in [Vector2(-3.6, -2.4), Vector2(3.4, -0.6), Vector2(-1.0, 3.6), Vector2(5.2, 3.0)]: map._bones(GLADE + q)
	map._skull(GLADE + Vector2(2.6, -3.2), 30.0); map._skull(GLADE + Vector2(-4.4, 1.6), -50.0)
