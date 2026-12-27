extends BuiltArena
## Кузница в горе: из горна через весь зал текут русла лавы, из трещин по очереди бьёт огонь.
## Лава всегда в трёх шагах, поэтому побеждает тот, кто сбросит в неё другого. Через русла ведут железные мостки.

const LAVA := preload("res://assets/shaders/lava.gdshader")
const HOT := {crust = Color(0.86, 0.26, 0.04)}   ## расплав в чаше и ковше: без чёрной корки
const IRON := "3d3e46"
const DARK := "232328"
const STEEL := "6f7580"
const WOOD := "47331f"
const COPPER := "7a4a2c"
const WATER := "254c5b"
const HEARTH := Vector2(-3.5, -12.0)  ## середина горна на северной стене

## У плиты, обрезанной лавой, бывает край короче фаски, и тогда MapKit.plate теряет её верх. Такие точки и острые иглы убираем.
class Tidy extends MapKit:
	func plate(shape: PackedVector2Array, y := 0.0, color: Variant = null, bevel := 0.03, deep := 0.16) -> void:
		var ok := PackedVector2Array()
		for i in shape.size():
			var was := shape[i] - shape[i - 1]
			if was.length() > bevel * 3.0 and absf(was.angle_to(shape[(i + 1) % shape.size()] - shape[i])) < 3.0: ok.append(shape[i])
		super(ok, y, color, bevel, deep)

func _init() -> void: kit = Tidy.new()

func mood() -> Dictionary:
	return {sky = Color(0.045, 0.034, 0.032), ambient = Color(0.74, 0.66, 0.64), ambient_energy = 0.62, fog = Color(0.13, 0.08, 0.062), fog_density = 0.012, moon = Color(1.0, 0.88, 0.78), moon_energy = 1.2, moon_from = Vector2(-56, -32)}

