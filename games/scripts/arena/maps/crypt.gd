extends BuiltArena
## Склеп: свод обвалился, и сверху видно всё. Зал с двумя гробницами, вокруг тесные ходы, по бокам крылья с нишами.
## Бой это прятки: враг то появляется, то пропадает за углом. Через решётку стреляют, через камень нет.
## Шипы стоят в двух проёмах зала из четырёх, рядом всегда есть ход без них.

const HIGH := 1.42                    ## внутренние стены: бойца за ними видно
const NORTH: Array[Vector3] = [Vector3(-7.0, 6.0, 2.2), Vector3(-2.0, 2.4, 1.4), Vector3(1.8, 2.4, 1.4), Vector3(7.0, 2.9, 1.4)]   ## ниши: где вдоль стены, ширина, глубина
const EAST: Array[Vector3] = [Vector3(-4.2, 2.9, 1.4), Vector3(0.0, 2.4, 1.4), Vector3(4.2, 2.9, 1.4)]
const SOUTH: Array[Vector3] = [Vector3(7.0, 6.0, 2.2), Vector3(0.0, 2.6, 0.0), Vector3(-7.0, 2.9, 1.4)]

var _wicks: Array[Vector3] = []       ## где горят свечи

## MapKit.plate теряет верх у плиты, где фаска не влезает: узкая, с коротким краем или иглой. Такие кладём без фаски.
class Tidy extends MapKit:
	func plate(shape: PackedVector2Array, y := 0.0, color: Variant = null, bevel := 0.03, deep := 0.16) -> void:
		if Geometry2D.offset_polygon(shape, -bevel * 1.2).size() != 1: bevel = 0.0
		for i in shape.size():
			var way := shape[i] - shape[i - 1]
			if way.length() < bevel * 4.0 or absf(way.angle_to(shape[(i + 1) % shape.size()] - shape[i])) > 2.5: bevel = 0.0
		super(shape, y, color, bevel, deep)

func _init() -> void: kit = Tidy.new()

func mood() -> Dictionary:
	return {sky = Color(0.03, 0.045, 0.05), ambient = Color(0.47, 0.59, 0.68), ambient_energy = 0.5, fog = Color(0.07, 0.11, 0.12), fog_density = 0.012,
		moon = Color(0.74, 0.90, 0.96), moon_energy = 1.1, moon_from = Vector2(-56, 34)}

func build() -> void:
	kit.look("crypt")
	kit.slab = 1.5; kit.cracked = 0.3; kit.missing = 0.02; kit.tufts = 0.05; kit.rubble = 0.7; kit.around = "none"
	var west := EAST.duplicate()
	west.reverse()
	outline = _side(Vector2(-11.2, -8.2), Vector2(11.2, -8.2), NORTH) + _side(Vector2(12.6, -6.8), Vector2(12.6, 6.8), EAST)
	outline += _side(Vector2(11.2, 8.2), Vector2(-11.2, 8.2), SOUTH) + _side(Vector2(-12.6, 6.8), Vector2(-12.6, -6.8), west)
	hero_at = Vector3(0, 0, 6.6)
	foe_at = Vector3(0, 0, -6.6)
	show_at = Vector3.ZERO
	spots = [foe_at, Vector3(-7.3, 0, -5.4), Vector3(7.3, 0, -5.0), Vector3(-3.4, 0, -6.6), Vector3(3.4, 0, -6.6), Vector3(-11.0, 0, -4.0), Vector3(11.0, 0, -4.6), Vector3(-0.4, 0, -2.8), Vector3(9.6, 0, -6.6), Vector3(-10.4, 0, -6.4)]
	_shell()
	# всё внутри поворотом на пол-оборота одинаково для героя и врага
	for s: float in [1.0, -1.0]:
		_post(Vector2(-5.4, -4.6) * s, 1.25, 1.72); _post(Vector2(5.4, -4.6) * s, 1.25, 1.72)
		_wall(Vector2(-4.8, -4.6) * s, Vector2(-2.2, -4.6) * s, false)
		_bars(Vector2(-2.2, -4.6) * s, Vector2(1.6, -4.6) * s)
		_wall(Vector2(-5.4, 4.0) * s, Vector2(-5.4, 1.4) * s, false)
		_bars(Vector2(-5.4, 1.4) * s, Vector2(-5.4, -0.8) * s)
		_bars(Vector2(-9.2, 5.0) * s, Vector2(-9.2, 3.2) * s)
		_wall(Vector2(-9.2, 3.2) * s, Vector2(-9.2, 0.6) * s)
		_bars(Vector2(-9.2, -2.2) * s, Vector2(-9.2, -5.0) * s)
	spikes(Vector2(-5.4, -2.4), Vector2(2.1, 2.7), 4.6, 1.8)
	spikes(Vector2(5.4, 2.4), Vector2(2.1, 2.7), 4.6, 4.1)
	_tomb(Vector2(-2.8, 0.5), 90.0, "knight")
	_tomb(Vector2(2.8, -0.5), 90.0, "open")
	_tomb(Vector2(7.0, -8.95), 0.0, "cross")
	_tomb(Vector2(-7.0, 8.95), 0.0, "cross")
	_tomb(Vector2(-13.35, -4.2), 90.0, "cross")
	_tomb(Vector2(-13.35, 4.2), 90.0, "knight")
	_tomb(Vector2(13.35, -4.2), 90.0, "open")
	_tomb(Vector2(13.35, 4.2), 90.0, "cross")
	for s: float in [1.0, -1.0]: _fallen(Vector2(-8.35, -8.4) * s, Vector2(-5.7, -8.0) * s)
	_split(Vector2(-5.0, 3.0), Vector2(2.2, 1.6), 0.2); _split(Vector2(-1.6, 2.3), Vector2(-0.6, 0.6), 0.1)
	_split(Vector2(1.0, -8.2), Vector2(-0.6, -5.0), 0.16); _split(Vector2(12.4, 6.0), Vector2(8.4, 5.2), 0.18)
	_hall_floor()
	_decor()
	_yard()
	_flames()

