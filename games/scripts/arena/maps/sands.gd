extends BuiltArena
## Раскоп: город под песком. Слева квадратные раскопы между старыми улицами, справа провалы, куда обрушились своды.
## Через ямы стреляют, но не ходят, поэтому бой это бег по перешейкам: где срезать, где заставить рыцарей тянуться гуськом.

const RED: Array[String] = ["6a4c3e", "775746", "5c4338", "80634f"]
const SAND: Array[String] = ["7b6e58", "877962", "6f624d"]
const WOOD := "574634"
const ROPE := "94856a"
const CLOTH: Array[String] = ["72695a", "5c3b33"]
const DEEP := 1.9                     ## глубина раскопов
const GRID := 7.0                     ## поворот улиц древнего города
const MID := Vector2(-6.4, -0.7)      ## перекрёсток улиц, он же бровка между раскопами

func build() -> void:
	kit.look("sand")
	kit.stones.assign(["777061", "817868", "6e6759", "898070", "746c5f"].map(MapKit.tint))
	kit.moss = MapKit.tint(SAND[0]); kit.mossy = 0.2       # на камнях не мох, а песок
	kit.dirt = MapKit.tint("6e5d43")
	kit.grass.assign(["74654a", "7c6c4f", "655840"].map(MapKit.tint))
	kit.floor_kind = "none"
	kit.trees = 3; kit.tufts = 0.18; kit.rubble = 0.5; kit.hills = 1.3
	outline = PackedVector2Array([Vector2(-15.0, -8.6), Vector2(-10.6, -11.6), Vector2(-4.6, -12.6), Vector2(1.6, -12.1), Vector2(7.4, -12.9), Vector2(12.6, -10.8), Vector2(15.9, -6.6), Vector2(17.0, -1.2), Vector2(16.4, 4.2),
		Vector2(13.6, 8.6), Vector2(8.6, 12.0), Vector2(2.4, 13.1), Vector2(-4.2, 12.8), Vector2(-10.0, 12.2), Vector2(-14.4, 9.0), Vector2(-16.8, 3.6), Vector2(-16.6, -3.2)])
	hero_at = Vector3(1.0, 0, 9.6)
	foe_at = Vector3(0.6, 0, -9.0)
	show_at = Vector3(1.7, 0, 10.3)
	spots = [Vector3(0.6, 0, -9.0), Vector3(-2.4, 0, -8.4), Vector3(3.8, 0, -8.8), Vector3(-8.6, 0, -9.0), Vector3(9.8, 0, -7.4), Vector3(-0.8, 0, -10.8), Vector3(2.4, 0, -10.8), Vector3(-14.0, 0, -5.0), Vector3(14.2, 0, -2.6)]
	# раскопы по кварталам старого города, юго-западный ещё не копали
	_dig(Vector2(-3.85, -3.35), Vector2(4.9, 3.9))
	_dig(Vector2(3.7, -3.1), Vector2(4.6, 3.4))
	_dig(Vector2(3.8, 3.7), Vector2(4.8, 4.6))
	# провалы
	for q: Array in [[Vector2(5.5, -2.9), Vector2(2.6, 2.35)], [Vector2(4.6, 4.1), Vector2(1.8, 1.6)], [Vector2(12.0, 1.3), Vector2(1.8, 2.5)]]: pit(oval(q[0], q[1], 11, 0.09))
	# край: на севере городская стена, на востоке скалы, на юге и западе склон за верёвкой
	rim_wall(_broken, 1, 4)
	rim_wall(0.0, 4, 8)
	rim_wall(1.0, 16, 17)
	wall(Vector2(-12.4, -12.5), Vector2(-10.6, -12.9), 3.1, 1.8)
	wall(Vector2(-17.0, -9.3), Vector2(-15.4, -9.9), 2.2, 1.8)
	_boulder(Vector2(-5.2, -9.0), 1.0)
	_boulder(Vector2(7.4, -8.6), 1.05)
	pillar(_street(-3.8, 3.6), 0.6, 1.9)
	wall(Vector2(-8.6, 8.6), Vector2(-6.4, 9.2), 1.35)
	_fallen(Vector2(9.0, 7.6), -30)
	_arch(Vector2(12.0, -5.2), 24)
	kit.fire(Vector3(-15.0, 0.12, 10.9))
	brazier(Vector2(-14.0, -8.6))
	if kit.on: _ground(); _dress()
	# за краем лагерь и отвал: россыпь камней мимо них
	kit.off.assign([Vector3(-18.4, 2.8, 7.6), Vector3(-12.6, 2.6, 13.6), Vector3(-15.0, 1.6, 10.9), Vector3(-18.4, 1.9, 1.8), Vector3(5.8, 3.2, 15.6), Vector3(1.0, 1.7, 14.8)])

