extends BuiltArena
## Заброшенный сад: единственное место, которое помогает. Из двух источников маны вода бежит желобками к сухому фонтану и по дороге пропадает.
## Клумбы низкие: стрелять можно отовсюду, а ходить только дорожками. Западный источник открыт, и отступать из него некуда, восточный прикрывают колонны беседки.

const LEAF: Array[String] = ["3f5531", "4a6137", "566c3e", "374b2d"]
const PALE := "9a9584"                ## светлый камень: беседка, лавки, кольца источников
const WEST := Vector2(-11.5, 3.6)     ## источник в розах
const EAST := Vector2(11.5, -3.6)     ## источник в беседке
const WATER := "shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
void fragment() {
	float a = texture(noise_tex, vec2(UV.x * 0.25, UV.y * 0.11 - TIME * 0.09)).r;
	float b = texture(noise_tex, vec2(UV.x * 0.4 + 0.3, UV.y * 0.23 - TIME * 0.15)).r;
	ALBEDO = vec3(0.05, 0.25, 0.75) * (0.12 + 2.6 * pow(a * b, 1.5)) * COLOR.r;
}"

var _steps: Array = []                ## камни через траву к лавкам: [откуда, куда]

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
	return {sky = Color(0.26, 0.24, 0.25), ambient = Color(0.58, 0.64, 0.78), ambient_energy = 0.7, fog = Color(0.32, 0.29, 0.27), fog_density = 0.007,
		moon = Color(1.0, 0.82, 0.60), moon_energy = 1.75, moon_from = Vector2(-36, -60)}

