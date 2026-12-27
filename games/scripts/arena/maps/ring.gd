extends BuiltArena
## Круг над бездной: каменный круг сорвался с места и парит, четыре цепи не дают ему улететь.
## Чистая дуэль вблизи: ни стен, ни укрытий. Снаряды улетают за край, тело край не пускает.

const R := 8.8
const SLATE: Array[String] = ["3b4654", "414d5c", "36414e"]
const LIGHT: Array[String] = ["7d8997", "85919f", "76828f"]
const BRASS := "74633f"
const IRON := "39404a"
const GLOW := Color(0.30, 0.72, 1.0)
## Облака в пропасти медленно плывут под кругом. glow: свечение тумана у края круга.
const MIST := "shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 color : source_color;
uniform float opacity;
uniform float glow;
uniform float seed;
varying vec3 world;
void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = world.xz + seed;
	float r = length(world.xz);
	float a = texture(noise_tex, p * 0.013 + TIME * vec2(0.0022, 0.0010)).r;
	float b = texture(noise_tex, p * 0.037 + TIME * vec2(-0.0016, 0.0028)).a;
	float n = smoothstep(0.30, 0.90, a * 0.6 + b * 0.5);
	float halo = glow * exp(-pow((r - 8.5) / 3.6, 2.0)) * (0.35 + 0.65 * n);
	ALBEDO = color * (0.55 + 0.6 * n + halo);
	ALPHA = clamp(n * opacity + halo * 0.30, 0.0, 1.0) * (1.0 - smoothstep(22.0, 42.0, r));
}"

## У плиты, обрезанной узором, бывает край короче фаски, и тогда MapKit.plate теряет её верх. Такие точки и острые иглы убираем.
class Tidy extends MapKit:
	func plate(shape: PackedVector2Array, y := 0.0, color: Variant = null, bevel := 0.03, deep := 0.16) -> void:
		var ok := PackedVector2Array()
		for i in shape.size():
			var was := shape[i] - shape[i - 1]
			if was.length() > bevel * 3.0 and absf(was.angle_to(shape[(i + 1) % shape.size()] - shape[i])) < 3.0: ok.append(shape[i])
		super(ok, y, color, bevel, deep)

func _init() -> void: kit = Tidy.new()

func mood() -> Dictionary:
	return {sky = Color(0.03, 0.045, 0.075), ambient = Color(0.52, 0.64, 0.86), ambient_energy = 0.60, fog = Color(0.09, 0.145, 0.22), fog_density = 0.014, moon = Color(0.84, 0.91, 1.0), moon_energy = 1.3, moon_from = Vector2(-50, 38)}

func build() -> void:
	kit.look("pale")
	kit.stones.assign(["5f6976", "66707d", "58626f", "6d7683", "616b79"].map(MapKit.tint))
	kit.around = "abyss"
	kit.floor_kind = "none"
	kit.tufts = 0.0
	outline = ring_piece(Vector2.ZERO, 0.0, R, 0.0, TAU, 40)
	hero_at = Vector3(0, 0, 5.4)
	foe_at = Vector3(0, 0, -5.0)
	spots = [Vector3(0, 0, -5.0), Vector3(-3.0, 0, -4.6), Vector3(3.0, 0, -4.6), Vector3(-5.6, 0, -2.6), Vector3(5.6, 0, -2.6), Vector3(-1.7, 0, -7.2), Vector3(1.7, 0, -7.2), Vector3(-4.6, 0, -6.0), Vector3(4.6, 0, -6.0), Vector3(-7.4, 0, -0.6), Vector3(7.4, 0, -0.6), Vector3(0, 0, -2.6)]
	if not kit.on: return
	_pattern()
	_crown()
	_chains()
	_gate()
	_shards()
	_clouds()

static func _at(a: float, r := 1.0) -> Vector2: return Vector2.from_angle(a) * r
static func _hue(from: Array[String], rng_: RandomNumberGenerator) -> Color: return MapKit.tint(from[rng_.randi() % from.size()])

# ================================================================ узор пола
## Плита с зазором вокруг. lift: насколько выше соседей.
func _slab(shape: PackedVector2Array, color: Color, lift := 0.0, gap := 0.018) -> void:
	for q in Geometry2D.offset_polygon(shape, -gap, Geometry2D.JOIN_MITER): kit.plate(q, lift + kit.r(-0.012, 0.008), color, 0.025)

