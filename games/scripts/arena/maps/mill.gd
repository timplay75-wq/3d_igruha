extends BuiltArena
## Жернова: старая дробилка кристаллов. В глазу лежачего жернова бьёт источник маны, вокруг него в трёх пазах ездят пилы.
## К источнику идут через паз, через плиту с шипами или в обход, в широкие ворота с запада. На булыжнике у стен ловушек нет.

const RUST: Array[String] = ["5f3b28", "6b452d", "4c3327"]
const IRON := "33302f"
const WOOD := "4a3829"
const MILL := "6b6964"
const BED := 8.1                      ## радиус лежачего жернова

var _wheels: Array[Array] = []        ## [узел, радиан в секунду]: дробилка ещё работает, шестерни крутятся

func build() -> void:
	kit.look("ruin")
	kit.stones.assign(["55524d", "5c5852", "4f4c48", "625d55", "585550"].map(MapKit.tint))
	kit.moss = MapKit.tint("4f3a2a")     # вместо мха ржавая пыль
	kit.mossy = 0.13
	kit.dirt = MapKit.tint("29241f")
	kit.grass.assign(["46443a", "4f4a3a", "3c3b32"].map(MapKit.tint))
	kit.floor_kind = "cobble"
	kit.missing = 0.02; kit.cracked = 0.06; kit.tufts = 0.25; kit.trees = 7; kit.rubble = 0.9
	outline = cut_rect(Vector2.ZERO, Vector2(26, 26), 7.4)
	hero_at = Vector3(0, 0, 10.2)
	foe_at = Vector3(0, 0, -10.0)
	show_at = Vector3(-1.6, 0, 10.2)
	spots = [Vector3(0, 0, -10.0), Vector3(-3.2, 0, -10.6), Vector3(3.2, 0, -10.2), Vector3(-8.6, 0, -5.4), Vector3(8.8, 0, -4.6), Vector3(-1.6, 0, -8.4), Vector3(1.8, 0, -8.4), Vector3(-10.6, 0, -2.6), Vector3(10.8, 0, -1.8)]
	# юго-западный угол обвалился, в восточной стене ворота для вагонетки
	rim_wall(north_high, 0, 2)
	rim_wall(0.0, 2, 3)
	rim_wall(north_high, 3, 5)
	rim_wall(north_high, 6, 8)
	kit.masonry(Vector2(13.42, -5.6), Vector2(13.42, 0.4), 1.4)
	kit.masonry(Vector2(13.42, 2.9), Vector2(13.42, 5.6), 1.2)
	wall(Vector2(-5.9, 13.3), Vector2(-7.2, 12.0), 0.7)
	wall(Vector2(-12.2, 7.0), Vector2(-13.3, 5.9), 1.0)
	_bed()
	spring(Vector2.ZERO, 2.0)
	saw(Vector2(1.7, 6.3), Vector2(-6.1, 1.8), 5.2, 0.9)
	saw(Vector2(-6.1, -1.8), Vector2(1.7, -6.3), 4.8, 0.9)
	saw(Vector2(4.6, -4.7), Vector2(4.6, 4.7), 5.6, 0.9)
	spikes(Vector2(3.6, 6.25), Vector2(2.4, 2.4), 3.4, 1.8, 60)
	spikes(Vector2(3.6, -6.25), Vector2(2.4, 2.4), 3.4, 3.2, -60)
	# укрытия: четыре механизма, все разные
	_runner(Vector2(-5.0, 7.6), 22)
	_shaft(Vector2(7.2, 6.3))
	_winch(Vector2(-5.8, -7.8), -14)
	_pile(Vector2(6.45, -7.15))
	_cart(Vector2(11.9, 1.6), 5)
	solid_round(Vector2(-12.3, 2.2), 0.8)
	solid_round(Vector2(-10.1, -8.2), 0.7)
	for p: Vector2 in [Vector2(-11.9, -4.6), Vector2(7.4, -10.6), Vector2(12.2, 4.9), Vector2(-6.2, 12.2)]: brazier(p)
	kit.fire(Vector3(12.2, 0.5, -11.6))   # горн за стеной подсвечивает маховое колесо
	if kit.on: _dress()
	# за стенами стоят колесо, руда, шестерня, жёрнов и брёвна: камни и деревья мимо них
	kit.off.assign([Vector3(10.8, 3.8, -10.8), Vector3(13.0, 2.0, -12.4), Vector3(19.0, 3.4, 2.3), Vector3(15.8, 1.6, 1.8), Vector3(-17.2, 2.4, -2.4), Vector3(6.6, 1.8, 15.8), Vector3(-16.3, 2.6, 4.6), Vector3(-11.4, 3.6, 11.0)])