func build() -> void:
	kit.look("forge")
	kit.stones.assign(["52443c", "5c4b41", "483c37", "645146", "514540"].map(MapKit.tint))   # кирпич стен
	kit.grass.assign(["2c2725", "352e2b", "231f1e"].map(MapKit.tint))
	kit.floor_kind = "rock"
	kit.slab = 2.1
	kit.missing = 0.0; kit.trees = 0; kit.tufts = 0.0; kit.hills = 4.5
	outline = PackedVector2Array([Vector2(-10.6, -12), Vector2(-6.4, -12), Vector2(-0.6, -12), Vector2(10.2, -12), Vector2(15, -7.6), Vector2(15, 5.4), Vector2(12.4, 9.8), Vector2(7.6, 12), Vector2(-8.4, 12), Vector2(-15, 7.4), Vector2(-15, -7.2)])
	hero_at = Vector3(0.6, 0, 9.0)
	foe_at = Vector3(3.6, 0, -8.0)
	show_at = Vector3(0.4, 0, 7.0)
	spots = [Vector3(3.6, 0, -8.0), Vector3(0.8, 0, -9.2), Vector3(6.4, 0, -9.6), Vector3(-7.0, 0, -5.8), Vector3(11.0, 0, -6.2), Vector3(-10.6, 0, -8.6), Vector3(12.6, 0, -3.2), Vector3(-11.8, 0, -5.6), Vector3(3.4, 0, -10.4), Vector3(9.4, 0, -4.4), Vector3(-6.9, 0, -9.0), Vector3(9.4, 0, -10.0)]
	# три русла: из горна к мосткам, от мостков в литейную яму, с горы через западную стену
	lava(strip([Vector2(-3.5, -11.9), Vector2(-3.5, -9.6), Vector2(-3.1, -7.6), Vector2(-1.9, -5.9), Vector2(-0.1, -4.8), Vector2(1.5, -4.1)], 2.6, 0.14))
	lava(_join(strip([Vector2(4.4, -3.0), Vector2(6.6, -2.0), Vector2(8.4, -0.6), Vector2(9.4, 1.4), Vector2(9.5, 4.0)], 2.8, 0.16), oval(Vector2(9.4, 5.2), Vector2(2.1, 1.9), 14, 0.06)))
	lava(_join(strip([Vector2(-11.7, -2.6), Vector2(-9.9, -1.7), Vector2(-8.5, -0.2), Vector2(-7.6, 1.7), Vector2(-6.2, 3.2)], 2.7, 0.16), oval(Vector2(-5.4, 3.8), Vector2(1.7, 1.5), 12, 0.06)))
	geyser([Vector2(3.2, 2.6), Vector2(5.4, -5.9), Vector2(-5.2, -2.6), Vector2(-3.8, 7.8)])
	rim_wall(_high)
	_hearth()
	_deck(Vector2(2.95, -3.55), Vector2(3.1, 3.5), 21)
	_deck(Vector2(-13.35, -3.1), Vector2(3.2, 3.3), 18)
	_heart(Vector2(-0.7, 0.9), -14)
	for p: Vector2 in [Vector2(-8.6, -7.4), Vector2(8.8, -7.4), Vector2(5.2, 8.8)]: _pier(p)
	_pier(Vector2(-9.0, 7.6), 2)
	for p: Vector2 in [Vector2(-13.9, 6.4), Vector2(11.6, -9.6), Vector2(0.4, 11.5)]: brazier(p)
	_glow(Vector3(-3.4, 0.8, -8.2))
	# рабочие места у стен
	_anvil(Vector2(-12.2, -7.8), 40, 1.05)
	_barrel(Vector2(-13.7, -7.8)); _barrel(Vector2(-14.4, -6.9), 0.85)
	_coal(Vector2(-9.4, -11.1), 1.1)
	_bellows(Vector2(-7.75, -10.9))
	_rack(Vector2(2.3, -11.65), 0); _rack(Vector2(6.6, -11.65), 0)
	_crest(Vector2(4.45, -11.98), 0, 1.75)
	_tools(Vector2(-12.72, -9.52), -47.5)
	for q: Array in [[Vector3(0.2, 2.75, -11.9), Vector3(4.4, 2.8, -11.9)], [Vector3(4.4, 2.8, -11.9), Vector3(9.0, 2.7, -11.9)]]: _chain(q[0], q[1], 0.32, 1.3)
	_barrel(Vector2(0.2, -11.4))
	_moulds(Vector2(13.5, -8.0), 42)
	_trough(Vector2(14.35, -0.6), 90)
	_ingots(Vector2(14.3, 2.0), 90, "565c66"); _ingots(Vector2(2.2, 11.45), 0, COPPER); _ingots(Vector2(3.7, 11.4), 6, "565c66")
	_anvil(Vector2(-5.6, 11.0), -8, 0.95); _barrel(Vector2(-6.8, 11.4)); _barrel(Vector2(-3.9, 11.45), 0.9)
	_rack(Vector2(-14.6, 1.6), 90)
	_crane(Vector2(15.5, 5.0), Vector2(9.5, 5.2))
	_mountain()
	# базальт пола кладётся последним, когда стены уже готовы
	kit.stones.assign(["45454b", "504f53", "3b3b42", "58555a", "49474c"].map(MapKit.tint))

func _high(p: Vector2) -> float: return 0.0 if p.y < -11.9 and absf(p.x - HEARTH.x) < 1.0 else north_high(p)

## Две полосы в одну лужу.
func _join(a: PackedVector2Array, b: PackedVector2Array) -> PackedVector2Array: return Geometry2D.merge_polygons(a, b)[0]

# ================================================================ чем рисуем
static func _on(p: Vector2, turn := 0.0, y := 0.0) -> Transform3D: return Transform3D(Basis(Vector3.UP, -deg_to_rad(turn)), v3(p, y))
static func _hue(c: Variant) -> Color: return MapKit.tint(c) if c is String else c
## Деталь предмета: брусок в его местных метрах.
func _bit(on: Transform3D, at: Vector3, size: Vector3, color: Variant, turn := Vector3.ZERO) -> void:
	kit.stone(on * Transform3D(Basis.from_euler(turn), at), size, _hue(color), 0.03, 0.0)
## Брус от точки до точки.
func _beam(a: Vector3, b: Vector3, thick: float, color: Variant) -> void:
	kit.stone(Transform3D(Basis.looking_at((b - a).normalized(), Vector3.UP if absf((b - a).normalized().y) < 0.95 else Vector3.BACK), (a + b) * 0.5), Vector3(thick, thick, a.distance_to(b)), _hue(color), 0.03, 0.0)

func _mesh(m: Mesh, look_: Material, at := Transform3D.IDENTITY) -> void:
	var i := MeshInstance3D.new()
	i.mesh = m
	i.material_override = look_
	i.transform = at
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(i)