# ------------------------------------------------------------ стены
## Сторона контура от a до b с нишами наружу.
func _side(a: Vector2, b: Vector2, holes: Array[Vector3]) -> PackedVector2Array:
	var way := (b - a).normalized()
	var out := way.orthogonal()
	var line := PackedVector2Array([a])
	for h in holes:
		var p := a + way * (absf(h.x - (a.x if way.x != 0.0 else a.y)) - h.y * 0.5)
		line.append(p)
		if h.z > 0.0: line.append_array([p + out * h.z, p + out * h.z + way * h.y])
		line.append(p + way * h.y)
	line.append(b)
	return line

## Наружная стена: на севере высокая, к камере сходит вниз. На юге в середине вместо неё лестница.
func _rim_high(p: Vector2) -> float: return 0.0 if p.distance_to(Vector2(0, 8.2)) < 0.1 else lerpf(2.7, 0.62, pow(clampf((p.y + 10.4) / 20.8, 0.0, 1.0), 0.65))

## Как rim_wall, но у ниш столкновение не торчит в проход: общая удлиняет каждый отрезок на 0,35 м в обе стороны.
func _shell() -> void:
	for i in outline.size():
		var a := outline[i]
		var b := outline[(i + 1) % outline.size()]
		var way := (b - a).normalized()
		var out := way.orthogonal() * 0.42
		var p := a - way * (0.0 if Geometry2D.is_point_in_polygon(a - way * 0.2 + out * 0.5, outline) else 0.35)
		var q := b + way * (0.0 if Geometry2D.is_point_in_polygon(b + way * 0.2 + out * 0.5, outline) else 0.35)
		_walled[i] = true
		_bar((p + q) * 0.5 + out, Vector2(p.distance_to(q) * 0.5, 0.42), way.angle(), false)
		if _rim_high((a + b) * 0.5) > 0.0: kit.masonry(a + out, b + out, _rim_high((a + b) * 0.5), 0.75)

## Ровная кладка с плитами поверху. post_a, post_b: столбы на концах.
func _wall(a: Vector2, b: Vector2, post_a := true, post_b := true) -> void:
	var way := (b - a).normalized()
	var long := a.distance_to(b)
	solid_box((a + b) * 0.5, Vector2(long, 0.75), rad_to_deg(way.angle()))
	kit.masonry(a, b, HIGH, 0.7, 0.0)
	if post_a: _post(a + way * 0.42)
	if post_b: _post(b - way * 0.42)
	if kit.on: _coping(a, way, long, HIGH, 0.9)

