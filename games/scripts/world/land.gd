class_name Land
extends RefCounted
## Рисует общую карту и лагеря гоблинов: скалы пещеры, склон горы, воду, сталактиты, грибы. Только картинка, столкновения описывает карта (Wildland).
## Земля и стены это одна сетка высот. Скала над стенами уходит в черноту, поэтому потолка не видно, но понятно, что он есть.

const STEP := 0.66
const OPEN := Rect2(88, -74, 200, 58)   ## восточнее пещеры землю кладём только в этой полосе: дальше камера не достаёт
const HIGH := 3.6                     ## на такой высоте скала уже чёрная

const SH_WATER := preload("res://assets/shaders/stream.gdshader")
const SH_FADE := preload("res://assets/shaders/rockfade.gdshader")
const SH_GLOW := preload("res://assets/shaders/glowcap.gdshader")

const ROCK: Array[String] = ["525a68", "4a515e", "5b6270", "464d5b"]
const SOIL: Array[String] = ["3f4552", "474d59", "3a404c"]
const CLIFF: Array[String] = ["7d7a70", "8a867a", "6f6d66"]
const GREEN: Array[String] = ["5f7d38", "6f8b3e", "527033", "7c9446"]
const PATH := "9a7f56"

var map: Wildland
var kit: MapKit
var glow := MapKit.Batch.new()
var tall := MapKit.Batch.new()        ## колонны и глыбы, которые кверху растворяются

func _init(m: Wildland) -> void:
	map = m
	kit = m.kit

func n2(p: Vector2, often: float, shift := 0.0) -> float: return kit._noise.get_noise_2d(p.x * often + shift, p.y * often)
func pick(a: Array[String]) -> Color: return MapKit.tint(kit.pick(a))

# ================================================================ земля и скалы
## Высота земли в точке. o: сколько метров до места, где ходят (внутри минус), s: сколько метров к северу до ближайшего пола.
func height(p: Vector2, o: float, s: float) -> float:
	var flat_ := 0.05 * n2(p, 2.2)
	if o <= 0.0: return flat_ - 0.05
	var day := map.day_at(p)
	var cave := 0.0
	var hill := 0.0
	if day < 1.0:
		var u := maxf(0.0, o + 0.28 * n2(p, 2.6, 9.0))
		cave = HIGH * smoothstep(0.0, 1.15, u) + 1.1 * n2(p, 1.5, 40.0) * smoothstep(0.2, 1.4, u) + minf(o * 0.22, 1.2)
		cave = minf(cave, 0.22 + 0.95 * s)                               # скалу южнее пола держим низкой: камера смотрит с юга
	if day > 0.0:
		var north := clampf((map.middle - p.y) / 7.0, -1.0, 1.0)
		if north > 0.0: hill = lerpf(0.05, 0.62, north) * o + maxf(0.0, n2(p, 0.9, 20.0)) * minf(o, 3.0) * 0.8
		else: hill = lerpf(0.05, -0.34, -north) * o + 0.3 * n2(p, 1.0, 20.0) * minf(o, 1.5)
		var away := map.away_at(p.x)
		if away > 0.0: hill = lerpf(hill, (0.35 + 0.9 * n2(p, 0.45, 20.0)) * minf(o * 0.35, 1.0), away)
	return flat_ + lerpf(cave, hill, day)

func colour(p: Vector2, h: float, o: float) -> Color:
	var day := map.day_at(p)
	var c := Color.BLACK
	if day < 1.0:
		if o <= 0.0:
			c = pick(SOIL).lerp(pick(ROCK), clampf(0.4 + n2(p, 1.1), 0.0, 1.0))
			var moss := clampf(n2(p, 0.7, 60.0) * 2.0 - 0.1, 0.0, 0.55)
			c = c.lerp(MapKit.tint("2f5a50"), moss)
			c *= lerpf(0.62, 1.0, smoothstep(0.2, 1.8, map.wet_at(p)))   # у воды камень мокрый
		else:
			c = pick(ROCK) * 0.95
			# стена темнеет вверх и вглубь, но остаётся камнем: сплошная чернота начинается далеко за ней
			var lit := 1.0 - maxf(smoothstep(1.0, HIGH, h), smoothstep(0.9, 3.2, o))
			c *= lerpf(maxf(lit, 0.40 * (1.0 - smoothstep(3.0, 9.0, o))), 1.0, map.mouth_at(p.x, 30.0))  # у самого выхода скалу видно и снаружи
			c = c.lerp(pick(CLIFF), map.mouth_at(p.x, 31.0))
	if day > 0.0:
		var g := MapKit.tint(GREEN[0]).lerp(MapKit.tint(GREEN[1]), clampf(n2(p, 0.5, 5.0) * 1.5 + 0.5, 0.0, 1.0)).lerp(MapKit.tint(GREEN[2]), clampf(n2(p, 1.3, 30.0) * 1.4, 0.0, 0.8))
		if o > 1.5 and map.crags_at(p): g = g.lerp(pick(CLIFF), smoothstep(0.02, 0.3, n2(p, 0.8, 77.0) + (o - 6.0) * 0.05))
		var way := map.path_at(p) + 0.35 * n2(p, 2.3, 11.0)
		g = MapKit.tint(PATH).lerp(g, smoothstep(0.75, 1.25, way))
		c = c.lerp(g * map.shade, day)
	return kit._vary(c, 0.07)