func mood() -> Dictionary:
	return {sky = Color(0.26, 0.24, 0.225), ambient = Color(0.60, 0.60, 0.66), ambient_energy = 0.55, fog = Color(0.20, 0.18, 0.16), fog_density = 0.012, moon = Color(0.96, 0.95, 0.94), moon_energy = 1.15, moon_from = Vector2(-48, -32)}

func _process(dt: float) -> void:
	super(dt)
	for w in _wheels: (w[0] as Node3D).rotate_object_local(Vector3.UP, w[1] * dt)

# ================================================================ жернов в полу
## Лежачий жернов: косые борозды, глаз в железном кольце, снаружи ржавый обод.
func _bed() -> void:
	for s: float in [-1.0, 1.0]: kit.bare.append(rect(Vector2(3.6, 6.25 * s), Vector2(2.4, 2.4), 60 * s))
	if kit.on: _lands()
	kit.bare.append(ring_piece(Vector2.ZERO, 0.0, BED + 0.34, 0.0, TAU, 48))

func _lands() -> void:
	kit.plate(ring_piece(Vector2.ZERO, 0.0, 2.05, 0.0, TAU, 28), -0.03, MapKit.tint("3c4046"))
	const N := 10
	for i in N:
		var a := TAU * i / N
		var way := Vector2.from_angle(a)
		var side := -way.orthogonal()
		var slice := ring_piece(Vector2.ZERO, 2.36, BED, a, a + TAU / N, 5)
		for k in 6:
			# каждая гряда из двух-трёх камней
			var x := 0.0
			for far: float in [kit.r(3.6, 4.6), kit.r(5.6, 6.8), 9.0]:
				var from := side * (k * 0.86 + 0.04)
				var to := side * (k * 0.86 + 0.82)
				for q in Geometry2D.intersect_polygons(slice, PackedVector2Array([way * x + from, way * (far - 0.05) + from, way * (far - 0.05) + to, way * x + to])):
					for w in kit._cut(q): _land(w)
				x = far
	for i in 48:
		var a := TAU * i / 48
		kit.plate(ring_piece(Vector2.ZERO, BED + 0.05, BED + 0.32, a + 0.003, a + TAU / 48 - 0.003, 3), 0.015, _rust(), 0.02)
		if i % 2 == 0: kit.plate(ring_piece(Vector2.ZERO, 2.08, 2.32, a + 0.006, a + TAU / 24 - 0.006, 3), 0.01, MapKit.tint(IRON), 0.02)

func _land(q: PackedVector2Array) -> void:
	for part in (kit._crack(q) if kit.r(0, 1) < 0.1 else [q]):
		var c := PackedVector2Array()
		for p: Vector2 in part: if c.is_empty() or p.distance_to(c[-1]) > 0.07 and p.distance_to(c[0]) > 0.07: c.append(p)
		if c.size() > 2 and MapKit._area(c) > 0.06: kit.plate(c, kit.r(-0.012, 0.004), MapKit.tint(MILL).lerp(kit.moss, kit.r(0.0, 0.3)), 0.025, 0.12)

# ================================================================ детали
func _rust() -> Color: return MapKit.tint(kit.pick(RUST))
static func _on(p: Vector2, turn := 0.0, y := 0.0) -> Transform3D: return Transform3D(Basis(Vector3.UP, -deg_to_rad(turn)), v3(p, y))

## Брус от точки до точки: балка, рельс, спица.
func _beam(a: Vector3, b: Vector3, size: Vector2, color: Variant = null) -> void:
	var way := (b - a).normalized()
	var up := Vector3.UP if absf(way.y) < 0.95 else Vector3.BACK
	kit.stone(Transform3D(Basis.looking_at(way, up), (a + b) * 0.5), Vector3(size.x, size.y, a.distance_to(b)), color if color != null else MapKit.tint(WOOD), 0.025, 0.0)

