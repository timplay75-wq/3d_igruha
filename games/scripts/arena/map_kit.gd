class_name MapKit
extends RefCounted
## Рисует арену: пол из плит, кладка, колонны, края пропастей, земля вокруг, камни и трава. Цвет лежит в вершинах, материал один на всё.
## Столкновений здесь нет, ими занимается BuiltArena. Без картинки (проверки) все функции сразу выходят.

const SH_STONE := preload("res://assets/shaders/stone.gdshader")
const CHUNK := 10.0                   ## куски сетки, чтобы не рисовать то, чего не видно

## Готовые наборы цветов. stones: плиты и кладка, moss: налёт, dirt: земля под плитами, grass: трава и земля вокруг.
const LOOKS := {
	ruin = {stones = ["5b5d61", "646460", "53575c", "6b6862", "5f6266"], moss = "4c5640", mossy = 0.12, dirt = "3b352d", grass = ["4b5238", "5a5a3c", "3f4933"]},
	forge = {stones = ["4a4342", "554a45", "3f3b3d", "5c4e46", "48403f"], moss = "2a2322", mossy = 0.10, dirt = "241c1a", grass = ["3a2f2a", "46372f", "2e2624"]},
	crypt = {stones = ["4d5560", "57606b", "454c57", "606672", "505a63"], moss = "3d5a52", mossy = 0.10, dirt = "272b31", grass = ["3c4a45", "33423f", "465049"]},
	sand = {stones = ["8a795e", "95836a", "7d6d55", "9c8b70", "877660"], moss = "6b5f45", mossy = 0.10, dirt = "6a583f", grass = ["7d6f45", "6b6340", "8a7a4e"]},
	pale = {stones = ["7d828a", "888c92", "72777f", "8f9196", "7b8088"], moss = "5c6b62", mossy = 0.08, dirt = "4a4b4c", grass = ["56624c", "626b50", "4a5844"]},
	garden = {stones = ["6d6a60", "777365", "646257", "7f7a6c", "6a6a62"], moss = "4f6238", mossy = 0.24, dirt = "40382a", grass = ["55662f", "64723a", "465a2c"]},
}

class Batch:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()

var arena: BuiltArena
var rng := RandomNumberGenerator.new()
var on := DisplayServer.get_name() != "headless"

# --- как выглядит, меняют в build() до построек
var stones: Array[Color] = []
var moss := Color.BLACK
var mossy := 0.12
var dirt := Color.BLACK
var grass: Array[Color] = []
var floor_kind := "rows"              ## rows ряды плит, rings кольца, cobble булыжник, rock дикий камень, planks доски, none
var floor_turn := 0.0                 ## поворот рядов, градусы
var floor_mid := Vector2.ZERO         ## середина колец
var slab := 1.9                       ## размер плиты
var cracked := 0.2                    ## доля треснувших
var missing := 0.05                   ## доля выпавших
var around := "earth"                 ## earth земля с холмами, abyss пропасть, lava море лавы, none, own своя
var hills := 1.0                      ## высота холмов за стеной
var trees := 14                       ## мёртвых деревьев за стеной
var rocks := 70                       ## камней на земле за стеной
var off: Array[Vector3] = []          ## x, z место, y радиус: сюда не сыпать камни, траву и деревья, тут стоит своё
var tufts := 0.5                      ## сколько травы, 0..1
var rubble := 0.6                     ## сколько обломков у стен, 0..1
var bare: Array[PackedVector2Array] = []   ## тут плиты не класть: там свой пол

var sheet: ShaderMaterial             ## из чего нарисована вся карта

var _batches := {}
var _noise := FastNoiseLite.new()
var _skirts: Array = []               ## отрезки, у подножия которых сыплются обломки
var _fires := 0

func _init() -> void:
	_noise.frequency = 0.25
	look("ruin")

## Выбрать набор цветов из LOOKS.
func look(id: String) -> void:
	var q: Dictionary = LOOKS[id]
	stones.assign((q.stones as Array).map(func(h: String) -> Color: return tint(h)))
	moss = tint(q.moss)
	mossy = q.mossy
	dirt = tint(q.dirt)
	grass.assign((q.grass as Array).map(func(h: String) -> Color: return tint(h)))

## Цвет из шестнадцатеричной записи, как его видно на экране.
static func tint(hex: String) -> Color: return Color(hex).srgb_to_linear()

func r(a: float, b: float) -> float: return rng.randf_range(a, b)
func pick(a: Array) -> Variant: return a[rng.randi() % a.size()]

## Цвет камня в этом месте: случайный из набора, пятнами в налёте.
func tone(at: Vector3, more := 0.0) -> Color:
	return (pick(stones) as Color).lerp(moss, clampf(mossy + more + _noise.get_noise_3d(at.x, at.y, at.z) * 0.55 - 0.05, 0.0, 0.65))

# ================================================================ треугольники
func _at(p: Vector3) -> Batch:
	var key := Vector2i(floori(p.x / CHUNK), floori(p.z / CHUNK))
	if not _batches.has(key): _batches[key] = Batch.new()
	return _batches[key]

## Плоская грань. out: примерно наружу. Цвет один на всю или свой у каждой вершины.
func _tri(b: Batch, p: Vector3, q: Vector3, s: Vector3, out: Vector3, c: Color, cq: Variant = null, cs: Variant = null) -> void:
	var n := (q - p).cross(s - p)
	if n.length_squared() < 1e-12: return
	n = n.normalized()
	b.v.push_back(p); b.c.push_back(c)
	if n.dot(out) > 0.0:
		b.v.push_back(s); b.v.push_back(q)
		b.c.push_back(c if cs == null else cs); b.c.push_back(c if cq == null else cq)
	else:
		n = -n
		b.v.push_back(q); b.v.push_back(s)
		b.c.push_back(c if cq == null else cq); b.c.push_back(c if cs == null else cs)
	for i in 3: b.n.push_back(n)

