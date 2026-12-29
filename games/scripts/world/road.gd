class_name Road
extends RefCounted
## Дорога от телеги до деревни: полоса луга с тропой, по краям камни и кусты. На ней засада гоблинов, костёр солдат и камни, у которых герой начинает заново.
## Только рисует и ставит вещи. Кто где стоит, записано в maps/world.gd (BANDS, RESTS), как они себя ведут, в bands.gd.

const FROM := 77.0
const TO := 182.0
const VEIN := Color(0.22, 0.58, 1.0)

var map: OpenWorld
var kit: MapKit
var stones := {}                      ## номер места в RESTS: камень

## Камень с синими прожилками. Пока герой до него не дошёл, жилы едва тлеют.
class Waystone extends Node3D:
	var lit := false
	var _k := 0.0
	var _t := 0.0
	var _mat: StandardMaterial3D
	var _lamp: OmniLight3D
	func light(yes: bool) -> void: lit = yes
	func _process(dt: float) -> void:
		if _mat == null: return
		_t += dt
		_k = move_toward(_k, 1.0 if lit else 0.0, dt / 0.8)
		var beat := 1.0 + 0.10 * sin(_t * 1.7)
		_mat.emission_energy_multiplier = lerpf(0.35, 2.2 * beat, _k)
		_lamp.light_energy = lerpf(0.15, 1.5 * beat, _k)

func _init(m: OpenWorld) -> void:
	map = m
	kit = m.kit

## Полоса, по которой ходят. У деревни сужается к воротам.
static func shape() -> PackedVector2Array:
	var top := PackedVector2Array([Vector2(74.0, -46.6)])
	var low := PackedVector2Array([Vector2(74.0, -37.6)])
	for i in 13:
		var x := 81.0 + 7.4 * i
		top.append(Vector2(x, -49.6 + 0.9 * sin(i * 2.1) + 0.5 * sin(i * 4.7)))
		low.append(Vector2(x + 2.0, -34.6 + 0.8 * sin(i * 1.7 + 1.0) + 0.5 * sin(i * 5.3)))
	top.append_array(PackedVector2Array([Vector2(177.0, -46.4), Vector2(184.6, -45.0)]))
	low.append_array(PackedVector2Array([Vector2(177.5, -37.8), Vector2(184.6, -39.0)]))
	low.reverse()
	top.append_array(low)
	return top

func build() -> void:
	_ambush()
	_fire()
	for i in OpenWorld.RESTS.size(): if OpenWorld.RESTS[i].stone != Vector2.INF: stones[i] = _stone(OpenWorld.RESTS[i].stone)
	for q: Array in [[Vector2(84.6, -38.4), 0.8], [Vector2(118.5, -46.8), 1.0], [Vector2(122.4, -37.4), 0.75], [Vector2(136.6, -37.0), 0.9], [Vector2(158.4, -46.2), 0.9], [Vector2(163.6, -37.8), 0.8], [Vector2(171.8, -46.0), 0.7]]: map.boulder(q[0], q[1])
	for q: Vector2 in [Vector2(98.4, -47.6), Vector2(126.8, -47.4), Vector2(154.6, -47.8)]: map.solid_round(q, 0.45); map._leafy(BuiltArena.v3(q, -0.1), 1.25, true)
	if not kit.on: return
	_edges()
	_meadow()

# ------------------------------------------------------------ засада
## Кусты по обе стороны тропы, гоблины сидят прямо в них, поэтому сквозь кусты можно пройти. На самой тропе брошенный груз, чтобы герой загляделся.
func _ambush() -> void:
	if kit.on:
		for q in OpenWorld.AMBUSH_FOES:
			for d: Array in [[Vector2(0, 0.1), 0.8], [Vector2(0.65, 0.25), 0.5], [Vector2(-0.6, -0.1), 0.55]]: map._bush(BuiltArena.v3(q + d[0]), d[1], ["c96f8e", "e8e2c4"])
		# такие же пустые, чтобы эти не выделялись
		for q: Vector2 in [Vector2(96.4, -38.6), Vector2(88.4, -46.8), Vector2(114.6, -46.4), Vector2(116.2, -38.0), Vector2(133.6, -47.0)]: map._bush(BuiltArena.v3(q), 0.8, ["c96f8e", "e8e2c4"]); map._bush(BuiltArena.v3(q + Vector2(0.6, 0.2)), 0.5, ["e8e2c4"])
	map._crate(OpenWorld.AMBUSH + Vector2(1.6, -1.0), 0.75, 18.0)
	map._crate(OpenWorld.AMBUSH + Vector2(2.5, -0.5), 0.55, -31.0)
	if not kit.on: return
	for q: Array in [[Vector2(0.9, -0.3), 0.30], [Vector2(1.9, 0.3), 0.26]]:
		var at: Vector2 = OpenWorld.AMBUSH + q[0]
		kit.rock(BuiltArena.v3(at, q[1] * 0.45), q[1], MapKit.tint("8a7450"), 0.85)
		kit.drum(Transform3D(Basis.IDENTITY, BuiltArena.v3(at, q[1])), 0.08, 0.13, 0.12, MapKit.tint("6d5a3c"), 6)