## Шестерня: ось вдоль Y, at это середина нижней грани.
func _gear(at: Transform3D, r: float, high: float, n: int) -> void:
	var c := _rust()
	for i in n:
		var spin := Basis(Vector3.UP, TAU * i / n)
		kit.stone(at * Transform3D(spin, spin * Vector3(r * 0.78, high * 0.5, 0)), Vector3(r * 0.22, high, TAU * r * 0.90 / n), c, 0.02, 0.0)
		kit.stone(at * Transform3D(spin, spin * Vector3(r * 0.95, high * 0.5, 0)), Vector3(r * 0.24, high * 0.8, PI * r * 0.92 / n), c, 0.03, 0.0)
	for i in 3:
		var spin := Basis(Vector3.UP, PI * i / 3 + 0.2)
		kit.stone(at * Transform3D(spin, Vector3.UP * high * 0.45), Vector3(r * 1.42, high * 0.6, r * 0.15), c, 0.02, 0.0)
	kit.drum(at, r * 0.26, r * 0.22, high * 1.35, MapKit.tint(IRON), 10)

## Крутящаяся деталь живёт отдельной сеткой. draw рисует её вокруг переданной точки, ось вдоль Y.
func _turning(at: Transform3D, speed: float, draw: Callable) -> void:
	var was := kit._batches
	var mid := Vector3(5, 0, 5)       # вся деталь в одном куске сетки
	kit._batches = {}
	draw.call(Transform3D(Basis.IDENTITY, mid))
	var hub := Node3D.new()
	hub.transform = at
	for b: MapKit.Batch in kit._batches.values():
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = b.v; arr[Mesh.ARRAY_NORMAL] = b.n; arr[Mesh.ARRAY_COLOR] = b.c
		var m := MeshInstance3D.new()
		m.mesh = ArrayMesh.new()
		(m.mesh as ArrayMesh).add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.roughness = 0.85
		m.material_override = mat
		m.position = -mid
		hub.add_child(m)
	kit._batches = was
	add_child(hub)
	_wheels.append([hub, speed])

## Жёрнов: ось вдоль Y, at это середина нижней грани. Сверху борозды и глаз.
func _millstone(at: Transform3D, r: float, high: float) -> void:
	kit.drum(at, r, r * 0.985, high, MapKit.tint(MILL), 22)
	kit.drum(at * Transform3D(Basis.IDENTITY, Vector3.UP * high * 0.55), r + 0.025, r + 0.02, high * 0.2, _rust(), 22)
	for i in 9:
		var spin := Basis(Vector3.UP, TAU * i / 9)
		kit.stone(at * Transform3D(spin * Basis(Vector3.UP, 0.35), spin * Vector3(r * 0.60, high + 0.002, 0)), Vector3(r * 0.66, 0.02, 0.05), MapKit.tint("4e473c"), 0.004, 0.0)
	kit.drum(at * Transform3D(Basis.IDENTITY, Vector3.UP * high), r * 0.17, r * 0.17, 0.015, MapKit.tint("17130f"), 10)

## Старый диск от пилы: ось вдоль Y.
func _blade(at: Transform3D, r: float) -> void:
	var c := MapKit.tint("5b5854").lerp(_rust(), 0.45)
	kit.drum(at * Transform3D(Basis.IDENTITY, Vector3.DOWN * 0.03), r * 0.86, r * 0.86, 0.06, c, 14)
	for i in 14:
		var spin := Basis(Vector3.UP, TAU * i / 14)
		kit.stone(at * Transform3D(spin * Basis(Vector3.UP, 0.75), spin * Vector3(r * 0.84, 0, 0)), Vector3(r * 0.24, 0.05, r * 0.24), c, 0.01, 0.0)
	kit.drum(at * Transform3D(Basis.IDENTITY, Vector3.UP * 0.02), r * 0.2, r * 0.18, 0.05, MapKit.tint(IRON), 8)

## Цепь от точки до точки, в середине провисает.
func _chain(a: Vector3, b: Vector3, sag := 0.3) -> void:
	var n := ceili(a.distance_to(b) * 1.1 / 0.17)
	var was := a
	for i in n:
		var t := float(i + 1) / n
		var p := a.lerp(b, t) + Vector3.DOWN * sag * 4.0 * t * (1.0 - t)
		var way := (p - was).normalized()
		kit.stone(Transform3D(Basis.looking_at(way, Vector3.UP if absf(way.y) < 0.95 else Vector3.BACK) * Basis(Vector3.BACK, PI * 0.5 * (i % 2) + 0.4), (was + p) * 0.5), Vector3(0.12, 0.045, was.distance_to(p) * 1.15), MapKit.tint(IRON).lerp(_rust(), 0.5), 0.015, 0.0)
		was = p