## Лава для вида, без ожога: под мостками, в чаше, на склоне. Каждая грань это выпуклый многоугольник.
func _melt(faces: Array, how := {}) -> void:
	if not kit.on: return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for f: Array in faces: for i in range(1, f.size() - 1): for q: Vector3 in [f[0], f[i], f[i + 1], f[0], f[i + 1], f[i]]: st.add_vertex(q)
	_mesh(st.commit(), Fx.mat(LAVA, how))

## Раскалённое железо.
func _ember(at: Transform3D, size: Vector3) -> void:
	if not kit.on: return
	var b := BoxMesh.new()
	b.size = size
	var c := StandardMaterial3D.new()
	c.albedo_color = Color(0.9, 0.25, 0.05)
	c.emission_enabled = true
	c.emission = Color(1.0, 0.36, 0.06)
	c.emission_energy_multiplier = 1.5
	_mesh(b, c, at)

func _glow(at: Vector3, energy := 2.2, far := 6.0) -> void:
	if not kit.on: return
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.40, 0.12)
	l.light_energy = energy
	l.omni_range = far
	l.position = at
	add_child(l)

static func _disc(at: Transform3D, r: float, n := 14) -> Array:
	return range(n).map(func(i: int) -> Vector3: return at * (Vector3(cos(TAU * i / n), 0, sin(TAU * i / n)) * r))

func _chain(a: Vector3, b: Vector3, sag := 0.0, k := 1.0) -> void:
	var n := maxi(2, ceili(a.distance_to(b) * (1.0 + sag * 0.3) / (0.2 * k)))
	var was := a
	for i in n:
		var t := float(i + 1) / n
		var p := a.lerp(b, t) + Vector3.DOWN * sag * 4.0 * t * (1.0 - t)
		var way := (p - was).normalized()
		kit.stone(Transform3D(Basis.looking_at(way, Vector3.UP if absf(way.y) < 0.95 else Vector3.BACK) * Basis(Vector3.BACK, PI * 0.5 * (i % 2)), (was + p) * 0.5), Vector3(0.13 * k, 0.045 * k, was.distance_to(p) * 1.2), MapKit.tint(IRON), 0.015, 0.0)
		was = p

# ================================================================ главное
## Горн: две щеки, над устьем плита, сверху чаша с расплавом. В устье можно втолкнуть.
func _hearth() -> void:
	for s: float in [-1.0, 1.0]: solid_box(HEARTH + Vector2(s * 2.1, 0.7), Vector2(1.5, 2.2))
	if not kit.on: return
	var t := _on(HEARTH)
	for s: float in [-1.0, 1.0]:
		for k in 4: _bit(t, Vector3(s * 2.1 + kit.r(-0.05, 0.05), 0.23 + k * 0.47, 0.7), Vector3(1.5 + kit.r(-0.08, 0.08), 0.46, 2.2), kit.tone(Vector3(s * 9.0, k, 0)))
	_bit(t, Vector3(0, 1.2, -1.6), Vector3(5.6, 2.4, 2.4), kit.stones[2])
	for k in 3: _bit(t, Vector3((k - 1) * 1.95, 2.13, 0.75), Vector3(1.9, 0.52, 2.0), kit.tone(Vector3(k * 7.0, 2, 0)))
	_bit(t, Vector3(0, 2.2, 1.78), Vector3(5.9, 0.2, 0.1), IRON)
	for x: float in [-2.6, -0.9, 0.9, 2.6]: _bit(t, Vector3(x, 2.2, 1.84), Vector3(0.14, 0.14, 0.06), STEEL)
	# чаша с носиком
	var y := 2.36
	kit.drum(_on(HEARTH, 0, y), 1.75, 1.95, 0.55, MapKit.tint(DARK), 14)
	for i in 14:
		var a := TAU * (i + 0.5) / 14
		kit.stone(Transform3D(Basis(Vector3.UP, -a), v3(HEARTH, y + 0.62) + Vector3(cos(a), 0, sin(a)) * 1.76), Vector3(0.34, 0.28, 0.80), MapKit.tint(IRON), 0.05, 0.0)
	_melt([_disc(_on(HEARTH, 0, y + 0.64), 1.62), [v3(HEARTH, 2.0) + Vector3(-1.2, 0, 0.2), v3(HEARTH, 2.0) + Vector3(1.2, 0, 0.2), v3(HEARTH, -0.12) + Vector3(1.2, 0, 0.2), v3(HEARTH, -0.12) + Vector3(-1.2, 0, 0.2)]], HOT)
	kit.fire(v3(HEARTH + Vector2(0, 0.9), 0.25))
	_glow(v3(HEARTH, 4.0), 2.6, 7.0)