func _quad(b: Batch, p: Vector3, q: Vector3, s: Vector3, t: Vector3, out: Vector3, c: Color) -> void:
	_tri(b, p, q, s, out, c)
	_tri(b, p, s, t, out, c)

func _vary(c: Color, k := 0.06) -> Color: return c * r(1.0 - k, 1.0 + k)

# ================================================================ кирпичики. Все можно звать из build()
## Каменный блок с фаской. at: середина и поворот, size: ширина, высота, глубина.
func stone(at: Transform3D, size: Vector3, color: Variant = null, bevel := 0.045, jit := 0.02) -> void:
	if not on: return
	var c: Color = _vary(color if color != null else tone(at.origin), 0.08)
	var h := size * 0.5
	bevel = minf(bevel, minf(h.x, minf(h.y, h.z)) * 0.6)
	var b := _at(at.origin)
	# по четыре угла: низ, верх до фаски, верх; у каждого угла по две точки, чтобы сточить ребро
	var side: Array[Vector3] = []
	var top: Array[Vector3] = []
	var signs := [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	var lows: Array[Vector3] = []
	for i in 4:
		var s: Vector2 = signs[i]
		var j := Vector3(r(-jit, jit), r(-jit, jit), r(-jit, jit))
		var ex := Vector3(s.x * h.x, 0, s.y * (h.z - bevel)) + j
		var ez := Vector3(s.x * (h.x - bevel), 0, s.y * h.z) + j
		# обход по кругу: на чётных углах сначала точка на боковой стороне, на нечётных на передней
		for q: Vector3 in ([ex, ez] if i % 2 == 0 else [ez, ex]):
			lows.append(at * (q + Vector3.DOWN * h.y))
			side.append(at * (q + Vector3.UP * (h.y - bevel)))
			top.append(at * (Vector3(q.x - s.x * bevel * (1.0 if absf(q.x - j.x) > h.x - bevel * 0.5 else 0.0), q.y, q.z - s.y * bevel * (1.0 if absf(q.z - j.z) > h.z - bevel * 0.5 else 0.0)) + Vector3.UP * h.y))
	var mid := at.origin
	for i in 8:
		var k := (i + 1) % 8
		var out := (side[i] + side[k]) * 0.5 - mid
		_quad(b, lows[i], lows[k], side[k], side[i], out, c)
		_quad(b, side[i], side[k], top[k], top[i], out + at.basis.y * 0.3, c * 1.04)
	for i in range(1, 7): _tri(b, top[0], top[i], top[i + 1], at.basis.y, c)

## Плоская плита по контуру, верх на высоте y. Где фаска не влезает (короткий край, узкая шейка, игла), её нет: иначе у плиты пропал бы верх.
func plate(contour: PackedVector2Array, y := 0.0, color: Variant = null, bevel := 0.03, deep := 0.16) -> void:
	if not on or contour.size() < 3: return
	var shape := PackedVector2Array()
	var fits := Geometry2D.offset_polygon(contour, -bevel * 1.2).size() == 1
	for i in contour.size():
		var was := contour[i] - contour[i - 1]
		var bend := absf(was.angle_to(contour[(i + 1) % contour.size()] - contour[i]))
		if bend > 0.02: shape.append(contour[i])                      # точка посреди прямой не нужна
		fits = fits and bend < 2.7 and was.length() > bevel * 3.0
	if shape.size() < 3: return
	if not fits: bevel = 0.0
	var mid := Vector2.ZERO
	for p in shape: mid += p
	mid /= shape.size()
	var at := Vector3(mid.x, y, mid.y)
	var c: Color = _vary(color if color != null else tone(at), 0.07)
	var b := _at(at)
	var tilt := Vector2(r(-0.008, 0.008), r(-0.008, 0.008))
	var inner := PackedVector2Array()
	var n := shape.size()
	var turn := -1.0 if Geometry2D.is_polygon_clockwise(shape) else 1.0
	for i in n:
		var a := (shape[i] - shape[(i + n - 1) % n]).normalized()
		var z := (shape[(i + 1) % n] - shape[i]).normalized()
		var m := (a.orthogonal() + z.orthogonal()) * -turn
		inner.append(shape[i] + (m.normalized() * bevel / maxf(0.4, m.length() * 0.5) if m.length() > 0.01 else Vector2.ZERO))
	var up := func(p: Vector2, h: float) -> Vector3: return Vector3(p.x, y + h + (p - mid).dot(tilt), p.y)
	for i in n:
		var k := (i + 1) % n
		var out2 := (shape[i] + shape[k]) * 0.5 - mid
		var out := Vector3(out2.x, 0.0, out2.y)
		_quad(b, up.call(shape[i], -deep), up.call(shape[k], -deep), up.call(shape[k], -bevel), up.call(shape[i], -bevel), out, c * 0.8)
		_quad(b, up.call(shape[i], -bevel), up.call(shape[k], -bevel), up.call(inner[k], 0.0), up.call(inner[i], 0.0), out.normalized() + Vector3.UP, c * 1.05)
	var tris := Geometry2D.triangulate_polygon(inner)
	for i in range(0, tris.size(), 3): _tri(b, up.call(inner[tris[i]], 0.0), up.call(inner[tris[i + 1]], 0.0), up.call(inner[tris[i + 2]], 0.0), Vector3.UP, c)

## Барабан или конус: колонна, чаша, пень. at: низ.
func drum(at: Transform3D, low_r: float, top_r: float, high: float, color: Variant = null, sides := 12, fluted := false, slope := Vector3.UP) -> void:
	if not on: return
	var c: Color = _vary(color if color != null else tone(at.origin), 0.07)
	var b := _at(at.origin)
	var lo: Array[Vector3] = []
	var hi: Array[Vector3] = []
	for i in sides:
		var a := TAU * i / sides
		var k := 0.93 if fluted and i % 2 == 0 else 1.0
		var d := Vector3(cos(a), 0, sin(a)) * k
		lo.append(at * (d * low_r))
		var t := d * top_r + Vector3.UP * high
		t.y -= (d * top_r).dot(slope) / maxf(slope.y, 0.2)                # косой скол
		hi.append(at * t)
	for i in sides:
		var k := (i + 1) % sides
		_quad(b, lo[i], lo[k], hi[k], hi[i], (lo[i] + lo[k]) * 0.5 - at.origin, _vary(c, 0.03))
	for i in range(1, sides - 1): _tri(b, hi[0], hi[i], hi[i + 1], at.basis.y, c * 1.05)

## Дикий камень радиусом rad.
func rock(at: Vector3, rad: float, color: Variant = null, flat_ := 0.7) -> void:
	if not on: return
	var c: Color = color if color != null else tone(at, 0.06)
	var b := _at(at)
	var spin := Basis(Vector3.UP, r(0, TAU)) * Basis(Vector3.RIGHT, r(-0.5, 0.5))
	var shift := Vector3(r(0, 99), r(0, 99), r(0, 99))
	var pts: Array[Vector3] = []
	for p in _ico_points(rad >= 0.25):
		var k := 1.0 + 0.55 * _noise.get_noise_3dv(p * 3.2 + shift)
		var q := spin * (p * k * rad)
		pts.append(at + Vector3(q.x, q.y * flat_, q.z))
	var f := _ico_faces(rad >= 0.25)
	for i in range(0, f.size(), 3):
		var mid := (pts[f[i]] + pts[f[i + 1]] + pts[f[i + 2]]) / 3.0 - at
		_tri(b, pts[f[i]], pts[f[i + 1]], pts[f[i + 2]], mid, _vary(c, 0.06))

static var _ico := {}
static func _make_ico(fine: bool) -> void:
	var t := (1.0 + sqrt(5.0)) / 2.0
	var p: Array[Vector3] = []
	for v: Vector3 in [Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0), Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t), Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)]: p.append(v.normalized())
	var f := PackedInt32Array([0, 11, 5, 0, 5, 1, 0, 1, 7, 0, 7, 10, 0, 10, 11, 1, 5, 9, 5, 11, 4, 11, 10, 2, 10, 7, 6, 7, 1, 8, 3, 9, 4, 3, 4, 2, 3, 2, 6, 3, 6, 8, 3, 8, 9, 4, 9, 5, 2, 4, 11, 6, 2, 10, 8, 6, 7, 9, 8, 1])
	if fine:
		var g := PackedInt32Array()
		var seen := {}
		var half := func(i: int, j: int) -> int:
			var key := Vector2i(mini(i, j), maxi(i, j))
			if not seen.has(key): p.append((p[i] + p[j]).normalized()); seen[key] = p.size() - 1
			return seen[key]
		for i in range(0, f.size(), 3):
			var a := f[i]; var b := f[i + 1]; var c := f[i + 2]
			var x: int = half.call(a, b); var y: int = half.call(b, c); var z: int = half.call(c, a)
			g.append_array([a, x, z, b, y, x, c, z, y, x, y, z])
		f = g
	_ico[fine] = [p, f]