# ------------------------------------------------------------ костёр солдат
func _fire() -> void:
	var o := OpenWorld.FIRE
	map.lows.append([o - Vector2(0.3, 0), o + Vector2(0.3, 0), 0.9])
	map._shape(map._low_body, Vector3(0.95, BuiltArena.TALL, 0.95), o, 0.0)
	map._crate(o + Vector2(3.9, -1.9), 0.8, 12.0); map._crate(o + Vector2(4.5, -1.0), 0.65, -20.0)
	map._barrel(o + Vector2(3.2, -2.9)); map._barrel(o + Vector2(-2.6, -3.2))
	map._hay(o + Vector2(-3.4, -2.6), 14.0)
	map._tent(o + Vector2(0.4, -4.3), 0.0)
	if not kit.on: return
	for i in 11: kit.rock(BuiltArena.v3(o + Vector2.from_angle(TAU * i / 11.0) * 0.62, 0.05), kit.r(0.12, 0.18), MapKit.tint("4a4a4e"))
	for i in 5:
		var d := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 5.0)
		map._log(BuiltArena.v3(o) + d * 0.42, BuiltArena.v3(o) - d * 0.06 + Vector3.UP * 0.5, 0.06, "3a2a1e", 6)
	kit.fire(BuiltArena.v3(o, 0.28))
	for q: Array in [[Vector2(-1.9, 0.5), 75.0], [Vector2(1.2, 1.5), -28.0]]:
		var at: Vector2 = o + q[0]
		var way := Vector2.from_angle(deg_to_rad(q[1])) * 0.7
		map._log(BuiltArena.v3(at - way, 0.17), BuiltArena.v3(at + way, 0.17), 0.19, "4b3829", 8)
	# копья составлены шалашиком
	for i in 4:
		var d := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 4.0 + 0.4)
		var at := BuiltArena.v3(o + Vector2(-3.7, -0.3))
		map._log(at + d * 0.5, at - d * 0.14 + Vector3.UP * 2.0, 0.028, "5d4530", 5)
		kit.drum(Transform3D(Basis(Quaternion(Vector3.UP, (Vector3.UP * 2.0 - d * 0.64).normalized())), at - d * 0.14 + Vector3.UP * 2.0), 0.06, 0.005, 0.24, MapKit.tint("9aa0a8"), 4)

# ------------------------------------------------------------ камень с прожилками
func _stone(at: Vector2) -> Waystone:
	var w := Waystone.new()
	w.position = BuiltArena.v3(at)
	map.add_child(w)
	map.solid_round(at, 0.62)
	if not kit.on: return w
	const SIDES := 7
	var rows: Array = []
	for k in 6:
		var t := k / 5.0
		var row: Array[Vector3] = []
		for i in SIDES: row.append(Vector3(at.x + 0.10 * t, t * 2.0 - 0.1, at.y - 0.06 * t) + Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + 0.12 * k) / SIDES) * lerpf(0.66, 0.40, t * t) * kit.r(0.9, 1.1))
		rows.append(row)
	var top := Vector3(at.x + 0.16, 2.12, at.y - 0.08)
	rows.append(range(SIDES).map(func(_i: int) -> Vector3: return top))
	map.art._skin(rows, MapKit.tint("5f6672"), 99.0)
	for i in 6: kit.rock(BuiltArena.v3(at + Vector2.from_angle(TAU * i / 6.0 + 0.3) * kit.r(0.75, 0.95), 0.04), kit.r(0.12, 0.26), MapKit.tint("666d78"))
	# жилы бегут по граням снизу вверх и ветвятся; лежат на самой грани
	var on_face := func(a: float, y: float) -> Vector3:
		var k := clampi(int(y * 5.0), 0, 4)
		var f := y * 5.0 - k
		var i := posmod(floori(a), SIDES)
		var u := a - floorf(a)
		var p: Vector3 = (rows[k][i] as Vector3).lerp(rows[k][(i + 1) % SIDES], u).lerp((rows[k + 1][i] as Vector3).lerp(rows[k + 1][(i + 1) % SIDES], u), f)
		return p - w.position + Vector3(p.x - at.x, 0, p.z - at.y).normalized() * 0.022
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var vein := func(a: float, y: float, lean: float, steps: int, thick: float) -> void:
		var last: Vector3 = on_face.call(a, y)
		for s in steps:
			a += lean + kit.r(-0.16, 0.16)
			y = minf(y + kit.r(0.06, 0.12), 0.99)
			var next: Vector3 = on_face.call(a, y)
			var out := Vector3(last.x, 0.0, last.z).normalized()
			var side := (next - last).cross(out).normalized() * thick * lerpf(1.0, 0.35, float(s) / steps)
			for p: Vector3 in [last - side, last + side, next + side, last - side, next + side, next - side]: st.set_normal(out); st.add_vertex(p)
			last = next
	for i in SIDES:
		vein.call(i + kit.r(0.2, 0.8), kit.r(0.04, 0.12), kit.r(-0.05, 0.05), 9, 0.030)
		vein.call(i + kit.r(0.2, 0.8), kit.r(0.25, 0.5), kit.r(-0.22, 0.22), 4, 0.018)
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	w._mat = StandardMaterial3D.new()
	w._mat.albedo_color = Color(0.05, 0.12, 0.25)
	w._mat.emission_enabled = true
	w._mat.emission = VEIN
	w._mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.material_override = w._mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	w.add_child(m)
	w._lamp = OmniLight3D.new()
	w._lamp.light_color = VEIN
	w._lamp.omni_range = 4.0
	w._lamp.position = Vector3(0, 1.1, 1.0)
	w.add_child(w._lamp)
	return w