## Плиты поверх кладки. Кое-где их уже нет.
func _coping(a: Vector2, way: Vector2, long: float, y: float, wide: float) -> void:
	var x := 0.05
	while x < long - 0.3:
		var w := minf(kit.r(0.7, 1.15), long - x)
		var p := v3(a + way * (x + w * 0.5), y)
		x += w
		if kit.rng.randf() > 0.1: kit.stone(Transform3D(Basis(Vector3.UP, kit.r(-0.03, 0.03) - way.angle()), p), Vector3(w * 0.97, 0.15, wide), kit.tone(p, -0.05) * 1.12)

## Столб с плитой поверху.
func _post(at: Vector2, wide := 0.85, high := 1.6) -> void:
	_bar(at, Vector2.ONE * wide * 0.5, 0.0, false)
	_put(v3(at, 0.12), Vector3(wide + 0.16, 0.26, wide + 0.16))
	_put(v3(at, high * 0.5), Vector3(wide, high, wide))
	_put(v3(at, high + 0.04), Vector3(wide + 0.2, 0.18, wide + 0.2), kit.tone(v3(at, high), -0.05) * 1.15)

func _put(p: Vector3, size: Vector3, color: Variant = null, turn := 0.0) -> void: kit.stone(Transform3D(Basis(Vector3.UP, turn), p), size, color)

## Кованая решётка на низком цоколе: стрелять можно, пройти нельзя.
func _bars(a: Vector2, b: Vector2) -> void:
	lows.append([a, b, 0.45])
	_shape(_low_body, Vector3(a.distance_to(b), TALL, 0.45), (a + b) * 0.5, (b - a).angle())
	kit.masonry(a, b, 0.3, 0.45, 0.0)
	if not kit.on: return
	var way := (b - a).normalized()
	var iron := MapKit.tint("3a3f45")
	var n := roundi(a.distance_to(b) / 0.27)
	for i in range(1, n):
		var p := v3(a.lerp(b, float(i) / n), 0.4)
		var lean := Basis(v3(way), kit.r(-0.05, 0.05)) * Basis(v3(way.orthogonal()), kit.r(-0.04, 0.04))
		if kit.rng.randf() < 0.08: continue
		var high := 0.92 if i % 4 != 0 else 1.12
		kit.drum(Transform3D(lean, p), 0.03, 0.03, high, iron, 4)
		kit.drum(Transform3D(lean, p + lean.y * high), 0.055, 0.0, 0.17, iron * 1.5, 4)
	for y: float in [0.62, 1.2]: kit.stone(Transform3D(Basis(Vector3.UP, -way.angle()), v3((a + b) * 0.5, y)), Vector3(a.distance_to(b), 0.05, 0.06), iron, 0.005, 0.0)