func ground() -> void:
	var box := map.paved.grow_individual(10.0, 14.0, 14.0, 8.0)
	var nx := ceili(box.size.x / STEP)
	var ny := ceili(box.size.y / STEP)
	var wide := nx + 1
	var at := PackedVector3Array()
	var tone := PackedColorArray()
	var out := PackedFloat32Array()
	at.resize(wide * (ny + 1)); tone.resize(at.size()); out.resize(at.size())
	var since := PackedFloat32Array()                                    # для каждого столбца: сколько метров назад к северу был пол
	since.resize(wide)
	since.fill(99.0)
	for j in ny + 1:
		for i in wide:
			var p := box.position + Vector2(i + kit.r(-0.3, 0.3), j + kit.r(-0.3, 0.3)) * STEP
			if p.x > OPEN.position.x + 2.0 and (p.y < OPEN.position.y or p.y > OPEN.end.y): out[j * wide + i] = INF; continue
			var o := map.out_of(p)
			since[i] = 0.0 if o <= 0.0 else since[i] + STEP
			var k := j * wide + i
			var h := height(p, o, since[i])
			at[k] = Vector3(p.x, h, p.y)
			out[k] = o
			tone[k] = colour(p, h, o)
	for j in ny:
		for i in nx:
			var a := j * wide + i
			var q: Array[int] = [a, a + 1, a + wide + 1, a + wide]
			if is_inf(maxf(maxf(out[q[0]], out[q[1]]), maxf(out[q[2]], out[q[3]]))): continue
			var mid := Vector2((at[q[0]].x + at[q[2]].x) * 0.5, (at[q[0]].z + at[q[2]].z) * 0.5)
			var holes := [] if mid.x > 34.0 else map.pits.filter(func(w: PackedVector2Array) -> bool: return BuiltArena._to_poly(mid, w) < STEP * 1.5 and (w != map.river or minf(minf(out[q[0]], out[q[1]]), minf(out[q[2]], out[q[3]])) < 0.05))  # ручей уходит под стену, а не прорезает её
			if not holes.is_empty(): _torn(q, at, tone, holes); continue
			var b := kit._at(at[a])
			for t: Array in ([[0, 1, 2], [0, 2, 3]] if (i + j) % 2 == 0 else [[1, 2, 3], [1, 3, 0]]):
				kit._tri(b, at[q[t[0]]], at[q[t[1]]], at[q[t[2]]], Vector3.UP, tone[q[t[0]]], tone[q[t[1]]], tone[q[t[2]]])

## Клетка у края пропасти: режем её по контуру.
func _torn(q: Array[int], at: PackedVector3Array, tone: PackedColorArray, holes: Array) -> void:
	for t: Array in [[0, 1, 2], [0, 2, 3]]:
		var tri := PackedVector2Array()
		for k: int in t: tri.append(Vector2(at[q[k]].x, at[q[k]].z))
		if Geometry2D.is_polygon_clockwise(tri): tri.reverse()
		var parts: Array[PackedVector2Array] = [tri]
		for w: PackedVector2Array in holes:
			var next: Array[PackedVector2Array] = []
			for s in parts: for r in Geometry2D.clip_polygons(s, w): if not Geometry2D.is_polygon_clockwise(r): next.append(r)
			parts = next
		var pl := Plane(at[q[t[0]]], at[q[t[1]]], at[q[t[2]]])
		for s in parts:
			var tris := Geometry2D.triangulate_polygon(s)
			for k in range(0, tris.size(), 3):
				var v: Array[Vector3] = []
				for m in 3:
					var p := s[tris[k + m]]
					var y := (pl.d - pl.normal.x * p.x - pl.normal.z * p.y) / pl.normal.y if absf(pl.normal.y) > 0.05 else at[q[t[0]]].y
					v.append(Vector3(p.x, y, p.y))
				kit._tri(kit._at(v[0]), v[0], v[1], v[2], Vector3.UP, tone[q[t[0]]])