## Куча щебня: плоские глыбы, сверху мелочь.
func _heap(at: Vector3, r: float, high: float, more := 40) -> void:
	var c := kit.dirt.lerp(kit.stones[0], 0.35)
	kit.rock(at, r * 0.72, c, high / r * 1.2)
	for i in 6:
		var a := TAU * i / 6 + kit.r(-0.4, 0.4)
		kit.rock(at + Vector3(sin(a), 0, cos(a)) * r * kit.r(0.5, 0.7), r * kit.r(0.32, 0.48), c, high / r * 1.1)
	for i in more:
		var k := pow(kit.r(0.0, 1.0), 0.7) * 1.25
		var a := kit.r(0, TAU)
		var s := kit.r(0.07, 0.2) * (1.0 + 0.8 * k)
		kit.rock(at + Vector3(sin(a) * r * k, high * maxf(0.0, 0.85 - k * 0.8), cos(a) * r * k), s)

## Рельсы на шпалах.
func _rails(a: Vector2, b: Vector2) -> void:
	var way := (b - a).normalized()
	var side := way.orthogonal() * 0.42
	for i in int(a.distance_to(b) / 0.66):
		var p := a + way * (0.3 + i * 0.66)
		kit.stone(Transform3D(Basis(Vector3.UP, -way.angle() + kit.r(-0.06, 0.06)), v3(p, 0.01)), Vector3(0.22, 0.07, 1.35), MapKit.tint(WOOD), 0.02)
	for s: float in [-1.0, 1.0]: _beam(v3(a + side * s, 0.06), v3(b + side * s, 0.06), Vector2(0.08, 0.07), MapKit.tint(IRON).lerp(_rust(), 0.3))

func _barrel(at: Vector3, k := 1.0) -> void:
	var c := kit._vary(MapKit.tint(WOOD), 0.15)
	for i in 2: kit.drum(Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.42 * k * i), (0.28 + 0.05 * i) * k, (0.33 - 0.05 * i) * k, 0.42 * k, c, 9)
	for y: float in [0.12, 0.66]: kit.drum(Transform3D(Basis.IDENTITY, at + Vector3.UP * y * k), 0.335 * k, 0.335 * k, 0.06 * k, MapKit.tint(IRON), 9)

# ================================================================ механизмы
## Стоячий жёрнов на деревянной раме.
func _runner(at: Vector2, turn: float) -> void:
	solid_box(at, Vector2(2.2, 0.95), turn)
	if not kit.on: return
	var t := _on(at, turn)
	_millstone(t * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.95, -0.26)), 1.0, 0.52)
	_beam(t * Vector3(0, 0.95, -0.62), t * Vector3(0, 0.95, 0.62), Vector2(0.2, 0.2))
	for s: float in [-1.0, 1.0]:
		_beam(t * Vector3(-1.15, 0.09, s * 0.46), t * Vector3(1.15, 0.09, s * 0.46), Vector2(0.18, 0.18))
		_beam(t * Vector3(-0.62, 0.1, s * 0.5), t * Vector3(0.0, 1.12, s * 0.5), Vector2(0.13, 0.13))
		_beam(t * Vector3(0.62, 0.1, s * 0.5), t * Vector3(0.0, 1.12, s * 0.5), Vector2(0.13, 0.13))

## Вал с двумя шестернями.
func _shaft(at: Vector2) -> void:
	solid_round(at, 1.05)
	if not kit.on: return
	var t := _on(at, 10)
	kit.drum(t, 0.62, 0.55, 0.42, null, 8)
	_turning(t, 0.35, func(o: Transform3D) -> void:
		_gear(o * Transform3D(Basis.IDENTITY, Vector3.UP * 0.42), 1.12, 0.2, 12)
		kit.drum(o, 0.16, 0.15, 1.75, MapKit.tint(WOOD), 8)
		_gear(o * Transform3D(Basis(Vector3.UP, 0.3), Vector3.UP * 1.12), 0.62, 0.18, 8)
		kit.drum(o * Transform3D(Basis.IDENTITY, Vector3.UP * 1.7), 0.21, 0.19, 0.12, MapKit.tint(IRON), 8))