# ------------------------------------------------------------ гробницы и мелочи
## Саркофаг вдоль x, если turn 0. lid: что на крышке, "open" значит сдвинута.
func _tomb(at: Vector2, turn: float, lid: String) -> void:
	solid_box(at, Vector2(2.4, 1.15), turn)
	if not kit.on: return
	var o := Transform3D(Basis(Vector3.UP, -deg_to_rad(turn)), v3(at))
	var pale := kit.tone(v3(at), -0.1).lerp(MapKit.tint("8d9088"), 0.5)
	var put := func(p: Vector3, size: Vector3, color: Color, bevel := 0.04) -> void: kit.stone(o * Transform3D(Basis.IDENTITY, p), size, color, bevel)
	put.call(Vector3(0, 0.1, 0), Vector3(2.5, 0.24, 1.26), pale * 0.6)
	put.call(Vector3(0, 0.6, 0), Vector3(2.16, 0.8, 0.94), pale * 0.72)
	for i in 4: for s: float in [-1.0, 1.0]: put.call(Vector3(-0.96 + 0.64 * i, 0.6, s * 0.47), Vector3(0.14, 0.76, 0.1), pale * 0.9, 0.02)
	if lid == "open":
		put.call(Vector3(0, 0.995, 0), Vector3(1.86, 0.03, 0.66), Color(0.004, 0.005, 0.007), 0.005)
		kit.stone(o * Transform3D(Basis(Vector3.UP, 0.16) * Basis(Vector3.RIGHT, 0.42), Vector3(0.12, 0.98, 0.56)), Vector3(2.4, 0.18, 1.12), pale, 0.07)
		_skull(o * Vector3(-0.6, 0.98, -0.12), 0.4)
		return
	put.call(Vector3(0, 1.08, 0), Vector3(2.4, 0.2, 1.14), pale * (1.0 if lid == "cross" else 0.7), 0.07)
	if lid == "cross":
		put.call(Vector3(0, 1.21, 0), Vector3(1.8, 0.12, 0.2), pale * 1.35, 0.03)
		put.call(Vector3(-0.4, 1.21, 0), Vector3(0.2, 0.12, 0.78), pale * 1.35, 0.03)
		return
	# каменный рыцарь: голова на подушке, плечи, плащ до ног, меч на груди
	var lie := func(p: Vector3, r0: float, r1: float, long: float) -> void: kit.drum(o * Transform3D(Basis(Vector3(0, 0.55, 0), Vector3.RIGHT, Vector3.BACK), p), r0, r1, long, pale * 1.3, 8)
	put.call(Vector3(-0.86, 1.22, 0), Vector3(0.4, 0.12, 0.56), pale * 0.9)
	kit.rock(o * Vector3(-0.84, 1.36, 0), 0.17, pale * 1.4, 0.8)
	lie.call(Vector3(-0.64, 1.2, 0), 0.34, 0.25, 0.6)
	lie.call(Vector3(-0.04, 1.2, 0), 0.25, 0.36, 1.0)
	for q: float in [-0.3, 0.3]: kit.stone(o * Transform3D(Basis(Vector3.UP, 0.6 * signf(q)), Vector3(-0.3, 1.33, q * 0.75)), Vector3(0.44, 0.13, 0.14), pale * 1.15)
	put.call(Vector3(0.14, 1.41, 0), Vector3(1.1, 0.06, 0.08), pale * 0.5, 0.01)
	put.call(Vector3(-0.3, 1.41, 0), Vector3(0.08, 0.07, 0.36), pale * 0.5, 0.01)

## Череп: светлый камень и две тёмные глазницы. yaw: куда смотрит, 0 к камере.
func _skull(p: Vector3, yaw := 0.0, k := 1.0) -> void:
	if not kit.on: return
	var b := Basis(Vector3.UP, yaw) * k
	var bone := MapKit.tint("a39a84") * kit.r(0.75, 1.05)
	kit.rock(p + b * Vector3(0, 0.13, 0), 0.15 * k, bone, 0.95)
	kit.stone(Transform3D(b, p + b * Vector3(0, 0.05, 0.07)), Vector3(0.13, 0.1, 0.13), bone, 0.02, 0.0)
	for s: float in [-1.0, 1.0]: kit.rock(p + b * Vector3(0.06 * s, 0.14, 0.12), 0.04 * k, Color(0.006, 0.006, 0.008), 1.0)

func _urn(p: Vector3, k := 1.0) -> void:
	if not kit.on: return
	var c := MapKit.tint(kit.pick(["7a5b49", "66625c", "86694c", "4f5f63"]))
	kit.drum(Transform3D(Basis.IDENTITY, p), 0.09 * k, 0.21 * k, 0.21 * k, c, 8)
	kit.drum(Transform3D(Basis.IDENTITY, p + Vector3.UP * 0.21 * k), 0.21 * k, 0.1 * k, 0.17 * k, c, 8)
	kit.drum(Transform3D(Basis.IDENTITY, p + Vector3.UP * 0.38 * k), 0.09 * k, 0.14 * k, 0.07 * k, c * 0.8, 8)

## Кучка свечей. Огоньки зажигает _flames(). light: лампа без теней.
func _candles(p: Vector3, n := 3, spread := 0.2, light := false) -> void:
	if not kit.on: return
	for i in n:
		var a := TAU * i / n + kit.r(-0.5, 0.5)
		var q := p + Vector3(sin(a), 0, cos(a)) * spread * kit.r(0.4, 1.0)
		var h := kit.r(0.1, 0.32)
		kit.drum(Transform3D(Basis.IDENTITY, q), 0.055, 0.045, h, MapKit.tint("a89c80"), 6)
		_wicks.append(q + Vector3.UP * (h + 0.06))
	if not light: return
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.62, 0.28)
	l.light_energy = 1.3
	l.omni_range = 3.6
	l.position = p + Vector3.UP * 0.7
	add_child(l)