## Отвесная стена от скалы вниз до края ямы: без неё между ними дыра.
func skirt(shape: PackedVector2Array, deep := 99.0) -> void:
	for i in shape.size():
		var a := shape[i]
		var b := shape[(i + 1) % shape.size()]
		var n := maxi(1, ceili(a.distance_to(b) / 0.7))
		var out := (b - a).normalized().orthogonal()
		if Geometry2D.is_point_in_polygon((a + b) * 0.5 + out * 0.1, shape): out = -out
		var last: Array = []
		for k in n + 1:
			var p := a.lerp(b, float(k) / n)
			var q := p + out * 0.45
			var o := BuiltArena._to_poly(q, map.outline)
			var s := 0.0
			while s < 9.0 and BuiltArena._to_poly(q - Vector2(0, s), map.outline) > 0.0: s += 0.4
			var h := height(q, o, s if s < 9.0 else 99.0) + 0.12 if o > 0.0 else -0.05
			var m := p - out * kit.r(-0.05, 0.14)
			var row := [Vector3(q.x, h, q.y), Vector3(m.x, maxf(-0.04, h * 0.5), m.y), Vector3(p.x, -0.12, p.y)]
			if not last.is_empty() and o < deep and (h > 0.0 or (last[0] as Vector3).y > 0.0):
				var face := BuiltArena.v3(-out, 0.25)
				for r in 2:
					var c := kit._vary(pick(ROCK) * (0.50 if r == 0 else 0.62), 0.1)
					kit._quad(kit._at(row[2]), last[r], row[r], row[r + 1], last[r + 1], face, c)
			last = row

# ================================================================ камень, выросший сам
## Каменный зуб: от основания a до острия b. dark: на какой высоте он уходит в черноту.
func fang(a: Vector3, b: Vector3, rad: float, dark := 3.4) -> void:
	if not kit.on: return
	var way := b - a
	var turn := Basis(Quaternion(Vector3.UP, way.normalized()))
	var sides := 6 if rad < 0.45 else 8
	var c := pick(ROCK) * 1.08
	var rows: Array = []
	for k in 5:
		var t := k / 4.0
		var row: Array[Vector3] = []
		for i in sides:
			var d := Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + 0.3 * k) / sides) * rad * pow(1.0 - t, 1.25) * kit.r(0.82, 1.18)
			row.append(a + way * t + turn * d)
		rows.append(row)
	_skin(rows, c, dark)

## Каменный столб: вырос с пола и обломан сверху, поэтому видно, на чём он стоит.
func trunk(at: Vector2, rad: float, tall := 3.0) -> void:
	map.solid_round(at, rad * 1.05)
	if not kit.on: return
	var c := pick(ROCK) * 1.1
	var rows: Array = []
	var lean := Vector3(kit.r(-0.12, 0.12), 0, kit.r(-0.12, 0.12))
	for k in 9:
		var t := k / 8.0
		var row: Array[Vector3] = []
		var r := rad * (0.50 + 0.95 * pow(clampf(1.0 - t * 1.6, 0.0, 1.0), 1.6) + 0.10 * t) * kit.r(0.92, 1.08) * (0.62 if k == 8 else 1.0)
		for i in 9: row.append(Vector3(at.x, t * tall - 0.05 + (kit.r(-0.16, 0.16) if k == 8 else 0.0), at.y) + lean * tall * t + Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + 0.2 * k) / 9.0) * r * kit.r(0.86, 1.14))
		rows.append(row)
	var top := Vector3(at.x, tall + 0.12, at.y) + lean * tall
	rows.append(range(9).map(func(_i: int) -> Vector3: return top))
	_skin(rows, c * 1.25, 99.0)
	for i in 7:
		var d := Vector2.from_angle(TAU * i / 7.0 + kit.r(-0.3, 0.3)) * rad * kit.r(1.3, 1.9)
		var foot := BuiltArena.v3(at + d, -0.05)
		if map.fits_ground(at + d): fang(foot, foot + Vector3(-d.x * 0.15, kit.r(0.25, 0.85), -d.y * 0.15), kit.r(0.12, 0.26))