## Лебёдка: барабан с цепью между двух стоек.
func _winch(at: Vector2, turn: float) -> void:
	solid_box(at, Vector2(2.2, 1.0), turn)
	if not kit.on: return
	var t := _on(at, turn)
	for s: float in [-1.0, 1.0]:
		_beam(t * Vector3(s * 0.92, 0.08, -0.6), t * Vector3(s * 0.92, 0.08, 0.6), Vector2(0.2, 0.18))
		_beam(t * Vector3(s * 0.92, 0.1, -0.5), t * Vector3(s * 0.92, 1.3, 0.0), Vector2(0.15, 0.15))
		_beam(t * Vector3(s * 0.92, 0.1, 0.5), t * Vector3(s * 0.92, 1.3, 0.0), Vector2(0.15, 0.15))
	var lie := t * Transform3D(Basis(Vector3.BACK, -PI * 0.5), Vector3(-0.8, 0.92, 0))
	kit.drum(lie, 0.36, 0.36, 1.6, MapKit.tint(WOOD), 10)
	for i in 7: kit.drum(lie * Transform3D(Basis.IDENTITY, Vector3.UP * (0.30 + i * 0.145)), 0.46, 0.46, 0.11, _rust(), 10)
	_gear(lie * Transform3D(Basis.IDENTITY, Vector3.UP * 1.72), 0.52, 0.12, 8)
	_chain(t * Vector3(0.1, 0.62, 0.42), t * Vector3(0.35, 0.05, 1.5), 0.12)

## Стопка жерновов.
func _pile(at: Vector2) -> void:
	solid_round(at, 1.02)
	if not kit.on: return
	_millstone(_on(at, 0), 1.02, 0.44)
	_millstone(_on(at + Vector2(0.08, -0.05), 40, 0.45), 0.95, 0.40)
	_millstone(_on(at + Vector2(-0.10, 0.04), 75, 0.86), 0.97, 0.42)

## Вагонетка с кристаллами: через неё стреляют, но не ходят.
func _cart(at: Vector2, turn: float) -> void:
	var way := Vector2.from_angle(deg_to_rad(turn))
	lows.append([at - way * 0.85, at + way * 0.85, 1.1])
	_shape(_low_body, Vector3(1.9, TALL, 1.1), at, deg_to_rad(turn))
	if not kit.on: return
	var t := _on(at, turn)
	for s: float in [-1.0, 1.0]:
		_beam(t * Vector3(-0.86, 0.62, s * 0.5), t * Vector3(0.86, 0.62, s * 0.5), Vector2(0.09, 0.6), _rust())
		_beam(t * Vector3(s * 0.86, 0.62, -0.46), t * Vector3(s * 0.86, 0.62, 0.46), Vector2(0.09, 0.6), _rust())
		for x: float in [-0.5, 0.5]: kit.drum(t * Transform3D(Basis(Vector3.RIGHT, PI * 0.5 * s), Vector3(x, 0.24, s * 0.42)), 0.24, 0.22, 0.12, MapKit.tint(IRON), 10)
	kit.stone(t * Transform3D(Basis.IDENTITY, Vector3(0, 0.66, 0)), Vector3(1.66, 0.2, 0.94), kit.dirt, 0.02)
	for i in 16: kit.rock(t * Vector3(kit.r(-0.7, 0.7), 0.82 + kit.r(0, 0.1), kit.r(-0.34, 0.34)), kit.r(0.1, 0.2))
	kit.crystal(t * Vector3(0.2, 0.78, 0.05), 0.55, Color(0.25, 0.6, 1.0), 0.7)
	kit.crystal(t * Vector3(-0.42, 0.78, -0.08), 0.4)