func mood() -> Dictionary:
	return {sky = Color(0.42, 0.35, 0.28), ambient = Color(0.58, 0.60, 0.72), ambient_energy = 0.55, fog = Color(0.42, 0.35, 0.28), fog_density = 0.010, moon = Color(1.0, 0.88, 0.73), moon_energy = 1.22, moon_from = Vector2(-36, 58)}

## Место в осях старых улиц.
static func _street(u: float, v: float) -> Vector2: return MID + Vector2(u, v).rotated(deg_to_rad(GRID))
## Высота городской стены: к востоку она рассыпалась.
func _broken(p: Vector2) -> float: return lerpf(2.7, 1.3, clampf((p.x + 7.0) / 12.0, 0.0, 1.0))

# ================================================================ земля
## Песок поверх всего, из него выступают плиты: две улицы и островки вокруг.
func _ground() -> void:
	const STEP := 1.3
	var at := {}
	for i in 32: for j in 25: at[Vector2i(i, j)] = Vector2(-20.0 + (i + kit.r(-0.3, 0.3)) * STEP, -15.6 + (j + kit.r(-0.3, 0.3)) * STEP)
	for i in 31:
		for j in 24:
			var cell := PackedVector2Array([at[Vector2i(i, j)], at[Vector2i(i + 1, j)], at[Vector2i(i + 1, j + 1)], at[Vector2i(i, j + 1)]])
			if _to_poly(cell[0].lerp(cell[2], 0.5), outline) > 2.4: continue
			var parts: Array[PackedVector2Array] = [cell]
			for hole in pits:
				var next: Array[PackedVector2Array] = []
				for q in parts: for p in Geometry2D.clip_polygons(q, hole): if not Geometry2D.is_polygon_clockwise(p): next.append(p)
				parts = next
			for q in parts:
				var t := Geometry2D.triangulate_polygon(q)
				for k in range(0, t.size(), 3): kit._tri(kit._at(_dune(q[t[k]])), _dune(q[t[k]]), _dune(q[t[k + 1]]), _dune(q[t[k + 2]]), Vector3.UP, _tan(q[t[k]]), _tan(q[t[k + 1]]), _tan(q[t[k + 2]]))
	for i in range(-10, 17):
		for j in range(-9, 11):
			var c := Vector2(i * 1.36 + 0.68, j * 1.36 + 0.68)
			var p := _street(c.x, c.y)
			var n := kit._noise.get_noise_2d(p.x * 0.5 + 40.0, p.y * 0.5) + kit.r(-0.1, 0.1)
			if n < (-0.12 if absf(c.x) < 1.4 or absf(c.y) < 1.4 else 0.16): continue
			var shape := PackedVector2Array()
			for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]: shape.append(_street(c.x + q.x * 0.67 + kit.r(-0.04, 0.04), c.y + q.y * 0.67 + kit.r(-0.04, 0.04)))
			kit._lay(shape)