func build() -> void:
	kit.look("garden")
	kit.grass.assign(["4f5d39", "5d6643", "424f33"].map(func(h: String) -> Color: return MapKit.tint(h)))
	kit.dirt = MapKit.tint("454d34")   # из щелей лезет трава
	kit.floor_kind = "rings"; kit.slab = 1.6; kit.missing = 0.0; kit.cracked = 0.25; kit.tufts = 0.8; kit.rubble = 0.25; kit.trees = 3
	outline = PackedVector2Array([Vector2(-10, -13), Vector2(-1.5, -13), Vector2(1.5, -13), Vector2(10, -13), Vector2(12.2, -12), Vector2(13.2, -9.8)]) + _arc(EAST, 4.2, -66, 66, 6)
	outline += PackedVector2Array([Vector2(13.2, 9.8), Vector2(12.2, 12), Vector2(10, 13), Vector2(-10, 13), Vector2(-12.2, 12), Vector2(-13.2, 9.8)]) + _arc(WEST, 4.2, 114, 246, 6)
	outline += PackedVector2Array([Vector2(-13.2, -9.8), Vector2(-12.2, -12)])
	hero_at = Vector3(0, 0, 10.6)
	foe_at = Vector3(0, 0, -10.6)
	show_at = Vector3(0.4, 0, 10.0)
	spots = [foe_at, Vector3(-3.4, 0, -9.4), Vector3(2.8, 0, -9.2), Vector3(-6.4, 0, -10.4), Vector3(8.3, 0, -3.6), Vector3(-9.4, 0, -5.6), Vector3(-1.7, 0, -12.0), Vector3(1.7, 0, -12.0), Vector3(-11.4, 0, -6.6), Vector3(-8.6, 0, -1.4)]
	rim_wall(func(p: Vector2) -> float: return 0.0 if p.distance_to(Vector2(0, -13)) < 0.1 else north_high(p) * 0.9)
	for s: float in [1.0, -1.0]: for z: float in [-7.5, 0.3]: block(Vector2(13.6, z) * s, Vector3(0.95, north_high(Vector2(0, z * s)) * 0.9 + 0.45, 0.95))
	spring(WEST); spring(EAST)
	_channel([WEST + Vector2.from_angle(deg_to_rad(300)) * 1.8, Vector2(-9.42, 0), Vector2(-1.75, 0)])
	_channel([EAST + Vector2.from_angle(deg_to_rad(120)) * 1.8, Vector2(9.42, 0), Vector2(1.75, 0)])
	# вокруг фонтана два лепестка и два круглых тиса
	_bed(_petal(-90), [], ["96707c", "b3a98c"])
	_bed(_petal(90), [], ["96707c", "b3a98c"])
	for s: float in [1.0, -1.0]: _bed(_arc(Vector2(4.3, 4.3) * s, 1.35, 0, 315, 8), [], ["75699a", "897daa"], 0.0); _yew(Vector2(4.3, 4.3) * s)
	# углы: розы обнимают западный источник, за беседкой яблоня, в двух других заросли поменьше
	_bed(PackedVector2Array([Vector2(-13.65, -0.12)]) + _arc(WEST, 2.95, 240, 118, 6) + _arc(Vector2.ZERO, 10.7, 146, 113, 4) + PackedVector2Array([Vector2(-4.18, 13.5)]), [Vector2(-4.18, 22), Vector2(-24, 22), Vector2(-24, -0.12)], ["8f5468", "a27f8b"])
	_bed(PackedVector2Array([Vector2(4.18, -13.5)]) + _arc(Vector2.ZERO, 10.7, -67, -34, 4) + PackedVector2Array([Vector2(13.65, -7.4)]), [Vector2(24, -7.4), Vector2(24, -22), Vector2(4.18, -22)], ["b3a98c", "a18a4c"])
	_bed(PackedVector2Array([Vector2(13.7, 7.6), Vector2(11.6, 8.4), Vector2(9.9, 10.2), Vector2(8.6, 13.5)]), [Vector2(8.6, 22), Vector2(24, 22), Vector2(24, 7.6)], ["b3a98c", "a18a4c"])
	_bed(PackedVector2Array([Vector2(-13.7, -7.6), Vector2(-11.6, -8.4), Vector2(-9.9, -10.2), Vector2(-8.6, -13.5)]), [Vector2(-8.6, -22), Vector2(-24, -22), Vector2(-24, -7.6)], ["75699a", "b3a98c"])
	_fountain()
	_gazebo()
	for q: Vector2 in [Vector2(-9.6, 9.5), Vector2(9.6, -9.5)]: solid_round(q, 0.42); _leafy(v3(q, 0.2), 0.95, true)
	for q: Vector2 in [Vector2(11.0, 4.4), Vector2(-11.0, -4.4)]: solid_round(q, 0.42); _dead(q)
	_bench(Vector2(12.65, 5.9), 90.0, Vector2(7.6, 6.4)); _bench(Vector2(-5.6, -12.45), 0.0, Vector2(-5.4, -8.2))
	_lawns()
	for q: Vector2 in [Vector2(2.6, 5.9), Vector2(-3.1, -2.2), Vector2(6.8, 1.7), Vector2(-7.6, -3.4), Vector2(-1.2, 8.3), Vector2(3.4, -8.4), Vector2(-7.9, 2.4)]: _weeds(q, kit.r(0.4, 0.75))
	for x: float in [-3.1, 3.1]: _pot(Vector2(x, -12.4), ["b3a98c", "96707c"])
	_walls()
	if kit.on: _motes()