static func _ico_points(fine: bool) -> Array[Vector3]:
	if not _ico.has(fine): _make_ico(fine)
	return _ico[fine][0]
static func _ico_faces(fine: bool) -> PackedInt32Array:
	if not _ico.has(fine): _make_ico(fine)
	return _ico[fine][1]

## Пучок травы.
func tuft(at: Vector3, k := 1.0) -> void:
	if not on: return
	var b := _at(at)
	var c: Color = _vary(pick(grass), 0.12)
	for i in rng.randi_range(4, 7):
		var a := r(0, TAU)
		var d := Vector3(sin(a), 0, cos(a))
		var w := Vector3(d.z, 0, -d.x) * 0.03 * k
		_tri(b, at + d * 0.05 * k - w, at + d * 0.05 * k + w, at + d * (0.05 + r(0.05, 0.16)) * k + Vector3.UP * r(0.16, 0.34) * k, d, c)

## Мёртвое дерево.
func tree(at: Vector3, k := 1.0) -> void: if on: _branch(at + Vector3.DOWN * 0.2, Vector3(r(-0.15, 0.15), 1, r(-0.15, 0.15)).normalized(), r(1.3, 2.0) * k, r(0.16, 0.26) * k, 3)

func _branch(p: Vector3, d: Vector3, long: float, rad: float, more: int) -> void:
	var b := _at(p)
	var q := p + d * long
	var n := 5 if more > 1 else 3
	var up := (Vector3.RIGHT if absf(d.x) < 0.7 else Vector3.BACK).cross(d).normalized()
	var sd := d.cross(up)
	var c := _vary(tint("4a3b2d"), 0.1)
	for i in n:
		var a := up * cos(TAU * i / n) + sd * sin(TAU * i / n)
		var z := up * cos(TAU * (i + 1) / n) + sd * sin(TAU * (i + 1) / n)
		_quad(b, p + a * rad, p + z * rad, q + z * rad * 0.62, q + a * rad * 0.62, a + z, c)
	if more > 0:
		for i in (2 if more < 3 else 3): _branch(q, (d + Vector3(r(-1, 1), r(-0.1, 0.7), r(-1, 1)) * 0.75).normalized(), long * r(0.6, 0.85), rad * 0.62, more - 1)