func _dune(p: Vector2) -> Vector3: return v3(p, -0.022 + 0.05 * kit._noise.get_noise_2d(p.x * 1.4, p.y * 1.4) - maxf(0.0, _to_poly(p, outline) - 0.9) * 0.10)
func _tan(p: Vector2) -> Color:
	var n := kit._noise.get_noise_2d(p.x * 0.7 + 9.0, p.y * 1.5) * 1.6
	return MapKit.tint(SAND[0]).lerp(MapKit.tint(SAND[1 if n > 0.0 else 2]), minf(absf(n), 1.0))

# ================================================================ препятствия
## Квадратный раскоп: место и размер в осях улиц. Дно видно, стенки держат доски.
func _dig(at: Vector2, size: Vector2) -> void:
	var shape := rect(_street(at.x, at.y), size, GRID)
	pit(shape)
	if not kit.on: return
	kit.plate(Geometry2D.offset_polygon(shape, 0.4)[0], -DEEP, MapKit.tint("5e4f39"), 0.0, 0.1)
	for i in 4:
		var way := (shape[(i + 1) % 4] - shape[i]).normalized()
		var x := 0.1
		while x < shape[i].distance_to(shape[(i + 1) % 4]) - 0.2:
			var w := kit.r(0.3, 0.46)
			kit.stone(Transform3D(Basis(Vector3.UP, -way.angle()), v3(shape[i] + way * (x + w * 0.5) - way.orthogonal() * 0.05, -0.44 + kit.r(-0.08, 0.05))), Vector3(w * 0.94, 1.0, 0.07), MapKit.tint(WOOD), 0.015)
			x += w

## Неровный многоугольник для картинки.
func _blob(at: Vector2, r: float, n := 9) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n: out.append(at + Vector2.from_angle(TAU * i / n) * r * kit.r(0.82, 1.14))
	return out

## Скала из слоёв песчаника.
func _crag(at: Vector2, r: float, high: float) -> void:
	var y := 0.0
	var i := kit.rng.randi()
	while y < high:
		var h := kit.r(0.3, 0.62)
		kit.plate(_blob(at, r), y + h, MapKit.tint(RED[i % 4]), 0.07, h + 0.12)
		at += Vector2(kit.r(-0.12, 0.12), kit.r(-0.12, 0.12))
		y += h; r *= kit.r(0.84, 0.97); i += 1

func _boulder(at: Vector2, r: float) -> void:
	solid_round(at, r * 0.92)
	kit.rock(v3(at, r * 0.35), r * 1.1, _red(), 0.85)
	kit.rock(v3(at + Vector2(-r * 0.55, r * 0.5), r * 0.15), r * 0.62, _red())
	kit.rock(v3(at + Vector2(r * 0.85, r * 0.45), 0.05), r * 0.4, _red())

## Упавшая колонна: барабаны лежат в ряд.
func _fallen(at: Vector2, turn: float) -> void:
	solid_box(at, Vector2(3.7, 1.15), turn)
	if not kit.on: return
	var t := _on(at, turn)
	for i in 4: kit.drum(t * Transform3D(Basis(Vector3.UP, kit.r(-0.14, 0.14)) * Basis(Vector3.BACK, -PI * 0.5), Vector3(-1.85 + i * 0.97, 0.55, kit.r(-0.08, 0.08))), 0.62, 0.60, 0.82, null, 18, true)

## Верхушка арки торчит из песка.
func _arch(at: Vector2, turn: float) -> void:
	solid_box(at, Vector2(3.4, 0.85), turn)
	if not kit.on: return
	var t := _on(at, turn)
	for i in 9:
		var a := lerpf(0.12, PI - 0.12, i / 8.0)
		kit.stone(t * Transform3D(Basis(Vector3.BACK, a), Vector3(cos(a) * 1.36, sin(a) * 1.30 - 0.05, 0)), Vector3(0.62, 0.50, 0.8 + kit.r(-0.05, 0.05)), null, 0.05)
	kit.stone(t * Transform3D(Basis.IDENTITY, Vector3(0, 0.35, 0)), Vector3(2.0, 0.9, 0.5), MapKit.tint(SAND[2]), 0.1)