func _flames() -> void:
	if _wicks.is_empty(): return
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0; cone.bottom_radius = 0.035; cone.height = 0.13; cone.radial_segments = 5; cone.rings = 0
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(3.2, 1.7, 0.6)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = cone
	mm.instance_count = _wicks.size()
	for i in _wicks.size(): mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, _wicks[i]))
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.material_override = m
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)

## Упавшая колонна от a до b: у a база, барабаны разошлись, дальний конец сколот. Поверх неё стреляют.
func _fallen(a: Vector2, b: Vector2, r := 0.4) -> void:
	var way := v3(b - a).normalized()
	lows.append([a + v2(way) * r, b - v2(way) * r, r * 2.0])
	_shape(_low_body, Vector3(a.distance_to(b), TALL, r * 2.0), (a + b) * 0.5, (b - a).angle())
	if not kit.on: return
	var c := kit.tone(v3(a), -0.1).lerp(MapKit.tint("83837d"), 0.6)
	var x := 0.3
	for w: float in [0.6, 0.56, 0.62, 0.42]:
		var lie := Basis(Quaternion(Vector3.UP, way.rotated(Vector3.UP, kit.r(-0.07, 0.07)))) * Basis(Vector3.UP, kit.r(0, TAU))
		kit.drum(Transform3D(lie, v3(a, r * 0.95) + way * x + Vector3(0, 0, kit.r(-0.06, 0.06))), r * 0.97, r * 0.94, w, c * kit.r(0.88, 1.08), 14, true, Vector3(0.5, 1, 0.4) if w < 0.5 else Vector3.UP)
		x += w + 0.05
	var turn := Basis(Vector3.UP, -(b - a).angle())
	kit.stone(Transform3D(turn, v3(a, r * 1.12) + way * 0.06), Vector3(0.2, r * 2.6, r * 2.6), c, 0.05)
	kit.drum(Transform3D(Basis(Quaternion(Vector3.UP, way)), v3(a, r * 1.05) + way * 0.16), r * 1.16, r * 1.02, 0.13, c * 1.05, 14)

## Остаток рёбер свода на устое: камни дугой к середине зала.
func _rib(at: Vector2) -> void:
	if not kit.on: return
	var way := -at.normalized()
	for i in 4:
		var a := 0.32 + 0.24 * i
		kit.stone(Transform3D(Basis(Vector3.UP, -way.angle()) * Basis(Vector3.BACK, PI * 0.5 - a), v3(at + way * (2.6 - 2.6 * cos(a)), 1.1 + 2.6 * sin(a))), Vector3(0.62, 0.34, 0.42), null, 0.05)

## Погребальная полка в стене: тёмный проём, косяки, череп или урна. o: у подножия стены, z к проходу.
func _shelf_grave(o: Transform3D, y: float) -> void:
	if not kit.on: return
	var c := kit.tone(o.origin + Vector3.UP * y, -0.1) * 1.15
	kit.stone(o * Transform3D(Basis.IDENTITY, Vector3(0, y + 0.22, 0.0)), Vector3(1.0, 0.44, 0.06), Color(0.005, 0.006, 0.008), 0.005, 0.0)
	for q: float in [y - 0.05, y + 0.49]: kit.stone(o * Transform3D(Basis.IDENTITY, Vector3(0, q, 0.03)), Vector3(1.24, 0.12, 0.22), c)
	for q: float in [-0.55, 0.55]: kit.stone(o * Transform3D(Basis.IDENTITY, Vector3(q, y + 0.22, 0.02)), Vector3(0.13, 0.46, 0.16), c)
	var x := kit.r(-0.25, 0.25)
	if kit.rng.randf() < 0.6: _skull(o * Vector3(x, y, 0.02), o.basis.get_euler().y + kit.r(-0.4, 0.4), 0.9)
	else: _urn(o * Vector3(x, y, 0.06), 0.75)