## Железные мостки над руслом. size.x вдоль русла, size.y поперёк, под ними светится лава.
func _deck(at: Vector2, size: Vector2, turn: float) -> void:
	kit.bare.append(rect(at, size, turn))
	if not kit.on: return
	var t := _on(at, turn)
	var h := size * 0.5
	_melt([[t * Vector3(-h.x, -0.06, -h.y), t * Vector3(h.x, -0.06, -h.y), t * Vector3(h.x, -0.06, h.y), t * Vector3(-h.x, -0.06, h.y)]], HOT)
	var n := roundi(size.y / 0.42)
	for i in n: _bit(t, Vector3(0, 0.0, (i + 0.5) * size.y / n - h.y), Vector3(size.x, 0.1, size.y / n - 0.07), MapKit.tint(IRON) * kit.r(0.85, 1.25))
	for s: float in [-1.0, 1.0]:
		_bit(t, Vector3(s * h.x, 0.1, 0), Vector3(0.42, 0.32, size.y + 0.36), DARK)
		for i in 4: _bit(t, Vector3(s * h.x, 0.27, (i / 3.0 - 0.5) * size.y), Vector3(0.09, 0.05, 0.09), STEEL)

## Сердце кузницы: большая наковальня на железном полу, на ней раскалённый клинок. За ней прячутся.
func _heart(at: Vector2, turn: float) -> void:
	kit.bare.append(rect(at, Vector2(5.0, 3.6), turn))
	if kit.on:
		var t := _on(at, turn)
		for i in 3: for j in 2:
			var p := Vector2((i - 1) * 1.66, (j - 0.5) * 1.8)
			_bit(t, v3(p, -0.03), Vector3(1.62, 0.1, 1.76), MapKit.tint(IRON) * kit.r(0.85, 1.2))
			for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]: _bit(t, v3(p + q * Vector2(0.69, 0.76), 0.03), Vector3(0.08, 0.04, 0.08), STEEL)
	_anvil(at, turn, 2.9, true)

## Наковальня. k: длина лица в метрах. big: главная.
func _anvil(at: Vector2, turn: float, k: float, big := false) -> void:
	if big: solid_box(at, Vector2(k * 1.0, k * 0.40), turn)
	else: solid_round(at, k * 0.42)
	if not kit.on: return
	var t := _on(at, turn)
	if big: _bit(t, Vector3(0, 0.14, 0), Vector3(k * 0.86, 0.32, k * 0.50), kit.stones[2])
	else: kit.drum(t, k * 0.36, k * 0.33, 0.5, MapKit.tint(WOOD), 10)
	var a := t * Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * k), Vector3(0, 0.28 if big else 0.48, 0))
	_bit(a, Vector3(0, 0.045, 0), Vector3(0.66, 0.09, 0.40), IRON)
	_bit(a, Vector3(0, 0.14, 0), Vector3(0.34, 0.16, 0.22), IRON)
	_bit(a, Vector3(0, 0.235, 0), Vector3(0.58, 0.07, 0.28), IRON)
	_bit(a, Vector3(-0.05, 0.32, 0), Vector3(0.74, 0.12, 0.30), "5c5f69")
	kit.drum(a * Transform3D(Basis(Vector3.BACK, -PI * 0.5), Vector3(0.31, 0.31, 0)), 0.125, 0.015, 0.34, MapKit.tint(IRON), 8)
	var y := 0.28 + k * 0.385 if big else 0.48 + k * 0.385
	if big:
		_ember(t * Transform3D(Basis(Vector3.UP, 0.32), Vector3(0.05, y + 0.02, 0.02)), Vector3(1.5, 0.05, 0.15))
		_bit(t, Vector3(-0.86, y + 0.03, 0.32), Vector3(0.36, 0.05, 0.08), DARK, Vector3(0, 0.32, 0))
	_bit(t, Vector3(-0.16 * k, y + 0.07, -0.08 * k), Vector3(0.16, 0.14, 0.30) * (1.5 if big else 1.0), IRON, Vector3(0, 0.5, 0))
	_bit(t, Vector3(-0.16 * k + 0.24, y + 0.07, -0.08 * k - 0.13), Vector3(0.62, 0.05, 0.05) * (1.4 if big else 1.0), WOOD, Vector3(0, 0.5, 0))