func _skin(rows: Array, c: Color, dark: float) -> void:
	var n: int = rows[0].size()
	var fades := dark < 20.0
	var shade := func(p: Vector3, k: float) -> Color: return Color(c.r * k, c.g * k, c.b * k, 1.0 - smoothstep(dark * 0.5, dark, p.y) if fades else 1.0)
	for k in rows.size() - 1:
		var mid := Vector3.ZERO
		for p: Vector3 in rows[k]: mid += p / n
		for i in n:
			var j := (i + 1) % n
			var p: Vector3 = rows[k][i]
			var tint_ := kit.r(0.92, 1.08)
			kit._tri(tall if fades else kit._at(p), p, rows[k][j], rows[k + 1][j], p - mid, shade.call(p, tint_), shade.call(rows[k][j], tint_), shade.call(rows[k + 1][j], tint_))
			kit._tri(tall if fades else kit._at(p), p, rows[k + 1][j], rows[k + 1][i], p - mid, shade.call(p, tint_), shade.call(rows[k + 1][j], tint_), shade.call(rows[k + 1][i], tint_))

## Козырёк на стене и сталактиты под ним. at: точка на краю пола, out: куда от неё стена.
func eave(at: Vector2, out: Vector2, k := 1.0) -> void:
	if not kit.on: return
	var side := out.orthogonal()
	var high := kit.r(2.25, 2.75)
	var mid := at + out * 0.62
	for q: Array in [[0.0, 0.0, 0.78], [-0.75, -0.12, 0.62], [0.72, 0.08, 0.60], [0.1, 0.35, 0.9]]:
		kit.rock(BuiltArena.v3(mid + side * float(q[0]) * k + out * maxf(0.0, q[1]) * 1.4, high + q[1]), float(q[2]) * k, pick(ROCK) * 0.82, 0.62)
	for i in 4:
		var foot := BuiltArena.v3(mid + side * ((i - 1.5) * 0.46 + kit.r(-0.1, 0.1)) * k - out * kit.r(0.22, 0.48) * k, high - 0.12)
		fang(foot, foot + Vector3(kit.r(-0.05, 0.05), -kit.r(0.7, 1.55) * k, kit.r(-0.05, 0.05)), kit.r(0.13, 0.22) * k, 99.0)

## Зубья вдоль стен пещеры: у дальних стен высокие, у ближних к камере по колено.
func teeth() -> void:
	_teeth_along(map.outline, false)
	for q in map.isles: _teeth_along(q, true)

func _teeth_along(line: PackedVector2Array, isle: bool) -> void:
	var since_eave := Vector2.INF
	for i in line.size():
		var a := line[i]
		var b := line[(i + 1) % line.size()]
		var way := (b - a).normalized()
		var out := way.orthogonal()
		if Geometry2D.is_point_in_polygon((a + b) * 0.5 + out * 0.2, line) != isle: out = -out
		var x := kit.r(0.0, 0.8)
		# козырьки только на дальних стенах: ближние видно сверху
		if out.y < -0.45 and a.distance_to(b) > 1.2:
			var e := a.lerp(b, kit.r(0.35, 0.65))
			if map.day_at(e) == 0.0 and e.x < 24.5 and since_eave.distance_to(e) > 3.4 and not map.pits.any(func(w: PackedVector2Array) -> bool: return BuiltArena._to_poly(e, w) < 0.4): eave(e, out, kit.r(0.85, 1.15)); since_eave = e
		while x < a.distance_to(b):
			var p := a + way * x + out * kit.r(0.05, 0.75)
			x += kit.r(0.55, 1.5)
			if map.day_at(p) > 0.0 or map.pits.any(func(w: PackedVector2Array) -> bool: return BuiltArena._to_poly(p, w) < 0.5): continue
			var near := out.y > 0.25
			var tall := kit.r(0.25, 0.6) if near else kit.r(0.6, 2.3)
			var foot := BuiltArena.v3(p, -0.1)
			fang(foot, foot + Vector3(-out.x * tall * 0.12 + kit.r(-0.12, 0.12), tall, -out.y * tall * 0.12), clampf(tall * 0.24, 0.13, 0.42))