## Каменный стол в нише: урны, черепа, свечи.
func _altar(at: Vector2, light := false) -> void:
	solid_box(at, Vector2(2.0, 0.6))
	for x: float in [-0.75, 0.75]: _put(v3(at, 0.3) + Vector3(x, 0, 0), Vector3(0.3, 0.62, 0.5))
	_put(v3(at, 0.68), Vector3(2.0, 0.16, 0.64), kit.tone(v3(at), -0.1) * 1.15)
	_urn(v3(at, 0.76) + Vector3(-0.72, 0, 0), 1.15)
	_urn(v3(at, 0.76) + Vector3(-0.3, 0, -0.1), 0.85)
	_skull(v3(at, 0.76) + Vector3(0.28, 0, 0.05), -0.3)
	_candles(v3(at, 0.76) + Vector3(0.72, 0, 0), 4, 0.17, light)

## Костница: черепа горкой у задней стены ниши. yaw: куда смотрят.
func _bones(at: Vector2, yaw: float) -> void:
	solid_box(at, Vector2(2.3, 0.8), -rad_to_deg(yaw))
	if not kit.on: return
	var o := Transform3D(Basis(Vector3.UP, yaw), v3(at))
	kit.stone(o * Transform3D(Basis.IDENTITY, Vector3(0, 0.12, 0)), Vector3(2.2, 0.26, 0.8))
	for row in 3: for i in 7 - row: _skull(o * Vector3(-0.9 + 0.3 * i + 0.15 * row, 0.24 + 0.23 * row, 0.16 - 0.17 * row), yaw + kit.r(-0.35, 0.35), 1.05)

## Обломки свода у стены.
func _heap(at: Vector2, n := 7, r := 0.6) -> void:
	if not kit.on: return
	for i in n:
		var p := v3(at + Vector2.from_angle(kit.r(0, TAU)) * kit.r(0.0, r))
		var s := kit.r(0.14, 0.34)
		if i % 3 == 0: kit.stone(Transform3D(Basis(Vector3(kit.r(-1, 1), kit.r(-1, 1), 1).normalized(), kit.r(0.2, 1.2)), p + Vector3.UP * s * 0.5), Vector3(s * 1.9, s, s * 1.3))
		else: kit.rock(p + Vector3.UP * s * 0.3, s)

## Огненная чаша на угловом устое зала.
func _bowl(at: Vector2) -> void:
	var iron := MapKit.tint("33343a")
	kit.drum(Transform3D(Basis.IDENTITY, v3(at, 1.84)), 0.14, 0.4, 0.26, iron, 10)
	if kit.on: for k in 8: kit.rock(v3(at, 2.1) + Vector3(kit.r(-0.22, 0.22), 0, kit.r(-0.22, 0.22)), kit.r(0.06, 0.1), MapKit.tint("1d1512"))
	kit.fire(v3(at, 2.14))

func _decor() -> void:
	_bowl(Vector2(-5.4, -4.6)); _bowl(Vector2(5.4, 4.6))
	_rib(Vector2(5.4, -4.6)); _rib(Vector2(-5.4, 4.6))
	brazier(Vector2(-12.15, 2.0)); brazier(Vector2(12.15, -2.0))
	_bones(Vector2(-13.55, 0), PI * 0.5); _bones(Vector2(13.55, 0), -PI * 0.5)
	brazier(Vector2(4.2, -7.75)); brazier(Vector2(-3.4, 7.75))
	for h in NORTH.slice(1, 3): _altar(Vector2(h.x, -9.2), h.x > 0.0)
	# полки в северной стене в два ряда, в боковых в один
	for x: float in [-10.6, -0.1, 3.7, 4.9, 9.2, 10.45]: for y: float in [0.62, 1.42]: _shelf_grave(Transform3D(Basis.IDENTITY, Vector3(x, 0, -8.18)), y)
	for z: float in [-2.0, 2.0, -6.2]:
		_shelf_grave(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-12.58, 0, z)), 0.55)
		_shelf_grave(Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(12.58, 0, z)), 0.55)
	for p: Vector2 in [Vector2(-9.4, -9.9), Vector2(-4.6, -9.9), Vector2(4.6, 9.8), Vector2(9.4, 9.9), Vector2(-4.7, 3.7), Vector2(4.7, -3.6), Vector2(-11.9, 6.5), Vector2(11.8, -6.4), Vector2(8.5, 0.6)]: _heap(p, 6, 0.4)
	for p: Vector2 in [Vector2(-1.75, 1.9), Vector2(1.75, -1.9), Vector2(-12.4, 5.9), Vector2(12.4, -5.9)]: _candles(v3(p), 5, 0.24, true)