## Опора свода: квадратный столб в железных обручах, верх обрушен.
func _pier(at: Vector2, rows := 3) -> void:
	solid_box(at, Vector2(1.3, 1.3))
	if not kit.on: return
	var t := _on(at)
	_bit(t, Vector3(0, 0.13, 0), Vector3(1.65, 0.28, 1.65), kit.stones[1])
	for k in rows: _bit(t, Vector3(0, 0.55 + k * 0.55, 0), Vector3(1.2, 0.54, 1.2), kit.tone(v3(at, k)), Vector3(0, kit.r(-0.04, 0.04), 0))
	for k in rows - 1: _bit(t, Vector3(0, 0.62 + k * 0.8, 0), Vector3(1.32, 0.12, 1.32), IRON)
	for i in 5: kit.rock(v3(at + Vector2.from_angle(kit.r(0, TAU)) * kit.r(1.0, 1.4), 0.05), kit.r(0.1, 0.22))

# ================================================================ рабочие места
## Бочка с водой: закалка.
func _barrel(at: Vector2, k := 1.0) -> void:
	solid_round(at, 0.40 * k)
	kit.drum(_on(at), 0.31 * k, 0.40 * k, 0.45 * k, MapKit.tint(WOOD), 12)
	kit.drum(_on(at, 0, 0.45 * k), 0.40 * k, 0.33 * k, 0.45 * k, MapKit.tint(WOOD), 12)
	for y: float in [0.2, 0.64]: kit.drum(_on(at, 0, y * k), 0.395 * k, 0.405 * k, 0.07 * k, MapKit.tint(IRON), 12)
	kit.drum(_on(at, 0, 0.9 * k), 0.27 * k, 0.27 * k, 0.012, MapKit.tint(WATER), 12)

## Куча угля.
func _coal(at: Vector2, r: float) -> void:
	solid_round(at, r * 0.8)
	kit.drum(_on(at, 0, -0.1), r, r * 0.2, 0.75, MapKit.tint("17161a"), 9)
	for i in 34:
		var k := sqrt(kit.r(0.0, 1.2))
		var s := kit.r(0.09, 0.2)
		kit.rock(v3(at + Vector2.from_angle(kit.r(0, TAU)) * r * k, 0.65 * maxf(0.0, 1.0 - k) + s * 0.3), s, MapKit.tint(kit.pick(["1a1a1f", "232328", "121216"])))

## Мехи: сверху капля из досок, носик смотрит вправо, в горн.
func _bellows(at: Vector2) -> void:
	solid_box(at, Vector2(1.9, 1.1))
	if not kit.on: return
	for q: Array in [[0.46, 1.0, WOOD], [0.56, 0.88, "2d211b"], [0.66, 0.94, "3a2a21"], [0.76, 0.88, "2d211b"], [0.88, 1.0, "6b4c31"]]:
		var drop := PackedVector2Array()
		for i in 9: drop.append(at + Vector2(-0.35, 0) + Vector2.from_angle(lerpf(PI * 0.36, PI * 1.64, i / 8.0)) * 0.62 * float(q[1]))
		drop.append(at + Vector2(0.82, -0.1)); drop.append(at + Vector2(0.82, 0.1))
		kit.plate(drop, q[0], _hue(q[2]), 0.02, 0.1)
	kit.drum(Transform3D(Basis(Vector3.BACK, -PI * 0.5), v3(at + Vector2(0.75, 0), 0.66)), 0.13, 0.07, 0.8, MapKit.tint(IRON), 8)
	for s: float in [-1.0, 1.0]: _beam(v3(at + Vector2(-0.4, s * 0.45)), v3(at + Vector2(-0.3, s * 0.35), 0.45), 0.1, WOOD)
	_beam(v3(at + Vector2(-1.35, 0), 0.92), v3(at + Vector2(-0.6, 0), 0.92), 0.07, WOOD)