## Кладка от a до b: ряды камней вперевязку. ragged: насколько выщерблен верх.
func masonry(a: Vector2, b: Vector2, high := 1.7, thick := 0.75, ragged := 0.25, color: Variant = null) -> void:
	_skirts.append([a, b, thick])
	if not on: return
	var long := a.distance_to(b)
	var way := (b - a) / long
	var turn := Basis(Vector3.UP, -way.angle())
	const ROW := 0.46
	for row in ceili((high + ragged) / ROW):
		var y := row * ROW
		var x := -r(0.2, 0.7) if row % 2 == 1 else -r(0.0, 0.2)
		while x < long:
			var w := r(0.7, 1.2)
			var x0 := maxf(x, 0.0)
			var x1 := minf(x + w, long)
			x += w
			if x1 - x0 < 0.12: continue
			var p := a + way * (x0 + x1) * 0.5
			if row > 0 and (y + ROW * 0.5 > high + _noise.get_noise_2d(p.x * 3.0, p.y * 3.0) * ragged * 2.0 or rng.randf() < 0.02): continue
			var at := Vector3(p.x, y + ROW * 0.5 - 0.02, p.y)
			var c: Variant = color if color != null else tone(at, 0.12 if row == 0 else 0.0)
			stone(Transform3D(turn, at), Vector3((x1 - x0) * 0.975, ROW * 0.96, thick + r(-0.05, 0.05)), c)

## Колонна с основанием. Столкновение отдельно: BuiltArena.pillar().
func column(at: Vector2, rad := 0.62, high := 2.0, broken := true, color: Variant = null) -> void:
	if not on: return
	var p := Vector3(at.x, 0, at.y)
	stone(Transform3D(Basis(Vector3.UP, r(-0.1, 0.1)), p + Vector3.UP * 0.11), Vector3(rad * 2.7, 0.24, rad * 2.7), color)
	stone(Transform3D(Basis(Vector3.UP, r(-0.1, 0.1)), p + Vector3.UP * 0.30), Vector3(rad * 2.35, 0.16, rad * 2.35), color)
	var y := 0.36
	while y < high - 0.05:
		var h := minf(r(0.5, 0.62), high - y + 0.12)
		var last := y + h >= high - 0.05
		var slope := Vector3(r(-0.5, 0.5), 1, r(-0.5, 0.5)).normalized() if last and broken else Vector3.UP
		var c: Color = color if color != null else tone(p + Vector3.UP * y).lerp(tint("77756f"), 0.35)
		drum(Transform3D(Basis(Vector3.UP, r(0, 0.5)), p + Vector3(r(-0.02, 0.02), y, r(-0.02, 0.02))), rad * 0.98, rad * 0.96, h * 0.98, c, 12, true, slope)
		y += h
	if not broken: stone(Transform3D(Basis.IDENTITY, p + Vector3.UP * (y + 0.1)), Vector3(rad * 2.4, 0.24, rad * 2.4), color)
	for i in 6:
		var a := r(0, TAU)
		var d := rad * r(1.4, 2.1)
		var s := r(0.07, 0.17)
		rock(p + Vector3(sin(a) * d, s * 0.3, cos(a) * d), s)

## Жаровня на трёх ногах. Огонь и свет зажигает арена.
func brazier(at: Vector2) -> void:
	if not on: _fires += 1; return
	var p := Vector3(at.x, 0, at.y)
	var iron := tint("33343a")
	for k in 3:
		var a := TAU * k / 3.0 + 0.4
		stone(Transform3D(Basis(Vector3(cos(a), 0, -sin(a)), 0.18), p + Vector3(sin(a) * 0.2, 0.48, cos(a) * 0.2)), Vector3(0.05, 1.0, 0.05), iron, 0.005, 0.0)
	drum(Transform3D(Basis.IDENTITY, p + Vector3.UP * 0.9), 0.17, 0.36, 0.24, iron, 10)
	for k in 9: rock(p + Vector3(r(-0.2, 0.2), 1.14 + r(0, 0.05), r(-0.2, 0.2)), r(0.05, 0.09), tint("1d1512"))
	fire(p + Vector3.UP * 1.16)

## Отметка, где арена зажжёт огонь со светом. Больше шести на арену не ставь: каждый бросает тени.
func fire(at: Vector3) -> void:
	_fires += 1
	if not on: return
	var f := Node3D.new()
	f.name = "Fire_%d" % _fires
	f.position = at
	arena.add_child(f)