# ================================================================ детали
func _red() -> Color: return MapKit.tint(kit.pick(RED))
static func _on(p: Vector2, turn := 0.0, y := 0.0) -> Transform3D: return Transform3D(Basis(Vector3.UP, -deg_to_rad(turn)), v3(p, y))

func _beam(a: Vector3, b: Vector3, thick: float, color := WOOD, wide := 0.0) -> void:
	var way := (b - a).normalized()
	kit.stone(Transform3D(Basis.looking_at(way, Vector3.UP if absf(way.y) < 0.95 else Vector3.BACK), (a + b) * 0.5), Vector3(maxf(thick, wide), thick, a.distance_to(b)), MapKit.tint(color), 0.015, 0.0)

## Верёвка на колышках вдоль края, на ней тряпки, чтобы было видно издалека.
func _ropes(line: Array[Vector2]) -> void:
	for i in line.size():
		var p := v3(line[i])
		_beam(p + Vector3.DOWN * 0.2, p + Vector3(kit.r(-0.1, 0.1), 0.85, kit.r(-0.1, 0.1)), 0.08)
		if i == 0: continue
		var was := v3(line[i - 1], 0.7)
		var mid := was.lerp(p + Vector3.UP * 0.7, 0.5) + Vector3.DOWN * 0.18
		_beam(was, mid, 0.045, ROPE); _beam(mid, p + Vector3.UP * 0.7, 0.045, ROPE)
		kit.stone(Transform3D(Basis(Vector3.UP, kit.r(-0.5, 0.5)), mid + Vector3.DOWN * 0.13), Vector3(0.16, 0.26, 0.03), MapKit.tint("7d3426"), 0.0, 0.01)

func _ladder(a: Vector3, b: Vector3) -> void:
	var side := (b - a).cross(Vector3.UP).normalized() * 0.24
	for s: float in [-1.0, 1.0]: _beam(a + side * s, b + side * s, 0.08)
	var n := int(a.distance_to(b) / 0.36)
	for i in n: _beam(a.lerp(b, (i + 0.6) / n) - side, a.lerp(b, (i + 0.6) / n) + side, 0.055)

func _basket(at: Vector3, k := 1.0) -> void:
	kit.drum(Transform3D(Basis.IDENTITY, at), 0.22 * k, 0.31 * k, 0.34 * k, MapKit.tint("6f5836"), 9)
	kit.rock(at + Vector3.UP * 0.32 * k, 0.24 * k, MapKit.tint(SAND[1]), 0.5)

func _shovel(at: Vector3, lean: Vector3) -> void:
	_beam(at, at + lean, 0.055)
	kit.stone(Transform3D(Basis.looking_at(lean.normalized(), Vector3.BACK), at + lean * 0.02), Vector3(0.24, 0.03, 0.34), MapKit.tint("4a4540"), 0.01, 0.0)

func _jar(at: Transform3D, k := 1.0) -> void:
	var c := kit._vary(MapKit.tint("7d543c"), 0.2)
	kit.drum(at, 0.10 * k, 0.22 * k, 0.24 * k, c, 9)
	kit.drum(at * Transform3D(Basis.IDENTITY, Vector3.UP * 0.24 * k), 0.22 * k, 0.08 * k, 0.26 * k, c, 9)
	kit.drum(at * Transform3D(Basis.IDENTITY, Vector3.UP * 0.48 * k), 0.07 * k, 0.11 * k, 0.12 * k, c, 9)

## Палатка из полос холста.
func _tent(at: Vector2, turn: float, long := 2.8) -> void:
	var t := _on(at, turn)
	for i in 5:
		for s: float in [-1.0, 1.0]: kit.stone(t * Transform3D(Basis(Vector3.BACK, -0.92 * s), Vector3(s * 0.62, 0.82, (i - 2) * long / 5.0)), Vector3(2.1, 0.05, long / 5.0), MapKit.tint(CLOTH[i % 2]), 0.01, 0.01)
	for z: float in [-0.5, 0.5]:
		_beam(t * Vector3(0, 0, z * long), t * Vector3(0, 1.85, z * long), 0.09)
		_beam(t * Vector3(0, 1.75, z * long), t * Vector3(0, 0.0, z * (long + 2.2)), 0.035, ROPE)