# ------------------------------------------------------------ клумбы
## Точки дуги: углы в градусах, 0 на восток, 90 к камере.
static func _arc(mid: Vector2, r: float, a0: float, a1: float, n: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n: out.append(mid + Vector2.from_angle(deg_to_rad(lerpf(a0, a1, float(i) / (n - 1)))) * r)
	return out

## Клумба-лепесток на четверть круга от луча a. Бока идут вдоль дорожек.
static func _petal(a: float) -> PackedVector2Array:
	var near := rad_to_deg(asin(1.65 / 4.6))
	var far := rad_to_deg(asin(1.65 / 7.0))
	return _arc(Vector2.ZERO, 4.6, a + near, a + 90.0 - near, 5) + _arc(Vector2.ZERO, 7.0, a + 90.0 - far, a + far, 6)

## Клумба: по edge каменная ограда, внутри земля и заросли. far: точки за стеной сада, если клумба к ней примыкает. thick: сколько кустов на квадратный метр, 0 значит одни цветы, зато густо.
func _bed(edge: PackedVector2Array, far: Array[Vector2], bloom: Array[String], thick := 1.1) -> void:
	for i in edge.size() - (0 if far.is_empty() else 1): parapet(edge[i], edge[(i + 1) % edge.size()], 0.55)
	var shape := edge + PackedVector2Array(far)
	pits.append(shape)
	if not kit.on: return
	shape = Geometry2D.intersect_polygons(shape, outline)[0]
	kit.bare.append(shape)
	_sod(shape, 0.2, 0.28, 0.35)
	var size := MapKit._area(shape)
	for i in int(size * thick):
		var p := _inside(shape, 0.45)
		if p != Vector2.INF: _bush(v3(p, 0.28), kit.r(0.26, 0.46), bloom)
	for i in int(size * (4.2 if thick > 0.0 else 11.0)):
		var p := _inside(shape, 0.26)
		if p == Vector2.INF: continue
		if kit._noise.get_noise_2d(p.x * 2.0, p.y * 2.0) < -0.08: kit.tuft(v3(p, 0.24), kit.r(1.1, 2.0))
		else: _spray(v3(p, 0.24), kit.r(0.9, 1.4), MapKit.tint(bloom[0 if kit._noise.get_noise_2d(p.x * 1.6, p.y * 1.6 + 50.0) < 0.0 else 1]))

## Клумбы для столкновений те же ямы: не пройти, снаряды летят. Рисую их сам, поэтому кирпичикам их не показываю.
func _fences() -> void:
	super()
	pits.clear()

func _inside(shape: PackedVector2Array, spare: float) -> Vector2:
	var box := Rect2(shape[0], Vector2.ZERO)
	for q in shape: box = box.expand(q)
	for i in 24:
		var p := box.position + box.size * Vector2(kit.rng.randf(), kit.rng.randf())
		if _to_poly(p, shape) < -spare: return p
	return Vector2.INF

## Дёрн по контуру: верх на высоте y, к середине выше на hump. green: сколько травы, 0..1.
func _sod(shape: PackedVector2Array, y: float, hump: float, green: float) -> void:
	const STEP := 1.5
	var box := Rect2(shape[0], Vector2.ZERO)
	for q in shape: box = box.expand(q)
	var at := {}
	var n := Vector2i((box.size / STEP).ceil()) + Vector2i.ONE
	for i in n.x + 1: for j in n.y + 1: at[Vector2i(i, j)] = box.position + Vector2(i - 0.5 + kit.r(-0.3, 0.3), j - 0.5 + kit.r(-0.3, 0.3)) * STEP
	var soil := MapKit.tint("3f3525")
	var top := func(p: Vector2) -> Vector3: return v3(p, y + hump * clampf(-_to_poly(p, shape), 0.0, 1.0))
	var tint_ := func(p: Vector2) -> Color: return soil.lerp(kit.grass[0].lerp(kit.grass[1], clampf(0.5 + kit._noise.get_noise_2d(p.x * 0.9, p.y * 0.9) * 1.6, 0.0, 1.0)), clampf(green + kit._noise.get_noise_2d(p.x * 1.4 + 40.0, p.y * 1.4), 0.0, 1.0)) * kit.r(0.93, 1.05)
	for i in n.x:
		for j in n.y:
			for q in Geometry2D.intersect_polygons(PackedVector2Array([at[Vector2i(i, j)], at[Vector2i(i + 1, j)], at[Vector2i(i + 1, j + 1)], at[Vector2i(i, j + 1)]]), shape):
				var t := Geometry2D.triangulate_polygon(q)
				for k in range(0, t.size(), 3): kit._tri(kit._at(v3(q[t[k]])), top.call(q[t[k]]), top.call(q[t[k + 1]]), top.call(q[t[k + 2]]), Vector3.UP, tint_.call(q[t[k]]), tint_.call(q[t[k + 1]]), tint_.call(q[t[k + 2]]))

# ------------------------------------------------------------ зелень
## Ком листвы: снизу темнее. fine: граней вчетверо больше.
func _blob(at: Vector3, r: float, c: Color, fine := false, flat_ := 0.8) -> void:
	var spin := Basis(Vector3.UP, kit.r(0, TAU)) * Basis(Vector3.RIGHT, kit.r(-0.5, 0.5))
	var pts: Array[Vector3] = []
	var tones: Array[Color] = []
	for p in MapKit._ico_points(fine):
		pts.append(spin * p * Vector3(1, flat_, 1) * r * kit.r(0.86, 1.14))
		tones.append(c * lerpf(0.5, 1.15, clampf(0.5 + pts[-1].y / r * 0.6, 0.0, 1.0)))
	var f := MapKit._ico_faces(fine)
	for i in range(0, f.size(), 3): kit._tri(kit._at(at), at + pts[f[i]], at + pts[f[i + 1]], at + pts[f[i + 2]], pts[f[i]] + pts[f[i + 1]] + pts[f[i + 2]], tones[f[i]], tones[f[i + 1]], tones[f[i + 2]])

## Цветок: плоский лепесток из n углов, смотрит в сторону d.
func _bloom(at: Vector3, d: Vector3, s: float, c: Color, n := 3) -> void:
	var u := d.cross(Vector3(kit.r(-1, 1), 0.1, kit.r(-1, 1))).normalized() * s
	var pts: Array[Vector3] = []
	for i in n: pts.append(at + u.rotated(d, TAU * i / n))
	c *= kit.r(0.82, 1.15)
	for i in range(1, n - 1): kit._tri(kit._at(at), pts[0], pts[i], pts[i + 1], d, c * 1.15, c, c * 0.85)

func _bush(at: Vector3, r: float, bloom: Array[String]) -> void:
	var c := MapKit.tint(kit.pick(LEAF))
	_blob(at + Vector3.UP * r * 0.4, r, c)
	for i in 2: _blob(at + Vector3(kit.r(-1, 1), 0.3, kit.r(-1, 1)) * r, r * kit.r(0.5, 0.75), c * kit.r(0.85, 1.15))
	if kit.rng.randf() < 0.25: return
	var b := MapKit.tint(kit.pick(bloom))
	for i in kit.rng.randi_range(8, 14):
		var d := Vector3(kit.r(-1, 1), kit.r(0.4, 1.4), kit.r(-1, 1)).normalized()
		_bloom(at + Vector3.UP * r * 0.4 + d * Vector3(1, 0.82, 1) * r * 1.08, d, kit.r(0.06, 0.1), b, 5)

## Цветущие стебли.
func _spray(at: Vector3, k: float, c: Color) -> void:
	var stem := MapKit.tint(kit.pick(LEAF))
	for i in 5:
		var d := v3(Vector2.from_angle(kit.r(0, TAU)))
		var top := at + d * kit.r(0.05, 0.22) * k + Vector3.UP * kit.r(0.2, 0.42) * k
		var w := d.cross(Vector3.UP) * 0.035 * k
		kit._tri(kit._at(at), at + d * 0.05 - w, at + d * 0.05 + w, top, d, stem)
		_bloom(top, (d * 0.5 + Vector3.UP).normalized(), kit.r(0.055, 0.09) * k, c)

## Тис горкой: раньше стригли, теперь растёт как хочет.
func _yew(at: Vector2) -> void:
	if not kit.on: return
	var c := MapKit.tint("35502f")
	for q: Vector2 in [Vector2(0.42, 0.56), Vector2(0.76, 0.42), Vector2(1.06, 0.26)]: _blob(v3(at + Vector2(kit.r(-0.05, 0.05), kit.r(-0.05, 0.05)), q.x), q.y, c, q.y > 0.3, 0.9)

func _leafy(at: Vector3, k := 1.0, fine := false) -> void:
	if not kit.on: return
	var bark := MapKit.tint("4d3d2e")
	kit.drum(Transform3D(Basis.IDENTITY, at), 0.36 * k, 0.24 * k, 1.8 * k, bark, 8)
	var c := MapKit.tint(kit.pick(["52663a", "5c6b40", "485e35"]))
	for i in 11:
		var a := i * 2.4
		var far := sqrt(i / 11.0) * 1.5
		var p := at + Vector3(sin(a) * far, 3.2 - far * far * 0.42 + kit.r(-0.15, 0.15), cos(a) * far) * k
		if i % 3 == 1: kit.drum(Transform3D(Basis(Quaternion(Vector3.UP, (p - at - Vector3.UP * 1.6 * k).normalized())), at + Vector3.UP * 1.6 * k), 0.12 * k, 0.05 * k, (at + Vector3.UP * 1.6 * k).distance_to(p), bark, 5)
		_blob(p, kit.r(0.46, 0.66) * k, c * kit.r(0.8, 1.1) * (0.6 + 0.12 * (p.y - at.y)), fine)

func _dead(at: Vector2) -> void:
	kit.tree(v3(at), 1.3)
	if not kit.on: return
	for i in 7: kit.rock(v3(at + Vector2.from_angle(TAU * i / 7.0) * kit.r(0.4, 0.7), 0.04), kit.r(0.12, 0.24))
	for i in 14: kit.tuft(v3(at + Vector2.from_angle(kit.r(0, TAU)) * kit.r(0.5, 1.3), -0.03), kit.r(1.3, 2.2))

## Плиты проломлены, на их месте бурьян.
func _weeds(at: Vector2, r: float) -> void:
	if not kit.on: return
	kit.bare.append(_flag(at, r))
	for i in 9: kit.tuft(v3(at + Vector2.from_angle(kit.r(0, TAU)) * r * kit.r(0.0, 0.8), -0.08), kit.r(1.0, 1.9))

## Неровный семиугольник.
func _flag(at: Vector2, r: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 7: out.append(at + Vector2.from_angle(TAU * i / 7.0) * r * kit.r(0.78, 1.18))
	return out

## Плитами выложены середина, кольцо вокруг клумб и дорожки к воротам и источникам. Дальше трава, по ней ходят так же.
func _lawns() -> void:
	for s: float in [1.0, -1.0]:
		for part: Array in [[76, 5, [Vector2(16, 0.8), Vector2(16, 13), Vector2(1.9, 13)]], [104, 146, [Vector2(-12.8, 6.4), Vector2(-14, 13), Vector2(-1.9, 13)]]]:
			var n := absi(part[0] - part[1]) / 5
			var shape := PackedVector2Array()
			for i in n + 1: shape.append(Vector2.from_angle(deg_to_rad(lerpf(part[0], part[1], float(i) / n))) * (9.5 + kit.r(-0.35, 0.45)) * s)
			for q: Vector2 in part[2]: shape.append(q * s)
			kit.bare.append(shape)
			if not kit.on: continue
			for lawn in Geometry2D.intersect_polygons(shape, outline):
				_sod(lawn, -0.03, 0.0, 0.85)
				for i in int(MapKit._area(lawn) * 5.0):
					var p := _inside(lawn, 0.0)
					if p == Vector2.INF or _steps.any(func(q: Array) -> bool: return _to_line(p, q[0], q[1]) < 0.6): continue
					if i % 2 == 0: kit.tuft(v3(p, -0.03), kit.r(0.6, 1.2))
					elif kit._noise.get_noise_2d(p.x * 1.5 + 20.0, p.y * 1.5) > 0.12: _bloom(v3(p, kit.r(0.06, 0.14)), Vector3.UP, kit.r(0.045, 0.07), MapKit.tint("bdb79f"), 5)

# ------------------------------------------------------------ вода, фонтан, беседка
## Желобок в полу по ломаной line. Вода бежит от первой точки и на полпути пропадает, дальше сухо и трава.
func _channel(line: Array[Vector2]) -> void:
	var pts: Array[Vector2] = []
	for i in line.size() - 1:
		var parts := ceili(line[i].distance_to(line[i + 1]) / 0.8)
		for k in parts: pts.append(line[i].lerp(line[i + 1], float(k) / parts))
	pts.append(line[-1])
	var out := strip(pts, 0.68)
	var lip := strip(pts, 0.36)
	kit.bare.append(out)
	if not kit.on: return
	var last := out.size() - 1
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in pts.size() - 1:
		for p: int in [i, last - i - 1]: kit.plate(PackedVector2Array([out[p], out[p + 1], lip[p + 1], lip[p]]), kit.r(0.0, 0.03), MapKit.tint(PALE) * kit.r(0.75, 1.0), 0.02)
		var dry := float(i) / (pts.size() - 1)
		kit.plate(PackedVector2Array([lip[i], lip[i + 1], lip[last - i - 1], lip[last - i]]), -0.09, MapKit.tint("2c4248").lerp(kit.dirt, smoothstep(0.4, 0.8, dry)))
		if dry > 0.5: for k in 3: kit.tuft(v3(pts[i].lerp(pts[i + 1], kit.rng.randf()), -0.09), kit.r(0.6, 1.0))
		for p: int in [i, i + 1, last - i - 1, i, last - i - 1, last - i]:
			var far := p if p < pts.size() else last - p
			st.set_color(Color.WHITE * (1.0 - smoothstep(0.35, 0.75, float(far) / (pts.size() - 1))))
			st.set_uv(Vector2(0.0 if p < pts.size() else 1.0, far * 0.8))
			st.add_vertex(v3(lip[p], -0.04))
	var sh := Shader.new()
	sh.code = WATER
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	m.material_override = Fx.mat(sh)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)

## Сухой фонтан: каменный маг с посохом, хозяин сада.
func _fountain() -> void:
	var rim := _arc(Vector2.ZERO, 1.55, 0, 315, 8)
	for i in 8: parapet(rim[i], rim[(i + 1) % 8], 0.5)
	solid_round(Vector2.ZERO, 0.5)
	kit.bare.append(rim)
	if not kit.on: return
	kit.plate(rim, 0.06, MapKit.tint("45493a"))
	var c := MapKit.tint("85827a")
	var part := func(a: Vector3, b: Vector3, r0: float, r1: float, k := 1.0, sides := 8) -> void: kit.drum(Transform3D(Basis(Quaternion(Vector3.UP, (b - a).normalized())), a), r0, r1, a.distance_to(b), c * k, sides, sides > 10)
	part.call(Vector3(0, 0.05, 0), Vector3(0, 0.35, 0), 0.68, 0.62, 0.65, 10)
	part.call(Vector3(0, 0.35, 0), Vector3(0, 0.69, 0), 0.52, 0.48, 0.75, 10)
	part.call(Vector3(0, 0.69, 0), Vector3(0, 1.7, 0.02), 0.5, 0.21, 1.0, 14)                  # подол
	part.call(Vector3(0, 1.7, 0.02), Vector3(0, 2.12, 0), 0.22, 0.32)
	part.call(Vector3(-0.4, 2.08, 0), Vector3(0.4, 2.08, 0), 0.16, 0.16, 1.05)                 # плечи
	kit.stone(Transform3D(Basis(Vector3.RIGHT, 0.2), Vector3(0, 1.46, -0.32)), Vector3(0.8, 1.4, 0.1), c * 0.8)   # плащ
	part.call(Vector3(0, 2.14, -0.04), Vector3(0, 2.52, 0.0), 0.27, 0.19, 1.1)                 # капюшон
	kit.rock(Vector3(0, 2.52, -0.01), 0.19, c * 1.1, 0.8)
	kit.rock(Vector3(0, 2.37, 0.14), 0.14, c * 0.3, 1.1)
	for q: Array in [[Vector3(0.4, 2.08, 0), Vector3(0.58, 1.74, 0.14)], [Vector3(0.58, 1.74, 0.14), Vector3(0.52, 1.86, 0.46)], [Vector3(-0.4, 2.08, 0), Vector3(-0.54, 1.7, 0.1)], [Vector3(-0.54, 1.7, 0.1), Vector3(-0.12, 1.76, 0.34)]]: part.call(q[0], q[1], 0.12, 0.1)
	part.call(Vector3(0.52, 0.4, 0.5), Vector3(0.52, 2.62, 0.5), 0.05, 0.045, 0.75, 5)
	kit.rock(Vector3(0.52, 2.72, 0.5), 0.16, c * 1.15, 1.0)
	for i in 12: _blob(Vector3(sin(i * 0.7) * 0.56, kit.r(0.3, 0.7), cos(i * 0.7) * 0.56), kit.r(0.08, 0.15), MapKit.tint(kit.pick(LEAF)))
	for i in 30: kit.tuft(v3(Vector2.from_angle(kit.r(0, TAU)) * kit.r(0.8, 1.35), 0.06), kit.r(0.6, 1.3))

## Беседка вокруг восточного источника: шесть колонн, одна сколота, одна упала к стене, балка держится на четырёх.
func _gazebo() -> void:
	var at := _arc(EAST, 3.1, 30, 330, 6)
	for i: int in [0, 3, 4, 5]: pillar(at[i], 0.3, 2.5, false)
	pillar(at[2], 0.3, 1.0)
	_low(Vector2(12.72, 1.15), Vector2(12.72, 2.75), 0.6)
	_basin(WEST, 300.0)
	_basin(EAST, 120.0)
	if not kit.on: return
	var c := MapKit.tint("8f8a7a")
	for i: int in [3, 4, 5]:
		var a := at[i]
		var b := at[(i + 1) % 6]
		kit.stone(Transform3D(Basis(Vector3.UP, -(b - a).angle()), v3((a + b) * 0.5, 2.86)), Vector3(a.distance_to(b) + 0.2, 0.3, 0.46), c)
		for k in 9: _blob(v3(a.lerp(b, kit.rng.randf()), kit.r(2.75, 3.05)), kit.r(0.14, 0.26), MapKit.tint(kit.pick(LEAF)))
	kit.plate(rect(at[1], Vector2.ONE * 0.8, 12.0), 0.04, c * 0.75)
	kit.plate(_arc(at[1], 0.3, 0, 330, 12), 0.08, c * 0.9)
	for i in 4: kit.drum(Transform3D(Basis(Quaternion(Vector3.UP, Vector3(kit.r(-0.1, 0.1), 0, 1).normalized())), Vector3(12.72 + kit.r(-0.05, 0.05), 0.27, 0.95 + 0.52 * i)), 0.29, 0.28, 0.47, c * kit.r(0.85, 1.05), 12, true)

## Каменное кольцо вокруг источника, внутри мокрые тёмные плиты. turn: где из него вытекает желобок.
func _basin(mid: Vector2, turn: float) -> void:
	kit.bare.append(_arc(mid, 2.35, 0, 345, 24))
	if not kit.on: return
	for i in 10: kit.plate(ring_piece(mid, 1.86, 2.33, deg_to_rad(turn + 9.0 + 34.2 * i), deg_to_rad(turn + 8.0 + 34.2 * (i + 1)), 3), kit.r(-0.01, 0.03), MapKit.tint(PALE) * kit.r(0.85, 1.05))
	for i in 7: kit.plate(ring_piece(mid, 0.72, 1.82, TAU * i / 7.0 + 0.02, TAU * (i + 1) / 7.0 - 0.02, 4), kit.r(-0.05, -0.02), MapKit.tint("37494a") * kit.r(0.85, 1.15))
	kit.plate(_arc(mid, 0.7, 0, 315, 8), -0.04, MapKit.tint("2f4144"))

# ------------------------------------------------------------ мелочи у стен
## Низкое препятствие без кладки: стрелять можно, пройти нельзя.
func _low(a: Vector2, b: Vector2, wide: float) -> void:
	lows.append([a, b, wide])
	_shape(_low_body, Vector3(a.distance_to(b) + wide, TALL, wide), (a + b) * 0.5, (b - a).angle())

## Каменная лавка, к ней от дорожки через траву идут плоские камни. from: откуда.
func _bench(at: Vector2, turn: float, from: Vector2) -> void:
	var way := Vector2.from_angle(deg_to_rad(turn))
	_low(at - way * 0.6, at + way * 0.6, 0.5)
	if not kit.on: return
	var o := Transform3D(Basis(Vector3.UP, -deg_to_rad(turn)), v3(at))
	for x: float in [-0.55, 0.55]: kit.stone(o * Transform3D(Basis.IDENTITY, Vector3(x, 0.2, 0)), Vector3(0.24, 0.44, 0.42))
	kit.stone(o * Transform3D(Basis.IDENTITY, Vector3(0, 0.48, 0)), Vector3(1.75, 0.14, 0.55), MapKit.tint(PALE) * 0.9)
	var n := int(from.distance_to(at) / 0.95)
	for i in n: kit.plate(_flag(from.lerp(at, float(i) / n) + Vector2(kit.r(-0.15, 0.15), kit.r(-0.15, 0.15)), 0.42), kit.r(-0.02, 0.01), null, 0.04)
	_steps.append([from, at])

func _pot(at: Vector2, bloom: Array[String]) -> void:
	_low(at, at, 0.6)
	if not kit.on: return
	var c := MapKit.tint("7d5f4a")
	kit.drum(Transform3D(Basis.IDENTITY, v3(at)), 0.2, 0.33, 0.46, c, 10)
	kit.drum(Transform3D(Basis.IDENTITY, v3(at, 0.46)), 0.38, 0.36, 0.1, c * 1.1, 10)
	_bush(v3(at, 0.6), 0.32, bloom)

## Ворота на севере, плющ и розы на стенах, живые деревья снаружи.
func _walls() -> void:
	if not kit.on: return
	var iron := MapKit.tint("35373a")
	for x: float in [-1.75, 1.75]:
		kit.stone(Transform3D(Basis.IDENTITY, Vector3(x, 1.6, -13.3)), Vector3(0.95, 3.2, 0.95), null, 0.06)
		kit.stone(Transform3D(Basis.IDENTITY, Vector3(x, 3.26, -13.3)), Vector3(1.2, 0.2, 1.2))
		kit.rock(Vector3(x, 3.62, -13.3), 0.3, MapKit.tint("8f8a7a"), 1.0)
	for i in 10: kit.drum(Transform3D(Basis.IDENTITY, Vector3(-1.2 + 0.267 * i, 0, -13.25)), 0.035, 0.035, 1.9 + 0.5 * sin(PI * i / 9.0), iron, 4)
	for y: float in [0.25, 1.7]: kit.stone(Transform3D(Basis.IDENTITY, Vector3(0, y, -13.25)), Vector3(2.6, 0.07, 0.07), iron, 0.01, 0.0)
	for x: float in [-10.4, -7.6, -4.6, 5.2, 7.2, 10.2]:
		for k in 15: _blob(Vector3(x + kit.rng.randfn(0.0, 0.65), 2.75 - absf(kit.rng.randfn(0.0, 0.95)), -13.04), kit.r(0.14, 0.27), MapKit.tint(kit.pick(LEAF)) * kit.r(0.8, 1.1), false, 1.0)
	for i in 30:
		var d := Vector2.from_angle(deg_to_rad(lerpf(120.0, 238.0, i / 29.0)))
		var p := v3(WEST + d * 4.12, kit.r(0.35, 1.25))
		_blob(p, kit.r(0.16, 0.28), MapKit.tint(kit.pick(LEAF)), false, 1.0)
		for k in 2: _bloom(p + Vector3(-d.x, kit.r(0.0, 0.8), -d.y).normalized() * 0.26 + v3(d.orthogonal() * kit.r(-0.2, 0.2)), Vector3(-d.x, 0.9, -d.y).normalized(), kit.r(0.07, 0.11), MapKit.tint("8f5468"), 5)
	for q: Vector2 in [Vector2(-8.4, -16.6), Vector2(-3.8, -17.4), Vector2(4.6, -16.4), Vector2(10.4, -17.2), Vector2(-18.4, -5.0), Vector2(-18.8, 7.0), Vector2(18.6, 3.6), Vector2(18.2, -9.6)]: _leafy(v3(q, kit.ground_at(q) - 0.2), kit.r(1.1, 1.45))
	# живая изгородь за южной стеной, местами выпала
	for i in 44:
		var p := v3(Vector2(-13.5 + 0.63 * i + kit.r(-0.1, 0.1), 14.75 + kit.r(-0.15, 0.15)), 0.12)
		if kit._noise.get_noise_2d(i * 1.1, 7.0) > -0.12: _blob(p, kit.r(0.38, 0.56), MapKit.tint(kit.pick(LEAF)) * 0.95, false, 0.9)

## Пыльца в вечернем солнце.
func _motes() -> void:
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(1, 0.15, 0.4)
	pm.spread = 40.0
	pm.initial_velocity_min = 0.1
	pm.initial_velocity_max = 0.35
	pm.gravity = Vector3.ZERO
	pm.scale_min = 0.5
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(13, 1.1, 12)
	var p := Fx.particles(60, 8.0, Fx.quad(Vector2(0.06, 0.06)), Fx.spark_mat(Color(1.0, 0.82, 0.5), 1.1), pm)
	p.position.y = 1.5
	p.preprocess = 8.0
	p.visibility_aabb = AABB(Vector3(-16, -2, -15), Vector3(32, 5, 30))
	add_child(p)