## Светящийся кристалл. light: сколько света вокруг, 0 без лампы.
func crystal(at: Vector3, high := 1.2, color := Color(0.25, 0.6, 1.0), light := 0.0) -> void:
	if not on: return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in rng.randi_range(4, 6):
		var h := high * (1.0 if k == 0 else r(0.35, 0.7))
		var rad := h * r(0.14, 0.19)
		var a := r(0, TAU)
		var tilt := Basis(Vector3(cos(a), 0, sin(a)), 0.05 if k == 0 else r(0.3, 0.7))
		var root := Vector3(-sin(a), 0, cos(a)) * (0.0 if k == 0 else high * 0.14)
		for i in 6:
			var u := Vector3(cos(TAU * i / 6), 0, sin(TAU * i / 6)) * rad
			var w := Vector3(cos(TAU * (i + 1) / 6), 0, sin(TAU * (i + 1) / 6)) * rad
			var up := Vector3.UP * h * 0.72
			for tri: Array in [[u * 0.7, w * 0.7, w + up], [u * 0.7, w + up, u + up], [u + up, w + up, Vector3.UP * h]]:
				var q: Array = tri.map(func(v: Vector3) -> Vector3: return root + tilt * v)
				var n := ((q[1] - q[0]) as Vector3).cross(q[2] - q[0]).normalized()
				if n.dot(tilt * (u + w)) < 0.0: n = -n
				else: q = [q[0], q[2], q[1]]
				st.set_normal(n)
				for v: Vector3 in q: st.add_vertex(v)
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color.lerp(Color.WHITE, 0.15)
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 0.28
	mat.roughness = 0.35
	m.material_override = mat
	m.position = at
	arena.add_child(m)
	if light <= 0.0: return
	var l := OmniLight3D.new()
	l.light_color = color.lerp(Color.WHITE, 0.2)
	l.light_energy = light
	l.omni_range = 3.0 + high * 2.0
	l.position = at + Vector3.UP * high * 0.7
	arena.add_child(l)

## Знамя на шесте. color: полотно.
func banner(at: Vector2, color := Color(0.45, 0.06, 0.05), turn := 0.0, high := 2.6) -> void:
	if not on: return
	var p := Vector3(at.x, 0, at.y)
	var b := Basis(Vector3.UP, deg_to_rad(turn))
	stone(Transform3D(b, p + Vector3.UP * high * 0.5), Vector3(0.07, high, 0.07), tint("3a2c20"), 0.01, 0.0)
	stone(Transform3D(b, p + Vector3.UP * (high - 0.12)), Vector3(1.0, 0.06, 0.06), tint("3a2c20"), 0.01, 0.0)
	var q := _at(p)
	var n := 5
	for i in n:
		var y0 := high - 0.16 - (high * 0.55) * i / n
		var y1 := high - 0.16 - (high * 0.55) * (i + 1) / n
		var z0 := 0.05 + 0.05 * sin(i * 1.3)
		var z1 := 0.05 + 0.05 * sin((i + 1) * 1.3)
		var w := 0.42
		_quad(q, p + b * Vector3(-w, y0, z0), p + b * Vector3(w, y0, z0), p + b * Vector3(w, y1, z1), p + b * Vector3(-w, y1, z1), b * Vector3.BACK, _vary(color, 0.1))
	_tri(q, p + b * Vector3(-0.42, high - 0.16 - high * 0.55, 0.05), p + b * Vector3(0.42, high - 0.16 - high * 0.55, 0.05), p + b * Vector3(0, high * 0.31, 0.06), b * Vector3.BACK, color)

## Дощатый мостки от a до b. Только картинка: пол там должен быть и так, ямы по бокам.
func boards(a: Vector2, b: Vector2, wide := 2.4, color := "5a4632") -> void:
	if not on: return
	var way := (b - a).normalized()
	var turn := Basis(Vector3.UP, -way.angle())
	var x := 0.0
	while x < a.distance_to(b):
		var w := r(0.26, 0.38)
		var p := a + way * (x + w * 0.5)
		stone(Transform3D(turn * Basis(Vector3.UP, r(-0.03, 0.03)), Vector3(p.x, 0.0, p.y)), Vector3(w * 0.93, 0.09, wide + r(-0.12, 0.12)), tint(color), 0.02)
		x += w

# ================================================================ пол
## Режет контур по ямам, лаве и местам без плит.
func _cut(shape: PackedVector2Array, gap := 0.0) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	for q in Geometry2D.intersect_polygons(shape, arena.outline): if not Geometry2D.is_polygon_clockwise(q): out.append(q)
	for hole in arena.pits + arena.pools + bare:
		var next: Array[PackedVector2Array] = []
		for q in out: for p in Geometry2D.clip_polygons(q, hole): if not Geometry2D.is_polygon_clockwise(p): next.append(p)
		out = next
	if gap <= 0.0: return out
	var small: Array[PackedVector2Array] = []
	for q in out: for p in Geometry2D.offset_polygon(q, -gap, Geometry2D.JOIN_MITER): if not Geometry2D.is_polygon_clockwise(p) and _area(p) > 0.04: small.append(p)
	return small

static func _area(p: PackedVector2Array) -> float:
	var s := 0.0
	for i in p.size(): s += p[i].cross(p[(i + 1) % p.size()])
	return absf(s) * 0.5

func _lay(shape: PackedVector2Array, color: Variant = null, dark := 0.0) -> void:
	if rng.randf() < missing: return
	for q in _cut(shape, 0.018):
		var parts: Array[PackedVector2Array] = [q]
		if rng.randf() < cracked and _area(q) > 0.6: parts = _crack(q)
		for p in parts:
			var c: Variant = color
			if c == null:
				var m := p[0].lerp(p[p.size() / 2], 0.5)
				c = tone(Vector3(m.x, 0, m.y)).lerp(Color.BLACK, dark)
			plate(p, r(-0.018, 0.012), c)