## Меч: гарда в начале координат, клинок вниз.
func _sword(on: Transform3D, long := 0.95) -> void:
	_bit(on, Vector3(0, -long * 0.5, 0), Vector3(0.11, long, 0.035), STEEL)
	kit.drum(on * Transform3D(Basis(Vector3.RIGHT, PI).scaled(Vector3(1, 1, 0.3)), Vector3(0, -long, 0)), 0.055, 0.0, 0.16, MapKit.tint(STEEL), 4)
	_bit(on, Vector3.ZERO, Vector3(0.36, 0.07, 0.08), COPPER)
	_bit(on, Vector3(0, 0.15, 0), Vector3(0.055, 0.26, 0.055), DARK)
	_bit(on, Vector3(0, 0.30, 0), Vector3(0.10, 0.08, 0.10), COPPER)

## Стойка с мечами у стены.
func _rack(at: Vector2, turn: float) -> void:
	solid_box(at, Vector2(2.3, 0.5), turn)
	if not kit.on: return
	var t := _on(at, turn)
	for s: float in [-1.0, 1.0]: _bit(t, Vector3(s * 1.08, 0.45, -0.12), Vector3(0.12, 0.9, 0.12), WOOD)
	_bit(t, Vector3(0, 0.84, -0.12), Vector3(2.3, 0.11, 0.11), WOOD)
	_bit(t, Vector3(0, 0.09, 0.08), Vector3(2.3, 0.14, 0.4), WOOD)
	for i in 4: _sword(t * Transform3D(Basis(Vector3.RIGHT, -0.22) * Basis(Vector3.BACK, kit.r(-0.09, 0.09)), Vector3((i - 1.5) * 0.52, 1.08, -0.03)), 0.82)

## На стене щит и два скрещённых меча.
func _crest(at: Vector2, turn: float, y: float) -> void:
	if not kit.on: return
	var t := _on(at, turn, y)
	for s: float in [-1.0, 1.0]: _sword(t * Transform3D(Basis(Vector3.BACK, s * 0.8), Vector3(s * -0.42, 0.42, 0.08)), 1.1)
	var face := t * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0, 0.12))
	kit.drum(face, 0.52, 0.50, 0.08, MapKit.tint(IRON), 16)
	kit.drum(face * Transform3D(Basis.IDENTITY, Vector3.UP * 0.05), 0.44, 0.40, 0.08, MapKit.tint("5a1d18"), 16)
	kit.drum(face * Transform3D(Basis.IDENTITY, Vector3.UP * 0.12), 0.15, 0.06, 0.12, MapKit.tint(COPPER), 10)

## Доска с молотами и клещами на стене.
func _tools(at: Vector2, turn: float) -> void:
	if not kit.on: return
	var t := _on(at, turn, 1.45)
	_bit(t, Vector3(0, 0, 0.03), Vector3(2.0, 1.0, 0.07), WOOD)
	for i in 3:
		var h := t * Transform3D(Basis(Vector3.BACK, kit.r(-0.1, 0.1)), Vector3(-0.68 + i * 0.42, 0.05, 0.12))
		_bit(h, Vector3(0, -0.08, 0), Vector3(0.055, 0.62, 0.055), "6b4c2f")
		_bit(h, Vector3(0, 0.26, 0), Vector3(0.30 - i * 0.05, 0.14, 0.13), STEEL)
	for s: float in [-1.0, 1.0]:
		_bit(t, Vector3(0.66, 0.0, 0.1), Vector3(0.05, 0.8, 0.05), IRON, Vector3(0, 0, s * 0.16))

## Форма для литья: пять канавок с остывающим металлом.
func _moulds(at: Vector2, turn: float) -> void:
	solid_box(at, Vector2(2.5, 1.1), turn)
	if not kit.on: return
	var t := _on(at, turn)
	_bit(t, Vector3(0, 0.24, 0), Vector3(2.5, 0.5, 1.1), kit.stones[2])
	for i in 5: _ember(t * Transform3D(Basis.IDENTITY, Vector3((i - 2) * 0.45, 0.49, 0)), Vector3(0.24, 0.03, 0.74))

## Каменное корыто с водой.
func _trough(at: Vector2, turn: float) -> void:
	solid_box(at, Vector2(2.6, 0.9), turn)
	if not kit.on: return
	var t := _on(at, turn)
	_bit(t, Vector3(0, 0.22, 0), Vector3(2.5, 0.44, 0.8), kit.stones[2])
	for s: float in [-1.0, 1.0]:
		_bit(t, Vector3(0, 0.36, s * 0.38), Vector3(2.6, 0.5, 0.16), kit.stones[3])
		_bit(t, Vector3(s * 1.22, 0.36, 0), Vector3(0.18, 0.5, 0.9), kit.stones[3])
	_bit(t, Vector3(0, 0.44, 0), Vector3(2.3, 0.08, 0.62), WATER)