## Тренога над ямой, на верёвке корзина.
func _tripod(at: Vector2, r: float) -> void:
	var top := v3(at, 3.0)
	for i in 3:
		var foot := v3(at + Vector2.from_angle(TAU * i / 3 + 0.5) * r)
		_beam(foot, top + (top - foot) * 0.1, 0.12)
	_beam(top + Vector3.DOWN * 0.15, v3(at, -0.7), 0.05, ROPE)
	_basket(v3(at, -1.0), 1.2)

# ================================================================ что нашли
## Огромное каменное лицо смотрит из земли в небо. На лбу камень маны.
func _face(t: Transform3D) -> void:
	const STEP := 0.11
	var stone := MapKit.tint("7c7364")
	for i in range(-12, 12):
		for j in range(-17, 17):
			var c := kit._vary(stone, 0.05)
			var pts: Array[Vector3] = []
			var shade: Array[Color] = []
			for q: Vector2 in [Vector2(i, j) * STEP, Vector2(i + 1, j) * STEP, Vector2(i + 1, j + 1) * STEP, Vector2(i, j + 1) * STEP]:
				var e := _oval(q)
				if e > 1.0: q /= sqrt(e)
				var z := _relief(q.x, q.y)
				pts.append(t * Vector3(q.x, z.x, q.y)); shade.append(c * (1.0 - z.y))
			for k: Array in [[0, 1, 2], [0, 2, 3]]: kit._tri(kit._at(t.origin), pts[k[0]], pts[k[1]], pts[k[2]], Vector3.UP, shade[k[0]], shade[k[1]], shade[k[2]])
	# венец и полосы платка по бокам
	for i in 9:
		var a := lerpf(-PI + 0.45, -0.45, i / 8.0)
		kit.stone(t * Transform3D(Basis(Vector3.UP, -a), Vector3(cos(a) * 1.34, 0.22, sin(a) * 1.86)), Vector3(0.42, 0.75, 0.56), MapKit.tint("8f8470" if i % 2 else "7d6a50"), 0.06)
	for s: float in [-1.0, 1.0]:
		for i in 6: kit.stone(t * Transform3D(Basis(Vector3.UP, -0.1 * s), Vector3(s * (1.42 + 0.06 * i), 0.16, -0.5 + i * 0.38)), Vector3(0.5, 0.55 - 0.03 * i, 0.35), MapKit.tint("8f8470" if i % 2 else "6d4e3c"), 0.05)
	for i in 3: kit.stone(t * Transform3D(Basis.IDENTITY, Vector3(0, 0.15, 1.86 + i * 0.26)), Vector3(0.62 - 0.06 * i, 0.5, 0.25), MapKit.tint("7d6a50"), 0.05)
	kit.crystal(t * Vector3(0, 0.62, -1.42), 0.34, Color(0.25, 0.6, 1.0), 0.35)