## Трещина: случайная прямая через плиту.
func _crack(q: PackedVector2Array) -> Array[PackedVector2Array]:
	var mid := Vector2.ZERO
	for p in q: mid += p / q.size()
	mid += Vector2(r(-0.12, 0.12), r(-0.12, 0.12))
	var way := Vector2.from_angle(r(0, TAU))
	var out: Array[PackedVector2Array] = []
	for s: float in [1.0, -1.0]:
		var n := way.orthogonal() * s
		var half := PackedVector2Array([mid - way * 9.0 + n * 0.012, mid + way * 9.0 + n * 0.012, mid + way * 9.0 + n * 9.0, mid - way * 9.0 + n * 9.0])
		if Geometry2D.is_polygon_clockwise(half): half.reverse()
		for p in Geometry2D.intersect_polygons(q, half): if _area(p) > 0.03: out.append(p)
	return out

func _floor() -> void:
	if floor_kind == "none": return
	if floor_kind == "rings": _rings(); return
	var box := _frame()
	var mid := box.get_center()
	var far := box.size.length() * 0.5
	var turn := deg_to_rad(floor_turn)
	if floor_kind == "rock": _wild(mid, far, turn); return
	var y := -far
	while y < far:
		var h := slab * r(0.72, 1.05)
		if floor_kind == "cobble": h = r(0.62, 0.85)
		elif floor_kind == "planks": h = r(0.34, 0.46)
		var x := -far - r(0.0, 2.0)
		while x < far:
			var w := slab * r(0.75, 1.35)
			if floor_kind == "cobble": w = r(0.6, 1.0)
			elif floor_kind == "planks": w = r(2.2, 4.0)
			var c := Vector2(x + w * 0.5, y + h * 0.5)
			x += w
			var p := mid + c.rotated(turn)
			if arena.outline.is_empty() or BuiltArena._to_poly(p, arena.outline) > maxf(w, h): continue
			var shape := PackedVector2Array()
			for q: Vector2 in [Vector2(-w, -h), Vector2(w, -h), Vector2(w, h), Vector2(-w, h)]: shape.append(mid + (c + q * 0.5 + Vector2(r(-0.02, 0.02), r(-0.02, 0.02))).rotated(turn))
			_lay(shape, _vary(tint("5a4632"), 0.18) if floor_kind == "planks" else null)
		y += h

## Кольца плит вокруг середины, как в первом дворе.
func _rings() -> void:
	var far := 0.0
	for p in arena.outline: far = maxf(far, p.distance_to(floor_mid))
	_lay(BuiltArena.ring_piece(floor_mid, 0.0, 1.5, 0.0, TAU, 24), null, 0.35)
	var r0 := 1.55
	while r0 < far:
		var r1 := r0 + (0.55 if r0 < 1.6 else slab * r(0.8, 0.95))
		var n := maxi(5, int(TAU * (r0 + r1) * 0.5 / (1.0 if r0 < 1.6 else slab)))
		var off := r(0, 1)
		for i in n:
			var a0 := (i + off) * TAU / n
			_lay(BuiltArena.ring_piece(floor_mid, r0, r1, a0, a0 + TAU / n, 3 + int(TAU / n * r1 / 0.9)), null, 0.25 if r0 < 1.6 else 0.0)
		r0 = r1

## Дикий камень: неровные многоугольники без рядов.
func _wild(mid: Vector2, far: float, turn: float) -> void:
	var n := ceili(far * 2.0 / slab) + 1
	var pts := {}
	for i in n + 1: for j in n + 1: pts[Vector2i(i, j)] = mid + (Vector2(i, j) * slab - Vector2.ONE * far + Vector2(r(-0.34, 0.34), r(-0.34, 0.34)) * slab).rotated(turn)
	for i in n:
		for j in n:
			var q := PackedVector2Array([pts[Vector2i(i, j)], pts[Vector2i(i + 1, j)], pts[Vector2i(i + 1, j + 1)], pts[Vector2i(i, j + 1)]])
			if BuiltArena._to_poly(q[0].lerp(q[2], 0.5), arena.outline) < slab: _lay(q)

# ================================================================ земля, обрывы, обломки
## Прямоугольник, в который влезает арена. holes: вместе с ямами, они бывают и за её краем.
func _frame(holes := false) -> Rect2:
	var box := Rect2(arena.outline[0], Vector2.ZERO)
	for p in arena.outline: box = box.expand(p)
	if holes: for q in arena.pits: for p in q: box = box.expand(p)
	return box

## Высота земли вокруг: под плитами и у обрывов ровно, за стеной холмы, у камеры вниз.
func ground_at(p: Vector2) -> float:
	var o := maxf(0.0, BuiltArena._to_poly(p, arena.outline) - 1.6)
	var y := 0.03 * _noise.get_noise_2d(p.x * 2.4, p.y * 2.4)
	var south := p.y > _frame().end.y - 5.0
	y += minf(o * 0.16, 3.2) * (0.6 + 0.9 * _noise.get_noise_2d(p.x * 0.36 + 70.0, p.y * 0.36)) * (-0.35 if south else 1.0) * hills
	for q in arena.pits + arena.pools: y *= smoothstep(3.0, 7.0, BuiltArena._to_poly(p, q))
	return y - 0.085

## Цвет земли: пятнами от голой до травы, под плитами темнее.
func _soil(p: Vector2) -> Color:
	var bald := 1.0 - clampf(_noise.get_noise_2d(p.x * 0.8, p.y * 0.8 + 30.0) + 0.55, 0.0, 1.0)
	var green := grass[0].lerp(grass[1], clampf(_noise.get_noise_2d(p.x * 0.45 + 50.0, p.y * 0.45) * 1.4 + 0.5, 0.0, 1.0))
	return green.lerp(dirt, bald * 0.8) if BuiltArena._to_poly(p, arena.outline) > -0.5 else dirt.lerp(green, 0.12)