## Кольцо из n плит.
func _band(r0: float, r1: float, n: int, from: Array[String], shift := 0.0) -> void:
	for i in n:
		var a := (i + shift) * TAU / n
		kit._lay(ring_piece(Vector2.ZERO, r0, r1, a, a + TAU / n, 2 + ceili(TAU / n * r1 / 0.8)), _hue(from, kit.rng) if not from.is_empty() else null)

## Восьмиконечная звезда: у каждого луча светлая и тёмная грань, поэтому она кажется объёмной.
func _pattern() -> void:
	var star := PackedVector2Array()
	for i in 16: star.append(_at(TAU * i / 16.0, 2.7 if i % 2 == 1 else (6.3 if i % 4 == 0 else 4.9)))
	kit.bare.append(star)
	kit.missing = 0.0
	kit.cracked = 0.16
	for q: Array in [[1.5, 2.3, 12], [2.3, 3.25, 16], [3.25, 4.25, 20], [4.25, 5.3, 24], [5.3, 6.32, 28]]: _band(q[0], q[1], q[2], [], 0.5)
	for i in 8:
		var a := TAU * i / 8.0
		var tip := 6.3 if i % 2 == 0 else 4.9
		for s: float in [-1.0, 1.0]:
			var half := PackedVector2Array([_at(a, 1.5), _at(a, tip), _at(a + s * TAU / 16.0, 2.7), _at(a + s * TAU / 16.0, 1.5)])
			# грань разрезана поперёк на плиты
			var cuts := [0.0, 2.55, 3.7, 4.9, 7.0]
			for k in 4:
				var way := _at(a)
				var side := way.orthogonal() * 4.0
				for p in Geometry2D.intersect_polygons(half, PackedVector2Array([way * cuts[k] - side, way * cuts[k + 1] - side, way * cuts[k + 1] + side, way * cuts[k] + side])):
					if MapKit._area(p) > 0.03: _slab(p, _hue(LIGHT if s > 0.0 else SLATE, kit.rng))
	# середина, пояс рун, внешнее кольцо и латунные ободки
	_slab(ring_piece(Vector2.ZERO, 0.0, 1.33, 0.0, TAU, 32), MapKit.tint(SLATE[2]))
	for q: Array in [[1.34, 1.48, 16], [6.36, 6.48, 48], [7.32, 7.42, 56]]:
		for i in q[2]: _slab(ring_piece(Vector2.ZERO, q[0], q[1], TAU * i / q[2], TAU * (i + 1) / q[2], 3), MapKit.tint(BRASS), 0.012, 0.004)
	_band(6.5, 7.3, 32, SLATE)
	_band(7.44, R, 30, [])
	_runes()

## Руны на поясе и знак в середине: тонкие светящиеся штрихи. Каждая из прямой черты и двух-трёх веток.
func _runes() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var line := func(a: Vector2, b: Vector2, wide: float) -> void:
		var side := (b - a).normalized().orthogonal() * wide * 0.5
		var q := [a + side, b + side, b - side, a - side]
		for i: int in [0, 1, 2, 0, 2, 3, 0, 2, 1, 0, 3, 2]: st.add_vertex(v3(q[i], 0.022))
	for i in 16:
		var a := TAU * (i * 2 + 0.5) / 32.0
		var way := _at(a)
		var side := way.orthogonal()
		var put := func(x: float, y: float) -> Vector2: return way * (6.9 + y * 0.27) + side * x * 0.24
		line.call(put.call(0, -1), put.call(0, 1), 0.045)
		for k in kit.rng.randi_range(2, 3):
			var y := kit.r(-0.7, 0.9)
			var s := 1.0 if kit.rng.randf() < 0.5 else -1.0
			line.call(put.call(0, y), put.call(s * 0.9, clampf(y + (0.7 if kit.rng.randf() < 0.5 else -0.7), -1.0, 1.0)), 0.045)
	for i in 8:
		line.call(_at(TAU * i / 8.0, 0.95), _at(TAU * (i + 3) / 8.0, 0.95), 0.04)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = GLOW * 0.9
	_mesh(st.commit(), m)

func _mesh(what: Mesh, look_: Material, at := Vector3.ZERO) -> void:
	var i := MeshInstance3D.new()
	i.mesh = what
	i.material_override = look_
	i.position = at
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(i)