# ------------------------------------------------------------ пол
## Трещина от a до b: ломаная, к концам сходит на нет. Плиты по ней разрезаны.
func _split(a: Vector2, b: Vector2, wide: float) -> void:
	var n := ceili(a.distance_to(b) / 0.4)
	var side := (b - a).normalized().orthogonal()
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	var off := 0.0
	for i in n + 1:
		off = clampf(off + kit.r(-0.2, 0.2), -0.4, 0.4)
		var p := a.lerp(b, float(i) / n) + side * off
		var w := (0.02 + wide * sin(PI * i / n) * kit.r(0.5, 1.0)) * 0.5
		left.append(p + side * w)
		right.append(p - side * w)
	right.reverse()
	kit.bare.append(left + right)

## Старые шашки наискосок: зал узнаётся сразу.
func _hall_floor() -> void:
	var hall := rect(Vector2.ZERO, Vector2(10.8, 9.2))
	var holes := kit.bare.duplicate()
	kit.bare.append(hall)
	if not kit.on: return
	const S := 1.18
	for i in range(-9, 10):
		for j in range(-9, 10):
			var mid := (Vector2(i, j) * S).rotated(PI * 0.25)
			if absf(mid.x) > 6.2 or absf(mid.y) > 5.4 or kit.rng.randf() < 0.03: continue
			var c := MapKit.tint("626a70" if (i + j) % 2 == 0 else "41484f")
			var parts: Array[PackedVector2Array] = []
			for q in Geometry2D.intersect_polygons(rect(mid, Vector2.ONE * (S - 0.03), 45.0), hall): parts.append_array(kit._crack(q) if kit.rng.randf() < 0.2 else [q])
			for h: PackedVector2Array in holes:
				var next: Array[PackedVector2Array] = []
				for q in parts: next.append_array(Geometry2D.clip_polygons(q, h))
				parts = next
			for q in parts: kit.plate(q, kit.r(-0.02, 0.01), c.lerp(kit.moss, kit.r(0.0, 0.2)))