# ================================================================ вода
## Лента воды по точкам, ширина в каждой. shades: r сколько воды, g сколько пены.
func water(line: Array[Vector3], wide: Array[float], shades: Array[Color], params: Dictionary, across := Vector3.ZERO) -> MeshInstance3D:
	if not kit.on: return null
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var run := 0.0
	var rows: Array = []
	for i in line.size():
		if i > 0: run += line[i].distance_to(line[i - 1])
		var side := across
		if side == Vector3.ZERO: side = (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).cross(Vector3.UP).normalized()
		rows.append([line[i] - side * wide[i] * 0.5, line[i] + side * wide[i] * 0.5, run, shades[i]])
	for i in rows.size() - 1:
		for q: Array in [[i, 0], [i, 1], [i + 1, 1], [i, 0], [i + 1, 1], [i + 1, 0]]:
			st.set_color(rows[q[0]][3])
			st.set_uv(Vector2(q[1], rows[q[0]][2]))
			st.add_vertex(rows[q[0]][q[1]])
	st.generate_normals()
	return _put(st.commit(), Fx.mat(SH_WATER, params))

## Стоячая вода внутри контура: сетка по метру, у точек падения (x, z, радиус) она вспенена.
func pool(shape: PackedVector2Array, y: float, falls: Array[Vector3], params: Dictionary) -> void:
	if not kit.on: return
	var box := Rect2(shape[0], Vector2.ZERO)
	for p in shape: box = box.expand(p)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in ceili(box.size.x):
		for j in ceili(box.size.y):
			for s in Geometry2D.intersect_polygons(shape, PackedVector2Array([box.position + Vector2(i, j), box.position + Vector2(i + 1, j), box.position + Vector2(i + 1, j + 1), box.position + Vector2(i, j + 1)])):
				var tris := Geometry2D.triangulate_polygon(s)
				for k in tris:
					var p := s[k]
					var f := 0.03
					for w in falls: f = maxf(f, 0.75 * (1.0 - smoothstep(w.z * 0.5, w.z * 2.1, p.distance_to(Vector2(w.x, w.y)) + 2.2 * n2(p, 7.0))))
					st.set_color(Color(1, f, 0))
					st.set_uv(Vector2(0.5 + (p.x - 24.0) / 40.0, p.y))
					st.set_normal(Vector3.UP)
					st.add_vertex(BuiltArena.v3(p, y))
	_put(st.commit(), Fx.mat(SH_WATER, params))

## Брызги там, где вода бьёт о воду или камень.
func splash(at: Vector3, wide: float, amount: int, up: float) -> void:
	if not kit.on: return
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(wide * 0.5, 0.1, 0.35)
	pm.direction = Vector3(0, 1, 0.25)
	pm.spread = 38.0
	pm.initial_velocity_min = up * 0.5
	pm.initial_velocity_max = up
	pm.gravity = Vector3(0, -9.0, 0)
	pm.scale_min = 0.5
	pm.scale_max = 1.3
	pm.scale_curve = Fx.curve([Vector2(0, 0.7), Vector2(0.4, 1), Vector2(1, 0)])
	var p := Fx.particles(amount, up * 0.2, Fx.quad(Vector2(0.10, 0.10)), Fx.spark_mat(Color(0.62, 0.86, 1.0), 1.1), pm)
	p.preprocess = 2.0
	p.position = at
	map.add_child(p)

func _put(mesh: Mesh, m: Material) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.mesh = mesh
	i.material_override = m
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	map.add_child(i)
	return i

## Брызги и водяная пыль.
func mist(at: Vector3, size: Vector3, amount: int, scale: float, c: Color, rise := 0.35) -> void:
	if not kit.on: return
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = size
	pm.direction = Vector3.UP
	pm.spread = 40.0
	pm.initial_velocity_min = rise * 0.5
	pm.initial_velocity_max = rise * 1.5
	pm.gravity = Vector3.ZERO
	pm.scale_min = scale * 0.6
	pm.scale_max = scale * 1.3
	pm.scale_curve = Fx.curve([Vector2(0, 0), Vector2(0.35, 1), Vector2(1, 0)])
	var p := Fx.particles(amount, 3.2, Fx.quad(Vector2.ONE), Fx.mat(Fx.SH_GLOW, {color = c, energy = 0.18}), pm)
	p.preprocess = 3.0
	p.position = at
	map.add_child(p)

# ================================================================ живое
func _glow_tri(p: Vector3, q: Vector3, s: Vector3, out: Vector3, c: Color) -> void: kit._tri(glow, p, q, s, out, c)