# ================================================================ край
## Венец за краем: карниз и зубцы, у камеры ниже. Тело сюда не заходит.
func _crown() -> void:
	const N := 40
	for i in N:
		var a := TAU * i / N
		kit.plate(ring_piece(Vector2.ZERO, R + 0.01, R + kit.r(0.50, 0.62), a + 0.003, a + TAU / N - 0.003, 3), kit.r(0.02, 0.06), null, 0.05, 0.5)
		if i % 2 == 1 or absf(angle_difference(a, -PI * 0.5)) < 0.36 or absf(sin(a * 2.0)) > 0.97: continue
		var south := clampf(sin(a) + 0.2, 0.0, 1.0)
		var h := lerpf(0.62, 0.34, south) * (kit.r(0.3, 0.6) if kit.rng.randf() < 0.25 else kit.r(0.9, 1.1))
		kit.stone(Transform3D(Basis(Vector3.UP, -a - TAU / N * 0.5 + PI * 0.5 + kit.r(-0.05, 0.05)), v3(_at(a + TAU / N * 0.5, R + 0.30), h * 0.5)), Vector3(0.95, h, 0.42), null, 0.06)
	# скала под кругом: кусок, вырванный из земли
	for i in 34:
		var s := kit.r(0.9, 1.9)
		var y := kit.r(-4.2, -0.9)
		kit.rock(v3(_at(TAU * (i + kit.r(-0.4, 0.4)) / 34.0, R - 0.3 + y * 0.35), y - s * 0.4), s, (kit.stones[2] * 0.55).lerp(kit.dirt, 0.2), 0.9)

## Цепи уходят вниз, в туман. Держатся за железные скобы на венце. Северо-восточная уже лопнула.
func _chains() -> void:
	for i in 4:
		var a := PI * 0.25 + PI * 0.5 * i + 0.04
		var way := v3(_at(a))
		var t := Transform3D(Basis(Vector3.UP, -a + PI * 0.5), way * (R + 0.72))
		kit.stone(t * Transform3D(Basis.IDENTITY, Vector3(0, -0.10, 0)), Vector3(1.9, 0.70, 1.45), null, 0.08)
		for s: float in [-1.0, 1.0]:
			kit.stone(t * Transform3D(Basis.IDENTITY, Vector3(s * 0.52, -0.08, 0.03)), Vector3(0.22, 0.78, 1.52), MapKit.tint(IRON), 0.03, 0.0)
			kit.stone(t * Transform3D(Basis.IDENTITY, Vector3(s * 0.26, 0.10, 0.95)), Vector3(0.20, 0.24, 0.62), MapKit.tint(IRON), 0.04, 0.0)
		kit.stone(t * Transform3D(Basis.IDENTITY, Vector3(0, 0.10, 1.2)), Vector3(0.80, 0.24, 0.22), MapKit.tint(IRON), 0.04, 0.0)
		var was := way * (R + 1.75) + Vector3.UP * 0.12
		for k in (16 if i < 3 else 6):
			var q := (k + 1) / 16.0
			var p := way * (R + 1.75 + 11.0 * q) + Vector3.UP * (0.12 - 9.0 * q + 2.4 * q * (1.0 - q))
			if i == 3: p = way * (R + 1.75 + 1.5 * sin(minf(k + 1.0, 4.0) * 0.4)) + Vector3.UP * (0.3 - 0.62 * k)
			_link(was, p, k % 2 == 0)
			was = p

## Звено цепи: четыре бруса. Чуть повёрнуто, как висит настоящая цепь.
func _link(a: Vector3, b: Vector3, on_side: bool) -> void:
	var way := (b - a).normalized()
	var t := Transform3D(Basis.looking_at(way, Vector3.UP if absf(way.y) < 0.9 else Vector3.BACK) * Basis(Vector3.BACK, (PI * 0.5 if on_side else 0.0) + kit.r(0.08, 0.25)), (a + b) * 0.5)
	var long := a.distance_to(b) * 1.3
	for s: float in [-1.0, 1.0]:
		kit.stone(t * Transform3D(Basis.IDENTITY, Vector3(s * 0.25, 0, 0)), Vector3(0.18, 0.18, long - 0.1), MapKit.tint(IRON), 0.05, 0.0)
		kit.stone(t * Transform3D(Basis.IDENTITY, Vector3(0, 0, s * (long * 0.5 - 0.09))), Vector3(0.52, 0.18, 0.18), MapKit.tint(IRON), 0.05, 0.0)