# ------------------------------------------------------------ снаружи
## Кладбище вровень с верхом стен: склеп врыт в склон. К югу склон сходит вниз и не мешает смотреть.
func _yard() -> void:
	if not kit.on: return
	const STEP := 1.8
	var stairs := rect(Vector2(0, 9.3), Vector2(2.5, 2.4))
	var hole := Geometry2D.merge_polygons(Geometry2D.offset_polygon(outline, 0.14, Geometry2D.JOIN_MITER)[0], stairs)[0]
	var at := {}
	for i in range(-15, 16): for j in range(-13, 12): at[Vector2i(i, j)] = Vector2(i + kit.r(-0.3, 0.3), j + kit.r(-0.3, 0.3)) * STEP
	for i in range(-15, 15):
		for j in range(-13, 11):
			for q in Geometry2D.clip_polygons(PackedVector2Array([at[Vector2i(i, j)], at[Vector2i(i + 1, j)], at[Vector2i(i + 1, j + 1)], at[Vector2i(i, j + 1)]]), hole):
				if Geometry2D.is_polygon_clockwise(q): continue
				var t := Geometry2D.triangulate_polygon(q)
				for k in range(0, t.size(), 3):
					var v := [v3(q[t[k]], _hill(q[t[k]])), v3(q[t[k + 1]], _hill(q[t[k + 1]])), v3(q[t[k + 2]], _hill(q[t[k + 2]]))]
					kit._tri(kit._at(v[0]), v[0], v[1], v[2], Vector3.UP, _turf(q[t[k]]), _turf(q[t[k + 1]]), _turf(q[t[k + 2]]))
	# срез земли за кладкой
	for i in hole.size():
		var a := hole[i]
		var b := hole[(i + 1) % hole.size()]
		kit._quad(kit._at(v3(a)), v3(a, _hill(a)), v3(b, _hill(b)), v3(b, -0.3), v3(a, -0.3), v3((b - a).orthogonal() * (1.0 if Geometry2D.is_polygon_clockwise(hole) else -1.0)), kit.dirt * 0.8)
	# лестница наверх и запертая калитка
	for i in 5: _put(Vector3(0, 0.05 * i - 0.06, 8.6 + 0.44 * i), Vector3(2.4, 0.1 + 0.1 * i, 0.46), kit.tone(Vector3(0, 0, 9), -0.1) * (0.8 + 0.12 * i))
	for x: float in [-1.45, 1.45]: _put(Vector3(x, 0.45, 8.6), Vector3(0.5, 0.95, 0.7)); _urn(Vector3(x, 0.92, 8.6), 1.3)
	var iron := MapKit.tint("3a3f45")
	for i in 9: kit.drum(Transform3D(Basis.IDENTITY, Vector3(-1.08 + 0.27 * i, 0, 8.3)), 0.03, 0.03, 0.95 + 0.25 * sin(PI * i / 8.0), iron, 4)
	for y: float in [0.3, 0.85]: _put(Vector3(0, y, 8.3), Vector3(2.3, 0.05, 0.06), iron)
	# ряды могил, ближние видны лучше
	for i in range(-12, 13):
		for j in range(-9, 8):
			var p := Vector2(i * 1.9, j * 2.1) + Vector2(kit.r(-0.5, 0.5), kit.r(-0.4, 0.4))
			var d := _to_poly(p, outline)
			if d > 1.5 and d < 9.0 and (p.y < 8.0 or absf(p.x) > 2.5 and d > 2.2) and kit.rng.randf() < 0.6: _grave(v3(p, _hill(p)), kit.rng.randf() < 0.4)
	for p: Vector2 in [Vector2(-12.6, -12.4), Vector2(11.4, -13.0), Vector2(0.4, -13.4), Vector2(-17.6, -3.4), Vector2(17.4, 1.2), Vector2(-18.6, 7.6), Vector2(19.0, -7.4)]: kit.tree(v3(p, _hill(p)), kit.r(1.0, 1.35))
	for i in 260:
		var p := Vector2(kit.r(-24, 24), kit.r(-20, 15))
		if _to_poly(p, outline) > 0.8: kit.tuft(v3(p, _hill(p)), kit.r(0.8, 1.6))

func _hill(p: Vector2) -> float:
	var d := maxf(0.0, _to_poly(p, outline) - 0.8)
	return lerpf(2.55, 0.2, pow(clampf((p.y + 10.4) / 20.8, 0.0, 1.0), 0.65)) + d * (0.07 if p.y < 6.0 else -0.04) + 0.25 * minf(1.0, d * 0.4) * sin(p.x * 0.7 + p.y * 0.4) * cos(p.y * 0.6)

func _turf(p: Vector2) -> Color:
	return (kit.pick(kit.grass) as Color).lerp(kit.dirt, clampf(0.4 + 0.5 * sin(p.x * 0.9) * cos(p.y * 0.8 + 1.0), 0.0, 1.0)) * lerpf(1.2, 0.3, clampf(_to_poly(p, outline) / 10.0, 0.0, 1.0))

func _grave(p: Vector3, cross: bool) -> void:
	var o := Transform3D(Basis(Vector3.UP, kit.r(-0.4, 0.4)) * Basis(Vector3(kit.r(-1, 1), 0, 1).normalized(), kit.r(-0.16, 0.16)), p)
	var c := kit.tone(p, 0.1) * lerpf(1.3, 0.4, clampf(_to_poly(v2(p), outline) / 9.0, 0.0, 1.0))
	if cross:
		kit.stone(o * Transform3D(Basis.IDENTITY, Vector3(0, 0.6, 0)), Vector3(0.17, 1.4, 0.15), c)
		kit.stone(o * Transform3D(Basis.IDENTITY, Vector3(0, 0.9, 0)), Vector3(0.72, 0.17, 0.14), c)
	else:
		kit.stone(o * Transform3D(Basis.IDENTITY, Vector3(0, 0.35, 0)), Vector3(0.7, 1.0, 0.17), c, 0.05)
		kit.stone(o * Transform3D(Basis.IDENTITY, Vector3(0, 0.92, 0)), Vector3(0.46, 0.2, 0.16), c, 0.08)