## Штабель слитков.
func _ingots(at: Vector2, turn: float, hex: String) -> void:
	solid_box(at, Vector2(1.3, 0.8), turn)
	if not kit.on: return
	var t := _on(at, turn)
	for y in 3: for i in 4 - y:
		_bit(t, Vector3((i - (3 - y) * 0.5) * 0.32, 0.09 + y * 0.17, 0), Vector3(0.27, 0.16, 0.72), MapKit.tint(hex) * kit.r(0.7, 1.05), Vector3(0, kit.r(-0.05, 0.05), 0))

## Кран у литейной ямы: столб за стеной, на цепи ковш с расплавом.
func _crane(at: Vector2, to: Vector2) -> void:
	if not kit.on: return
	var high := 3.9
	_beam(v3(at), v3(at, high + 0.4), 0.42, WOOD)
	_beam(v3(at, high), v3(to, high), 0.28, WOOD)
	_beam(v3(at, 2.1), v3(at.lerp(to, 0.42), high), 0.2, WOOD)
	for k: float in [0.04, 0.42, 0.97]: _bit(_on(at.lerp(to, k), 0, high), Vector3.ZERO, Vector3(0.16, 0.36, 0.36), IRON)
	_chain(v3(to, high), v3(to, 2.95), 0.0, 1.2)
	var t := _on(to, 0, 1.75)
	kit.drum(t, 0.42, 0.62, 0.8, MapKit.tint(DARK), 12)
	kit.drum(_on(to, 0, 2.42), 0.66, 0.68, 0.16, MapKit.tint(IRON), 12)
	_melt([_disc(_on(to, 0, 2.60), 0.55, 12)], HOT)
	for s: float in [-1.0, 1.0]: _beam(v3(to + Vector2(s * 0.62, 0), 2.5), v3(to, 3.0), 0.07, IRON)

## Гора вокруг: скалы вплотную к стенам и поток лавы, что стекает к западным мосткам.
func _mountain() -> void:
	if not kit.on: return
	kit._south = 12.0
	var line: Array[Vector2] = [Vector2(-15.4, -3.8), Vector2(-17.2, -4.4), Vector2(-19.0, -5.8), Vector2(-20.6, -6.4), Vector2(-22.6, -8.4), Vector2(-25.0, -9.4), Vector2(-28.0, -12.4)]
	for i in outline.size():
		var a := outline[i]
		var b := outline[(i + 1) % outline.size()]
		if (a.y + b.y) * 0.5 > 6.0: continue
		var out := (b - a).normalized().orthogonal()
		if Geometry2D.is_point_in_polygon((a + b) * 0.5 + out, outline): out = -out
		var x := 0.8
		while x < a.distance_to(b):
			var s := kit.r(1.1, 2.4)
			var p := a.lerp(b, x / a.distance_to(b)) + out * kit.r(1.6 + s * 0.7, 5.0)
			x += s * kit.r(0.8, 1.4)
			if range(line.size() - 1).all(func(j: int) -> bool: return _to_line(p, line[j], line[j + 1]) > s + 0.9): kit.rock(v3(p, kit.ground_at(p) + s * 0.1), s, MapKit.tint(kit.pick(["38322f", "2f2a29", "403835"])), 0.95)
	var faces := []
	var was := []
	for i in (line.size() - 1) * 3 + 1:
		var k := mini(i / 3, line.size() - 2)
		var p := line[k].lerp(line[k + 1], i / 3.0 - k)
		var side := (line[k + 1] - line[k]).normalized().orthogonal() * 0.95
		var y := maxf(kit.ground_at(p), maxf(kit.ground_at(p + side), kit.ground_at(p - side))) + 0.12
		var now_ := [v3(p + side, y), v3(p - side, y)]
		if not was.is_empty(): faces.append([was[0], was[1], now_[1], now_[0]])
		was = now_
		for s: float in [-1.0, 1.0]: kit.rock(v3(p + side * s * 1.15, y - 0.05), kit.r(0.3, 0.55), MapKit.tint("2a2524"), 0.8)
	_melt(faces)