# ================================================================ снаружи
## Врата на севере: арка разбита, её камни висят в воздухе, за ней плиты моста, который вёл сюда.
func _gate() -> void:
	const Z := -9.75
	for s: float in [-1.0, 1.0]:
		kit.stone(Transform3D(Basis.IDENTITY, Vector3(s * 2.2, -0.1, Z)), Vector3(1.5, 0.6, 1.5), null, 0.08)
		for k in (4 if s < 0.0 else 2): kit.stone(Transform3D(Basis(Vector3.UP, kit.r(-0.06, 0.06)), Vector3(s * 2.2, 0.52 + k * 0.62, Z)), Vector3(0.95, 0.6, 0.95), null, 0.06)
	for k in 9:
		var a := PI - PI * (k + 0.5) / 9.0
		var off := maxf(0.0, k - 3.0)
		var loose := Vector3(kit.r(-0.1, 0.2) * off, kit.r(-0.05, 0.14) * off, kit.r(-0.14, 0.05) * off)
		if k == 7: continue
		kit.stone(Transform3D(Basis(Vector3.BACK, a - PI * 0.5) * Basis.from_euler(loose * 0.8), Vector3(cos(a) * 2.2, 2.72 + sin(a) * 2.2, Z) + loose), Vector3(0.80, 0.62, 0.85), null, 0.06)
	for q: Vector3 in [Vector3(2.5, 2.0, Z - 0.2), Vector3(2.0, 2.75, Z + 0.1)]: kit.stone(Transform3D(Basis.from_euler(Vector3(kit.r(-0.4, 0.4), kit.r(0, 1), kit.r(-0.4, 0.4))), q), Vector3(0.9, 0.55, 0.9), null, 0.06)
	for k in 6:
		var far := float(k)
		kit.stone(Transform3D(Basis.from_euler(Vector3(kit.r(-0.05, 0.05), kit.r(-0.08, 0.08), kit.r(-0.05, 0.05)) * (1.0 + far)), Vector3(kit.r(-0.15, 0.15) * far, -0.2 - 0.12 * far * far, Z - 1.6 - 1.75 * far)), Vector3(2.7, 0.42, 1.35), null, 0.07)

## Скальный клин под парящим куском. at: середина верха.
func _wedge(at: Vector3, r: float, deep: float) -> void:
	var c := (kit.stones[2] * 0.62).lerp(kit.dirt, 0.25)
	var spin := Basis(Vector3.UP, kit.r(0, TAU))
	var slip := Vector3(kit.r(-0.15, 0.15), 0, kit.r(-0.15, 0.15)) * r
	kit.drum(Transform3D(spin, at + slip + Vector3.DOWN * deep * 0.5), r * 0.58, r, deep * 0.5, c, 8)
	kit.drum(Transform3D(spin, at + slip * 2.0 + Vector3.DOWN * deep), r * 0.08, r * 0.6, deep * 0.52, c * 0.7, 7)
	for i in 4:
		var a := kit.r(0, TAU)
		kit.rock(at + v3(_at(a, r * 0.75), -deep * kit.r(0.12, 0.4)), r * kit.r(0.28, 0.45), c * kit.r(0.8, 1.1), 1.0)

## Обломок внешнего кольца: такие же плиты дугой, латунный ободок, тёмный пояс и зубец.
func _arc(at: Vector3, turn: float) -> void:
	var mid := v2(at) - _at(turn, 8.4)
	for k in 3:
		var a := turn + (k - 1.5) * 0.18
		var y := at.y + kit.r(-0.05, 0.05)
		for q: Array in [[7.35 + kit.r(0.0, 0.3), 7.95, _hue(SLATE, kit.rng)], [7.97, 8.09, MapKit.tint(BRASS)], [8.11, 9.45 - kit.r(0.0, 0.35), null]]:
			for p in Geometry2D.offset_polygon(ring_piece(mid, q[0], q[1], a, a + 0.18, 4), -0.01): kit.plate(p, y, q[2], 0.03, 0.4)
		_wedge(v3(mid + _at(a + 0.09, 8.4), at.y - 0.2), 0.95, kit.r(1.6, 2.6))
	kit.stone(Transform3D(Basis(Vector3.UP, -turn - 0.08 + PI * 0.5), v3(mid + _at(turn + 0.08, 9.05), at.y + 0.25)), Vector3(0.95, 0.5, 0.42), null, 0.06)