static func _lump(x: float, z: float, ax: float, az: float, rx: float, rz: float) -> float: return exp(-pow((x - ax) / rx, 2.0) - pow((z - az) / rz, 2.0))
## Край лица: внутри меньше единицы.
static func _oval(p: Vector2) -> float: return pow(p.x / (1.24 - 0.2 * maxf(p.y, 0.0)), 2.0) + pow(p.y / 1.78, 2.0)
## Лицо: высота и насколько тут темно. x вбок, z к подбородку.
static func _relief(x: float, z: float) -> Vector2:
	var m := absf(x)
	var e := _oval(Vector2(x, z))
	var eye := _lump(m, z, 0.50, -0.20, 0.33, 0.17)
	var lid := _lump(m, z, 0.50, -0.16, 0.20, 0.07)
	var nose := _lump(x, 0.0, 0.0, 0.0, 0.15 + 0.08 * smoothstep(-0.3, 0.35, z), 1.0) * smoothstep(-0.8, 0.35, z) * (1.0 - smoothstep(0.36, 0.5, z))
	var lips := _lump(x, z, 0.0, 0.74, 0.36, 0.07) + _lump(x, z, 0.0, 0.94, 0.30, 0.07)
	var y := 0.82 * sqrt(maxf(0.0, 1.0 - e)) - 0.28 * eye + 0.16 * lid + 0.46 * nose + 0.15 * _lump(m, z, 0.46, -0.50, 0.44, 0.10) + 0.12 * lips + 0.14 * _lump(x, z, 0.0, 1.32, 0.34, 0.2)
	return Vector2(y, clampf(0.85 * eye - 0.6 * lid + 0.75 * _lump(x, z, 0.0, 0.84, 0.44, 0.05) + 0.5 * _lump(m, z, 0.14, 0.47, 0.09, 0.06) + 0.35 * smoothstep(0.75, 1.0, e), 0.0, 0.85))

## Фундамент дома и пол из мозаики.
func _house(t: Transform3D) -> void:
	for q: Array in [[Vector3(-2.0, 0, -1.4), Vector3(1.9, 0, -1.4)], [Vector3(-2.0, 0, -1.4), Vector3(-2.0, 0, 1.5)], [Vector3(0.7, 0, -1.4), Vector3(0.7, 0, 0.3)]]:
		var n := int((q[0] as Vector3).distance_to(q[1]) / 0.5)
		for i in n: kit.stone(t * Transform3D(Basis(Vector3.UP, 0.0 if q[0].z == q[1].z else PI * 0.5), (q[0] as Vector3).lerp(q[1], (i + 0.5) / n) + Vector3.UP * 0.2), Vector3(0.5, kit.r(0.35, 0.8), 0.42))
	for i in 8: for j in 7: if kit.r(0, 1) > 0.1: kit.stone(t * Transform3D(Basis.IDENTITY, Vector3(-1.52 + i * 0.29, 0.03, -0.98 + j * 0.29)), Vector3(0.275, 0.08, 0.275), MapKit.tint(["4b5a60", "857c6b", "6c4a3c"][mini(mini(i, 7 - i), mini(j, 6 - j)) % 3]), 0.01, 0.0)

## Кладовая: кувшины рядами, один разбит.
func _store(t: Transform3D) -> void:
	for i in 9: _jar(t * Transform3D(Basis(Vector3.RIGHT, kit.r(-0.12, 0.12)), Vector3(-1.75 + (i % 5) * 0.52 + kit.r(-0.05, 0.05), 0, -1.15 + (i / 5) * 0.55)), kit.r(0.85, 1.15))
	_jar(t * Transform3D(Basis(Vector3(0.3, 0, 1).normalized(), 1.45), Vector3(0.75, 0.2, 0.55)), 1.2)
	for i in 5: kit.stone(t * Transform3D(Basis(Vector3(kit.r(-1, 1), 0.4, kit.r(-1, 1)).normalized(), kit.r(0.2, 0.9)), Vector3(kit.r(-0.3, 0.6), 0.05, kit.r(0.2, 1.0))), Vector3(0.2, 0.03, 0.16), MapKit.tint("7d543c"), 0.0, 0.02)
	_basket(t * Vector3(-1.5, 0, 0.85), 1.1)
	_shovel(t * Vector3(-0.9, 0.05, 1.0), Vector3(-0.35, 1.25, -0.25))