## Гриб: ножка тусклая, шляпка светится.
func shroom(at: Vector3, tall: float, c: Color) -> void:
	var lean := Vector3(kit.r(-0.22, 0.22), 1.0, kit.r(-0.1, 0.3)).normalized()
	var top := at + lean * tall
	var turn := Basis(Quaternion(Vector3.UP, lean))
	var cap := tall * kit.r(0.42, 0.62)
	var stem := Color(c.r * 0.35 + 0.12, c.g * 0.35 + 0.14, c.b * 0.4 + 0.16, 0.16)
	var low: Array[Vector3] = []
	var mid: Array[Vector3] = []
	for i in 7:
		var d := turn * Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 7.0)
		low.append(top + d * cap - lean * cap * 0.28)
		mid.append(top + d * cap * 0.66 + lean * cap * 0.18)
	var tip := top + lean * cap * 0.42
	for i in 7:
		var j := (i + 1) % 7
		var d := low[i] + low[j] - top * 2.0
		if i % 2 == 0 or true: _glow_tri(at + (low[i] - top) * 0.13, at + (low[j] - top) * 0.13, top, d, stem)
		_glow_tri(low[i], low[j], mid[j], d + lean, Color(c, 1.0)); _glow_tri(low[i], mid[j], mid[i], d + lean, Color(c * 0.9, 0.9))
		_glow_tri(mid[i], mid[j], tip, d + lean * 3.0, Color(c * 0.75, 0.72))
		_glow_tri(low[i], low[j], top - lean * cap * 0.05, -lean, Color(c, 0.55))

## Светящаяся бусина.
func glow_bead(at: Vector3, r: float, c: Color) -> void:
	for a: float in [0.0, PI * 0.5, PI, PI * 1.5]:
		var d := Vector3(cos(a), 0, sin(a))
		var e := Vector3(-sin(a), 0, cos(a))
		for y: float in [-1.0, 1.0]: _glow_tri(at + d * r, at + e * r, at + Vector3.UP * y * r, d + e + Vector3.UP * y, Color(c, 1.0))

## Семейка грибов. lamp: сколько света вокруг, 0 без лампы.
func patch(at: Vector2, n: int, size := 0.3, lamp := 0.0, spread := 0.55, y := -0.05) -> void:
	if not kit.on: return
	var c: Color = [Color(0.10, 0.50, 1.0), Color(0.08, 0.62, 0.95), Color(0.16, 0.42, 1.0), Color(0.10, 0.78, 0.82)][kit.rng.randi() % 4]
	for i in n:
		var d := Vector2.from_angle(kit.r(0, TAU)) * spread * sqrt(kit.rng.randf())
		shroom(BuiltArena.v3(at + d, y), size * kit.r(0.45, 1.25) * (1.25 - d.length() / spread * 0.5), c)
	if lamp <= 0.0: return
	var l := OmniLight3D.new()
	l.light_color = c.lerp(Color.WHITE, 0.12)
	l.light_energy = lamp
	l.light_specular = 0.0
	l.omni_range = 4.2 + size * 3.0
	l.omni_attenuation = 1.25
	l.position = BuiltArena.v3(at + Vector2(0, 0.35), y + size + 0.95)
	map.add_child(l)

## Бледный папоротник: растёт там, где есть свет от грибов.
func fern(at: Vector2, k := 1.0, colors: Array = ["2f6b5e", "3a7a66", "2b5f63"]) -> void:
	if not kit.on: return
	var c := MapKit.tint(kit.pick(colors))
	for i in 7:
		var d := BuiltArena.v3(Vector2.from_angle(TAU * i / 7.0 + kit.r(-0.3, 0.3)))
		var side := d.cross(Vector3.UP) * 0.07 * k
		var a := BuiltArena.v3(at, -0.04)
		var m := a + d * 0.22 * k + Vector3.UP * 0.30 * k
		var b := a + d * 0.52 * k + Vector3.UP * kit.r(0.12, 0.24) * k
		kit._tri(kit._at(a), a, m - side, m + side, Vector3.UP, c * 0.6, c, c)
		kit._tri(kit._at(a), m - side, m + side, b, Vector3.UP, c, c, c * 1.3)

func finish() -> void:
	if not kit.on: return
	_batch(glow, Fx.mat(SH_GLOW))
	var m := _batch(tall, Fx.mat(SH_FADE))
	if m: m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

func _batch(b: MapKit.Batch, m: Material) -> MeshInstance3D:
	if b.v.is_empty(): return null
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = b.v
	arr[Mesh.ARRAY_NORMAL] = b.n
	arr[Mesh.ARRAY_COLOR] = b.c
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return _put(mesh, m)