# ------------------------------------------------------------ края и луг
## Вдоль края, за который не пройти, лежат камни: к камере низкие, дальние повыше.
func _edges() -> void:
	var line := map.outline
	for i in line.size():
		var a := line[i]
		var b := line[(i + 1) % line.size()]
		if minf(a.x, b.x) < FROM - 4.0 or maxf(a.x, b.x) > TO + 3.0: continue
		var way := (b - a).normalized()
		var out := way.orthogonal()
		if Geometry2D.is_point_in_polygon((a + b) * 0.5 + out * 0.2, line): out = -out
		var x := kit.r(0.0, 0.5)
		while x < a.distance_to(b):
			var near := out.y > 0.0
			var s := kit.r(0.25, 0.5) if near else kit.r(0.4, 0.95)
			var p := a + way * x + out * (s * 0.7 + kit.r(0.0, 0.25))
			if kit.rng.randf() < 0.18: map._bush(BuiltArena.v3(p + out * 0.3), kit.r(0.35, 0.55) if near else kit.r(0.5, 0.8), ["c96f8e", "e8e2c4"])
			else: kit.rock(BuiltArena.v3(p, s * 0.25), s, map.art.pick(Land.CLIFF))
			x += s * kit.r(1.3, 2.3)

func _meadow() -> void:
	for i in 4600:
		var p := Vector2(kit.r(FROM, TO + 1.0), kit.r(-62.0, -27.0))
		var o := BuiltArena._to_poly(p, map.outline_at(p.x))
		if map.path_at(p) < 1.1 or p.distance_to(OpenWorld.FIRE) < 1.5: continue
		var y := map.art.height(p, o, 99.0) if o > 0.0 else -0.05
		var patchy := kit._noise.get_noise_2d(p.x * 1.1 + 15.0, p.y * 1.1)
		if i % 3 == 0 and patchy > -0.05:
			var c := MapKit.tint(["e8e2c4", "e3c04a", "c96f8e", "8f86d6"][int(absf(kit._noise.get_noise_2d(p.x * 0.5, p.y * 0.5 + 90.0)) * 14.0) % 4])
			for k in 3: map._spray(BuiltArena.v3(p + Vector2(kit.r(-0.4, 0.4), kit.r(-0.4, 0.4)), y), kit.r(0.6, 1.0), c)
		else: for k in 2: kit.tuft(BuiltArena.v3(p + Vector2(kit.r(-0.3, 0.3), kit.r(-0.3, 0.3)), y - 0.02), kit.r(0.8, 1.6))
	for i in 60:
		var p := Vector2(kit.r(FROM + 3.0, TO - 2.0), kit.r(-64.0, -53.0))
		var y := map.art.height(p, BuiltArena._to_poly(p, map.outline_at(p.x)), 99.0)
		if i % 3 == 0: map._leafy(BuiltArena.v3(p, y - 0.2), kit.r(1.0, 1.6))
		elif i % 3 == 1: map._bush(BuiltArena.v3(p, y), kit.r(0.4, 0.8), ["c96f8e", "e8e2c4"])
		else: kit.rock(BuiltArena.v3(p, y + 0.1), kit.r(0.35, 1.0), map.art.pick(Land.CLIFF))