## Отвал: куча вынутого песка.
func _mound(at: Vector2, r: float, high: float) -> void:
	var was: Array[Vector3] = []
	for k in 6:
		var row: Array[Vector3] = []
		for i in 13: row.append(v3(at + Vector2.from_angle(TAU * i / 13 + (k % 2) * 0.24) * r * (1.0 - k / 5.0) * kit.r(0.88, 1.12), high * pow(k / 5.0, 0.85) - 0.12 + kit.r(-0.05, 0.05)))
		for i in (13 if k > 0 else 0):
			var j := (i + 1) % 13
			var c := kit._vary(_tan(at + Vector2(i, k)), 0.06)
			kit._tri(kit._at(v3(at)), was[i], was[j], row[j], Vector3.UP, c)
			kit._tri(kit._at(v3(at)), was[i], row[j], row[i], Vector3.UP, c)
		was = row

func _barrow(t: Transform3D) -> void:
	for s: float in [-1.0, 1.0]:
		_beam(t * Vector3(-0.95, 0.52, s * 0.3), t * Vector3(0.85, 0.3, s * 0.16), 0.07)
		_beam(t * Vector3(-0.35, 0.0, s * 0.27), t * Vector3(-0.3, 0.45, s * 0.27), 0.07)
	kit.stone(t * Transform3D(Basis(Vector3.BACK, -0.1), Vector3(0.0, 0.58, 0)), Vector3(0.95, 0.3, 0.66), MapKit.tint(WOOD), 0.04)
	kit.rock(t * Vector3(0.0, 0.7, 0), 0.38, MapKit.tint(SAND[1]), 0.5)
	kit.drum(t * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.88, 0.26, -0.05)), 0.27, 0.27, 0.1, MapKit.tint(WOOD), 10)

func _crate(at: Vector3, size: float, turn: float) -> void:
	var t := Transform3D(Basis(Vector3.UP, turn), at)
	kit.stone(t * Transform3D(Basis.IDENTITY, Vector3.UP * size * 0.5), Vector3.ONE * size, MapKit.tint(WOOD), 0.02)
	for s: float in [-1.0, 1.0]: kit.stone(t * Transform3D(Basis.IDENTITY, Vector3(s * size * 0.32, size * 0.5, 0)), Vector3(0.09, size + 0.05, size + 0.05), MapKit.tint("463828"), 0.01, 0.0)