# ================================================================ украшения у стен
func _dress() -> void:
	# северная стена: зубчатая передача в деревянной раме, справа крюк на балке
	var face := Basis(Vector3.RIGHT, PI * 0.5)
	for q: Array in [[Vector3(-2.6, 1.35, -13.0), 0.0, 1.95, 16, 0.25], [Vector3(0.38, 1.98, -13.0), -0.12, 1.15, 9, -0.444], [Vector3(2.08, 1.35, -13.0), -0.2, 0.72, 6, 0.667]]:
		_turning(Transform3D(face * Basis(Vector3.UP, q[1]), q[0]), q[4], func(o: Transform3D) -> void: _gear(o, q[2], 0.24, q[3]))
	for x: float in [-5.0, -0.72, 3.4]: _beam(Vector3(x, 0, -12.92), Vector3(x, 3.5, -12.92), Vector2(0.3, 0.26))
	_beam(Vector3(-5.4, 3.42, -12.92), Vector3(3.8, 3.42, -12.92), Vector2(0.3, 0.3))
	_beam(Vector3(4.7, 3.2, -13.4), Vector3(4.7, 3.45, -11.6), Vector2(0.22, 0.22))
	_chain(Vector3(4.7, 3.3, -11.75), Vector3(4.7, 2.2, -11.75), 0.0)
	_chain(Vector3(3.4, 3.2, -12.75), Vector3(4.7, 3.3, -12.6), 0.35)
	# за северо-восточной стеной огромное маховое колесо
	var tilt := Basis(Vector3.UP, -PI * 0.25)
	_turning(Transform3D(tilt * face, Vector3(10.6, 1.9, -10.6)), 0.12, func(o: Transform3D) -> void: _gear(o, 3.1, 0.4, 24))
	for s: float in [-1.0, 1.0]: _beam(Vector3(10.4, 0, -10.4) + tilt * Vector3(s * 1.9, 0, 0.7), Vector3(10.4, 2.3, -10.4) + tilt * Vector3(0, 0, 0.5), Vector2(0.3, 0.3))
	# рельсы от источника руды до жернова
	_rails(Vector2(BED + 0.5, 1.15), Vector2(17.5, 2.1))
	for z: float in [0.55, 2.75]: _beam(Vector3(13.35, 0, z), Vector3(13.35, 2.2, z), Vector2(0.3, 0.3))
	_beam(Vector3(13.35, 2.25, 0.2), Vector3(13.35, 2.25, 3.1), Vector2(0.34, 0.28))
	_heap(Vector3(19.0, 0, 2.3), 2.2, 1.2, 30)
	kit.crystal(Vector3(18.4, 0.8, 2.6), 1.0)
	# обвал: щебень, балки, обломки жернова и шестерни
	_heap(Vector3(-11.0, -0.1, 11.0), 2.6, 1.1, 60)
	_millstone(Transform3D(Basis(Vector3(1, 0, 0.4).normalized(), 0.5), Vector3(-10.1, 0.35, 10.9)), 0.95, 0.4)
	_gear(Transform3D(Basis(Vector3(0.3, 0, -1).normalized(), 0.45), Vector3(-12.3, 0.45, 9.3)), 1.0, 0.18, 11)
	_beam(Vector3(-8.7, -0.1, 11.2), Vector3(-10.4, 1.5, 13.0), Vector2(0.26, 0.26))
	_beam(Vector3(-12.6, -0.1, 7.9), Vector3(-14.2, 1.2, 10.2), Vector2(0.26, 0.26))
	# бочки и старые диски пил
	for q: Vector3 in [Vector3(-9.9, 1.0, -8.65), Vector3(-10.5, 1.1, -8.0), Vector3(-9.8, 0.9, -7.9)]: _barrel(Vector3(q.x, 0, q.z), q.y)
	_blade(Transform3D(Basis(Vector3.BACK, -1.15) * Basis(Vector3.UP, 0.2), Vector3(-12.72, 0.78, 1.5)), 0.85)
	_blade(Transform3D(Basis(Vector3.BACK, -1.05), Vector3(-12.55, 0.74, 2.7)), 0.8)
	_blade(Transform3D(Basis(Vector3(0.4, 0, 1).normalized(), 0.12), Vector3(-11.75, 0.06, 2.2)), 0.7)
	for x: float in [-4.4, -8.6]: _chain(Vector3(-13.0, 1.2, x), Vector3(-13.0, 1.25, x + 1.9), 0.45)
	# за стенами: сломанная шестерня, брёвна, старый жёрнов
	_gear(Transform3D(Basis(Vector3(1, 0, 0.3).normalized(), 0.25), Vector3(-17.2, 0.1, -2.4)), 1.7, 0.25, 14)
	_millstone(Transform3D(Basis(Vector3(1, 0, -0.5).normalized(), 0.3), Vector3(6.6, -0.15, 15.8)), 1.1, 0.4)
	for i in 5: _beam(Vector3(-17.8, 0.16 + 0.3 * float(i > 2), 4.0 + i * 0.34 - float(i > 2) * 0.85), Vector3(-14.9, 0.16 + 0.3 * float(i > 2), 4.2 + i * 0.34 - float(i > 2) * 0.85), Vector2(0.3, 0.3))