func _earth(only_inside: bool) -> void:
	const STEP := 1.8
	var box := _frame().grow(1.5 if only_inside else 26.0)
	var nx := ceili(box.size.x / STEP)
	var ny := ceili(box.size.y / STEP)
	# узлы сдвинуты кто куда, чтобы земля не была в клетку
	var at := {}
	var c := {}
	for i in nx + 1:
		for j in ny + 1:
			var p := box.position + Vector2(i + r(-0.32, 0.32), j + r(-0.32, 0.32)) * STEP
			at[Vector2i(i, j)] = Vector3(p.x, ground_at(p), p.y)
			c[Vector2i(i, j)] = _vary(_soil(p), 0.07)
	for i in nx:
		for j in ny:
			var keys: Array[Vector2i] = [Vector2i(i, j), Vector2i(i + 1, j), Vector2i(i + 1, j + 1), Vector2i(i, j + 1)]
			var cell := PackedVector2Array()
			var mid := Vector2.ZERO
			for k in keys: cell.append(Vector2(at[k].x, at[k].z)); mid += cell[-1] * 0.25
			var inside := BuiltArena._to_poly(mid, arena.outline)
			if only_inside and inside > STEP: continue
			var near: Array = (arena.pits + arena.pools).filter(func(q: PackedVector2Array) -> bool: return BuiltArena._to_poly(mid, q) < STEP * 1.4)
			if near.is_empty() and not (only_inside and inside > -STEP * 1.4):
				var b := _at(Vector3(mid.x, 0, mid.y))
				var turn := (i + j) % 2
				for t: Array in ([[0, 1, 2], [0, 2, 3]] if turn == 0 else [[1, 2, 3], [1, 3, 0]]):
					_tri(b, at[keys[t[0]]], at[keys[t[1]]], at[keys[t[2]]], Vector3.UP, c[keys[t[0]]], c[keys[t[1]]], c[keys[t[2]]])
				continue
			var parts: Array[PackedVector2Array] = [cell]
			if only_inside: parts.assign(Geometry2D.intersect_polygons(cell, arena.outline))
			for hole: PackedVector2Array in near:
				var next: Array[PackedVector2Array] = []
				for q in parts: for p in Geometry2D.clip_polygons(q, hole): if not Geometry2D.is_polygon_clockwise(p): next.append(p)
				parts = next
			for q in parts:
				var tris := Geometry2D.triangulate_polygon(q)
				for k in range(0, tris.size(), 3):
					var v: Array[Vector3] = []
					for m in 3: v.append(Vector3(q[tris[k + m]].x, -0.085, q[tris[k + m]].y))
					_tri(_at(v[0]), v[0], v[1], v[2], Vector3.UP, _soil(q[tris[k]]), _soil(q[tris[k + 1]]), _soil(q[tris[k + 2]]))

## Обрыв вдоль контура вниз, внизу темнота. inward: смотрит внутрь контура (яма) или наружу (край острова).
func cliff(shape: PackedVector2Array, inward: bool, deep := 9.0, top := 0.0) -> void:
	if not on: return
	var side := (1.0 if inward else -1.0) * (-1.0 if Geometry2D.is_polygon_clockwise(shape) else 1.0)
	var line := PackedVector2Array()
	for i in shape.size():
		var a := shape[i]
		var b := shape[(i + 1) % shape.size()]
		var n := maxi(1, roundi(a.distance_to(b) / 1.3))
		for k in n: line.append(a.lerp(b, float(k) / n))
	var levels := [0.0, 0.45, 1.1, 2.0, 3.3, 5.2, deep]
	var rows: Array = []
	for d: float in levels:
		var row: Array[Vector3] = []
		for i in line.size():
			var out := ((line[(i + 1) % line.size()] - line[i - 1]).normalized().orthogonal()) * -side
			var p := line[i] + out * (r(-0.10, 0.22) + d * 0.035 if d > 0.0 else 0.0)
			row.append(Vector3(p.x, top - d + (r(-0.12, 0.12) if d > 0.0 else 0.0), p.y))
		rows.append(row)
	for k in levels.size() - 1:
		var dark := pow(clampf(1.0 - levels[k] / (deep * 0.62), 0.0, 1.0), 1.7)
		for i in line.size():
			var j := (i + 1) % line.size()
			var p: Vector3 = rows[k][i]
			var out2 := (line[j] - line[i]).normalized().orthogonal() * -side
			var c := tone(p, -0.05) * (0.12 + 0.80 * dark)
			c = c.lerp(dirt * dark, 0.3)
			_tri(_at(p), p, rows[k][j], rows[k + 1][j], Vector3(out2.x, 0.2, out2.y), _vary(c, 0.12))
			_tri(_at(p), p, rows[k + 1][j], rows[k + 1][i], Vector3(out2.x, 0.2, out2.y), _vary(c, 0.12))