## Островок с обломанной колонной.
func _isle(at: Vector3, r: float, blocks: int) -> void:
	var top := PackedVector2Array()
	for i in 7: top.append(v2(at) + _at(TAU * (i + kit.r(-0.25, 0.25)) / 7.0, r * kit.r(0.75, 1.15)))
	kit.plate(top, at.y, kit.stones[2] * 0.85, 0.08, 0.35)
	_wedge(at + Vector3.DOWN * 0.25, r * 0.92, r * 1.7)
	for i in 3: kit.rock(at + v3(_at(kit.r(0, TAU), r * 0.85), -0.05), r * kit.r(0.14, 0.26), kit.stones[2] * 0.7, 0.8)
	if blocks == 0: return
	kit.stone(Transform3D(Basis(Vector3.UP, kit.r(0, 1)), at + Vector3.UP * 0.12), Vector3(1.35, 0.26, 1.35))
	var lean := Basis(Vector3(kit.r(-1, 1), 0, kit.r(-1, 1)).normalized(), 0.05)
	for k in blocks: kit.drum(Transform3D(lean, at + lean * Vector3(0, 0.24 + k * 0.6, 0)), 0.47, 0.46, 0.59, null, 12, true, Vector3(0.4, 1, 0.25).normalized() if k == blocks - 1 else Vector3.UP)

## Парящие вокруг обломки. Все ниже края и в стороне, бой они не закрывают.
func _shards() -> void:
	_arc(Vector3(13.0, -1.5, -2.4), -0.18)
	_arc(Vector3(-13.2, -2.0, 2.6), PI - 0.2)
	_arc(Vector3(-3.6, -4.2, 13.2), PI * 0.58)
	_isle(Vector3(-11.6, -1.2, -5.4), 1.35, 4)
	_isle(Vector3(12.2, -2.6, 4.4), 1.5, 2)
	_isle(Vector3(6.2, -2.2, -13.0), 1.3, 3)
	_isle(Vector3(17.4, -3.6, -7.0), 1.7, 3)
	_isle(Vector3(-17.8, -3.8, -1.6), 1.8, 2)
	_isle(Vector3(-7.4, -2.8, -14.4), 1.5, 0)
	_isle(Vector3(4.6, -5.2, 13.4), 1.2, 0)
	for i in 34:
		var a := kit.r(0, TAU)
		kit.rock(v3(_at(a, kit.r(10.8, 18.0)), kit.r(-4.5, -0.8)), kit.r(0.12, 0.42), kit.stones[2] * 0.8, 0.8)
	kit.crystal(Vector3(-9.7, -0.9, 1.4), 1.9, GLOW, 2.0)
	kit.crystal(Vector3(9.6, -1.0, -3.4), 2.1, GLOW, 2.0)
	kit.crystal(Vector3(12.7, -2.6, 5.2), 1.5, GLOW, 1.4)
	kit.crystal(Vector3(-12.2, -1.25, -4.8), 1.1, GLOW, 1.4)

## Три слоя тумана и искры, что медленно поднимаются из бездны.
func _clouds() -> void:
	var sh := Shader.new()
	sh.code = MIST
	for i in 3:
		var q := PlaneMesh.new()
		q.size = Vector2.ONE * 90.0
		_mesh(q, Fx.mat(sh, {color = Color(0.26, 0.37, 0.53).lerp(Color(0.08, 0.13, 0.21), i * 0.45), opacity = 0.40, glow = 0.8 if i == 0 else 0.0, seed = i * 17.0}), Vector3(0, -3.4 - 1.8 * i, 0))
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 12.0
	pm.initial_velocity_min = 0.35
	pm.initial_velocity_max = 0.9
	pm.gravity = Vector3.ZERO
	pm.scale_min = 0.5
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_axis = Vector3.UP
	pm.emission_ring_radius = 14.0
	pm.emission_ring_inner_radius = 9.8
	pm.emission_ring_height = 1.0
	var p := Fx.particles(46, 7.0, Fx.quad(Vector2(0.07, 0.07)), Fx.spark_mat(GLOW, 2.2), pm)
	p.position.y = -3.6
	p.preprocess = 7.0
	p.visibility_aabb = AABB(Vector3(-16, -3, -16), Vector3(32, 12, 32))
	add_child(p)