# ================================================================ украшения
func _dress() -> void:
	# восточный край: рыжие скалы вплотную друг к другу
	for i in range(4, 8):
		var a := outline[i]
		var b := outline[i + 1]
		var out := (b - a).normalized().orthogonal()
		var x := 0.4
		while x < a.distance_to(b):
			var r := kit.r(1.0, 1.6)
			_crag(a.move_toward(b, x) + out * (r * 0.9 + 0.1), r, kit.r(0.7, 1.7))
			_crag(a.move_toward(b, x + 0.8) + out * (r + 2.6), r * 1.5, kit.r(1.8, 3.2))
			kit.rock(v3(a.move_toward(b, x + r) + out * 0.25, 0.05), kit.r(0.25, 0.5), _red())
			x += r * 1.5
	# верёвки: южный склон, лагерь на юго-западе, старые ворота на северо-западе
	_ropes([Vector2(15.4, 6.6), Vector2(14.1, 8.5), Vector2(12.4, 9.6), Vector2(10.6, 11.0), Vector2(8.7, 12.3), Vector2(6.6, 12.7), Vector2(4.5, 13.1), Vector2(2.4, 13.4), Vector2(0.2, 13.3), Vector2(-2.0, 13.2), Vector2(-4.2, 13.1), Vector2(-6.2, 12.9), Vector2(-8.2, 12.7), Vector2(-10.1, 12.5)])
	_ropes([Vector2(-12.2, 10.9), Vector2(-14.7, 9.1), Vector2(-15.7, 7.2), Vector2(-16.5, 5.4), Vector2(-17.1, 3.6), Vector2(-17.2, 1.6), Vector2(-17.1, -0.4)])
	_ropes([Vector2(-15.2, -8.9), Vector2(-13.7, -10.0), Vector2(-12.2, -11.0)])
	_tent(Vector2(-18.4, 7.6), 62)
	_tent(Vector2(-12.6, 13.6), -18, 2.2)
	_house(_on(_street(-3.85, -3.35), GRID, -DEEP))
	_face(_on(_street(3.75, 3.55), GRID - 14, -DEEP))
	_ladder(v3(_street(5.6, 5.3), -DEEP), v3(_street(6.4, 5.45), 0.6))
	_store(_on(_street(3.7, -3.1), GRID, -DEEP))
	_tripod(Vector2(4.6, 4.1), 2.1)
	kit.boards(Vector2(4.45, 5.05), Vector2(4.3, 6.9), 1.1, WOOD)
	kit.boards(_street(0.7, 3.2), _street(2.2, 3.3), 0.9, WOOD)
	kit.boards(_street(-3.6, -0.7), _street(-3.5, -2.1), 1.0, WOOD)
	# край провала: плиты сползают вниз, одна колонна уже съехала
	for q: Array in [[Vector2(5.5, -2.9), 2.0, 0.5], [Vector2(5.5, -2.9), 1.9, 2.3], [Vector2(5.5, -2.9), 1.95, 3.2], [Vector2(12.0, 1.3), 1.55, 1.1], [Vector2(12.0, 1.3), 1.25, 5.8]]:
		var way := Vector2.from_angle(q[2])
		kit.stone(Transform3D(Basis(Vector3.UP, -way.angle()) * Basis(Vector3.BACK, 0.55), v3((q[0] as Vector2) + way * q[1], -0.32)), Vector3(1.8, 0.17, kit.r(0.9, 1.3)))
	var pole := Transform3D(Basis(Vector3.UP, 0.5) * Basis(Vector3.RIGHT, 2.15), Vector3(6.2, 0.35, -5.3))
	for i in 3: kit.drum(pole * Transform3D(Basis(Vector3.UP, i * 0.3), Vector3.UP * (i * 0.95 - 0.5)), 0.36, 0.35, 0.92, null, 12, true)
	# размечен следующий квадрат
	for q: Array in [[Vector2(-5.9, 1.6), Vector2(-1.6, 1.6)], [Vector2(-1.6, 1.6), Vector2(-1.6, 5.9)], [Vector2(-1.6, 5.9), Vector2(-5.9, 5.9)], [Vector2(-5.9, 5.9), Vector2(-5.9, 1.6)]]:
		_beam(v3(_street(q[0].x, q[0].y), 0.07), v3(_street(q[1].x, q[1].y), 0.07), 0.035, ROPE)
		_beam(v3(_street(q[0].x, q[0].y), -0.1), v3(_street(q[0].x, q[0].y), 0.3), 0.08)
	# лагерь: костёр, ящики с находками, отвал с тачкой
	for i in 9: kit.rock(Vector3(-15.0, 0.02, 10.9) + Vector3(sin(TAU * i / 9), 0, cos(TAU * i / 9)) * 0.55, 0.17, _red())
	for i in 3: _beam(Vector3(-15.0, 0.05, 10.9) + Basis(Vector3.UP, TAU * i / 3) * Vector3(0.42, 0, 0), Vector3(-15.0, 0.3, 10.9), 0.11)
	for q: Array in [[Vector3(-18.6, 0, 1.4), 0.85, 0.2], [Vector3(-18.5, 0, 2.5), 0.7, -0.3], [Vector3(-18.7, 0.85, 1.5), 0.6, 0.6]]: _crate(q[0], q[1], q[2])
	for q: Vector2 in [Vector2(-17.9, 0.4), Vector2(-18.4, 0.1), Vector2(-17.9, 3.2)]: _jar(_on(q))
	_mound(Vector2(5.8, 15.6), 2.3, 1.2)
	_barrow(_on(Vector2(1.0, 14.8), -8))
	_basket(Vector3(3.9, 0, 14.3)); _basket(Vector3(4.3, 0, 14.8), 0.9)
	_shovel(Vector3(4.9, 0.35, 14.8), Vector3(-0.3, 1.2, 0.35))