## Бордюр из камней вдоль контура: край ямы или лавы виден сверху.
func kerb(shape: PackedVector2Array, outside := true, color: Variant = null, wild := false) -> void:
	if not on: return
	var side := (1.0 if outside else -1.0) * (-1.0 if Geometry2D.is_polygon_clockwise(shape) else 1.0)
	for i in shape.size():
		var a := shape[i]
		var b := shape[(i + 1) % shape.size()]
		var long := a.distance_to(b)
		var way := (b - a) / long
		var x := 0.0
		while x < long - 0.05:
			var w := minf(r(0.45, 0.85), long - x)
			var p := a + way * (x + w * 0.5) + way.orthogonal() * side * 0.16
			x += w
			if w < 0.15: continue
			var at := Vector3(p.x, 0.03, p.y)
			var c: Variant = color if color != null else tone(at)
			if wild: rock(at, r(0.17, 0.32), c, 0.6)
			else: stone(Transform3D(Basis(Vector3.UP, -way.angle() + r(-0.05, 0.05)), at), Vector3(w * 0.95, 0.20 + r(-0.03, 0.05), 0.34), c)

func _scatter() -> void:
	for q: Array in _skirts:
		var a: Vector2 = q[0]
		var b: Vector2 = q[1]
		var way := (b - a).normalized()
		for i in int(a.distance_to(b) * 1.6 * rubble):
			var p := a.lerp(b, rng.randf()) + way.orthogonal() * ((q[2] as float) * 0.5 + absf(rng.randfn(0.1, 0.22))) * (1.0 if rng.randf() < 0.5 else -1.0)
			if _hole(p, 0.1): continue
			var s := r(0.05, 0.2)
			rock(Vector3(p.x, s * 0.25, p.y), s)
		for i in int(a.distance_to(b) * 2.0 * tufts):
			var p := a.lerp(b, rng.randf()) + way.orthogonal() * ((q[2] as float) * 0.5 + absf(rng.randfn(0.1, 0.45))) * (1.0 if rng.randf() < 0.5 else -1.0)
			if not _hole(p, 0.25): tuft(Vector3(p.x, -0.02, p.y), r(0.8, 1.5))
	if around != "earth": return
	var box := _frame()
	var spot := func(lo: float, hi: float) -> Vector2:
		for i in 20:
			var p := box.get_center() + Vector2(r(-1, 1), r(-1, 1)) * (box.size * 0.5 + Vector2.ONE * hi)
			var d := BuiltArena._to_poly(p, arena.outline)
			if d > lo and d < hi and not _hole(p, 0.6) and off.all(func(q: Vector3) -> bool: return p.distance_to(Vector2(q.x, q.z)) > q.y): return p
		return Vector2.INF
	for i in rocks:
		var p: Vector2 = spot.call(1.4, 11.0)
		if p != Vector2.INF: var s := r(0.2, 0.9); rock(Vector3(p.x, ground_at(p) + s * 0.15, p.y), s)
	for i in int(260 * tufts):
		var p: Vector2 = spot.call(1.0, 12.0)
		if p != Vector2.INF: tuft(Vector3(p.x, ground_at(p), p.y), r(0.8, 1.6))
	for i in trees:
		var p: Vector2 = spot.call(3.5, 13.0)
		# деревья южнее арены закрыли бы бой от камеры
		if p != Vector2.INF and p.y < box.end.y - 3.0: tree(Vector3(p.x, ground_at(p), p.y))

func _hole(p: Vector2, spare: float) -> bool: return (arena.pits + arena.pools).any(func(q: PackedVector2Array) -> bool: return BuiltArena._to_poly(p, q) < spare)

## Всё, что зависит от арены целиком, и сборка сеток. Зовёт арена после build().
func finish() -> void:
	if not on: return
	_floor()
	if around == "earth": _earth(false)
	elif around != "own":                                              # own: землю рисует сама карта
		_earth(true)
		cliff(arena.outline, false, 9.0 if around == "abyss" else 2.4, -0.05)
	for p in arena.pits: cliff(p, true); kerb(p)
	for p in arena.pools: cliff(p, true, 0.8, -0.02); kerb(p, true, (stones[2] * 0.42), true)
	_scatter()
	if around == "lava" or around == "abyss" or not arena.pits.is_empty(): _bottom()
	var m := Fx.mat(SH_STONE)
	sheet = m
	for b: Batch in _batches.values():
		if b.v.is_empty(): continue
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = b.v
		arr[Mesh.ARRAY_NORMAL] = b.n
		arr[Mesh.ARRAY_COLOR] = b.c
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var i := MeshInstance3D.new()
		i.mesh = mesh
		i.material_override = m
		arena.add_child(i)
	_batches.clear()

## Всё, что нарисовано, одной сеткой: для отдельной вещи, которую двигают. Цвета для шейдера бойцов, а не камня.
func mesh() -> ArrayMesh:
	var out := ArrayMesh.new()
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	var all := Batch.new()
	for b: Batch in _batches.values():
		all.v.append_array(b.v)
		all.n.append_array(b.n)
		for c in b.c: all.c.push_back(Color(c.linear_to_srgb(), 1.0))
	_batches.clear()
	if all.v.is_empty(): return out
	arr[Mesh.ARRAY_VERTEX] = all.v
	arr[Mesh.ARRAY_NORMAL] = all.n
	arr[Mesh.ARRAY_COLOR] = all.c
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return out

## Дно: море лавы или чернота.
func _bottom() -> void:
	var box := _frame(true)
	var q := PlaneMesh.new()
	q.size = box.size + Vector2.ONE * (90.0 if around != "earth" else 2.0)
	var i := MeshInstance3D.new()
	i.mesh = q
	i.position = Vector3(box.get_center().x, -1.9 if around == "lava" else -8.6, box.get_center().y)
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if around == "lava": i.material_override = Fx.mat(preload("res://assets/shaders/lava.gdshader"))
	else:
		var black := StandardMaterial3D.new()
		black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		black.albedo_color = Color(0.004, 0.005, 0.008)
		i.material_override = black
	arena.add_child(i)
