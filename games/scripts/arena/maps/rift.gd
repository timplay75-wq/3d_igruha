extends BuiltArena
## Расщелина: двор горной заставы раскололся пополам. Через пропасть не пройти, но снаряды летят: перестреливаются с края на край,
## а кто решится перейти, бежит по мосту у всех на виду. Мостов два: каменный на старой дороге и дощатый, его перекинули уже потом.

const WOOD := "5f4a35"
const OLD := "3d3026"
const ROPE := "857556"
const IRON := "2c2d32"
const HOLE := "0b0b0d"
const FLAG := "4c2523"
const BRIDGE := Vector2(-8.3, 1.8)    ## середина каменного моста
const PLANKS := Vector2(7.3, -1.1)    ## и дощатого
const SKEW := 4.0                     ## дощатый стоит чуть наискось, градусы

var _gap := PackedVector2Array()      ## вся пропасть, как её видно

## Кладёт по краю пропасти обломки, а не бордюр, и ничего не сыплет в воздух над ней.
class Wild extends MapKit:
	func _air(at: Vector3) -> bool: return at.y > -0.4 and _hole(Vector2(at.x, at.z), 0.0)
	func rock(at: Vector3, rad: float, color: Variant = null, flat_ := 0.7) -> void: if not _air(at): super(at, rad, color, flat_)
	func tuft(at: Vector3, k := 1.0) -> void: if not _air(at): super(at, k)
	func tree(at: Vector3, k := 1.0) -> void: if not _air(at): super(at, k)
	## У обрыва земля ровная, иначе между ней и холмом видна щель.
	func ground_at(p: Vector2) -> float: return lerpf(-0.085, super(p), smoothstep(3.0, 7.0, BuiltArena._to_poly(p, arena.pits[0])))
	func kerb(shape: PackedVector2Array, _outside := true, _color: Variant = null, _wild := false) -> void:
		for i in shape.size():
			var a := shape[i]
			var b := shape[(i + 1) % shape.size()]
			var side := (b - a).normalized().orthogonal() * (-1.0 if Geometry2D.is_polygon_clockwise(shape) else 1.0)
			var x := 0.0
			while x < a.distance_to(b):
				var p := a.move_toward(b, x) + side * r(0.05, 0.3)
				var s := r(0.10, 0.24) if rng.randf() < 0.85 else r(0.3, 0.42)
				x += s * 1.5 + r(0.0, 0.4)
				if BuiltArena._to_poly(p, arena.outline) > 9.0 or p.distance_to(BRIDGE) < 2.6 or p.distance_to(PLANKS) < 2.6: continue
				rock(Vector3(p.x, s * 0.2, p.y), s)
				if rng.randf() < 0.25: tuft(Vector3(p.x, -0.02, p.y) + Vector3(side.x, 0, side.y) * 0.3, r(0.9, 1.5))
	## MapKit.plate теряет верх у плиты, где фаска не влезает: короткий край, узкая шейка, игла. Такие кладём без фаски, а точки посреди прямой убираем.
	func plate(shape: PackedVector2Array, y := 0.0, color: Variant = null, bevel := 0.03, deep := 0.16) -> void:
		var ok := PackedVector2Array()
		var fits := Geometry2D.offset_polygon(shape, -bevel * 1.2).size() == 1
		for i in shape.size():
			var was := shape[i] - shape[i - 1]
			var turn := absf(was.angle_to(shape[(i + 1) % shape.size()] - shape[i]))
			if turn > 0.02: ok.append(shape[i])
			fits = fits and turn < 2.7 and was.length() > bevel * 3.0
		super(ok, y, color, bevel if fits else 0.0, deep)

func _init() -> void: kit = Wild.new()

func build() -> void:
	kit.look("ruin")
	kit.stones.assign(["605d57", "6a665d", "575550", "716d63", "646258"].map(func(h: String) -> Color: return MapKit.tint(h)))
	kit.floor_kind = "rock"
	kit.slab = 1.6
	kit.cracked = 0.12
	kit.missing = 0.05
	kit.dirt = MapKit.tint("5c5140")
	kit.hills = 0.8
	kit.trees = 12
	outline = PackedVector2Array([
		Vector2(-12.6, -12), Vector2(-6.6, -12.05), Vector2(-3.0, -12.05), Vector2(7.5, -12), Vector2(12.6, -9.8), Vector2(15, -6.2), Vector2(15, -3.0),
		Vector2(15, 8), Vector2(10.6, 12.6), Vector2(4.5, 12), Vector2(-3.4, 12.1), Vector2(-6.8, 12.1), Vector2(-11.2, 11.8), Vector2(-15, 8.4), Vector2(-15, 3.8), Vector2(-15.1, -0.2), Vector2(-15, -8.4)])
	hero_at = Vector3(0.2, 0, 8.6)
	foe_at = Vector3(-0.6, 0, -9.0)
	show_at = Vector3(4.6, 0, 7.6)
	spots = [Vector3(-0.6, 0, -9.0), Vector3(-3.6, 0, -6.4), Vector3(3.9, 0, -7.0), Vector3(-6.6, 0, -8.0), Vector3(6.6, 0, -8.6), Vector3(-1.8, 0, -4.4),
		Vector3(-9.6, 0, -6.2), Vector3(9.0, 0, -6.4), Vector3(-4.6, 0, -9.8), Vector3(2.4, 0, -10.2), Vector3(-11.6, 0, -9.2), Vector3(12.6, 0, -5.4)]
	# пропасть с изломом: на западе трещина, на востоке ущелье, туда обрывается и край двора
	_gap = PackedVector2Array([Vector2(-29, 2.2), Vector2(-22.5, 0.6), Vector2(-18, 0.9), Vector2(-14.6, -0.3), Vector2(-12, 0.3), Vector2(-9.6, -0.1), Vector2(-6.9, 0.2), Vector2(-4.2, -0.4), Vector2(-2.0, -1.6), Vector2(0.6, -3.0), Vector2(3.2, -3.4), Vector2(5.6, -2.8), Vector2(9.2, -3.1), Vector2(12.2, -2.4), Vector2(15.6, -3.2), Vector2(18.6, -5.0), Vector2(21.2, -4.2),
		Vector2(20.2, 0.6), Vector2(21.6, 5.0), Vector2(19.6, 9.6), Vector2(20.8, 15.5), Vector2(18.4, 28), Vector2(13, 28), Vector2(11.6, 18), Vector2(10.2, 13.4), Vector2(11.4, 10.4), Vector2(13.0, 7.6), Vector2(12.8, 4.4), Vector2(11.0, 1.7), Vector2(8.8, 0.7), Vector2(5.4, 0.8), Vector2(3.0, 0.2), Vector2(0.9, 0.9), Vector2(-1.6, 2.4), Vector2(-3.9, 3.4), Vector2(-6.8, 3.5), Vector2(-9.7, 3.7), Vector2(-11.8, 4.1), Vector2(-14.4, 3.8), Vector2(-17.6, 4.6), Vector2(-22, 3.8), Vector2(-29, 3.4)])
	for p in Geometry2D.clip_polygons(_gap, rect(BRIDGE, Vector2(3.2, 7.0))): for q in Geometry2D.clip_polygons(p, rect(PLANKS, Vector2(2.8, 7.0), SKEW)): pit(q)
	# у каждой стороны по два укрытия, и ни одно не против моста
	wall(Vector2(-2.6, 6.2), Vector2(1.2, 5.3), 1.45)
	for q: Vector3 in [Vector3(-12.0, 1.2, 6.8), Vector3(0.6, 1.25, -6.4), Vector3(2.15, 0.8, -5.5)]: _fell(Vector2(q.x, q.z), q.y)
	pillar(Vector2(11.3, -7.0), 0.62, 1.8)
	# край: стена заставы на севере, скалы по бокам, у камеры низкая ограда. Там, где пропасть, стены нет
	rim_wall(2.8, 0, 1)
	rim_wall(func(p: Vector2) -> float: return lerpf(2.8, 1.0, clampf((p.x + 3.0) / 10.0, 0.0, 1.0)), 2, 3)
	for i: int in [1, 3, 4, 5, 10, 12, 13, 15, 16]: rim_wall(0.0, i, i + 1)
	for i: int in [8, 9, 11]: rim_wall(0.5, i, i + 1)
	_road([Vector2(-4.8, -12.05), Vector2(-4.9, -10.2), Vector2(-6.2, -6.6), Vector2(-7.8, -3.6), Vector2(-8.3, -1.6), Vector2(-8.3, 5.0), Vector2(-7.6, 7.4), Vector2(-5.9, 9.9), Vector2(-5.1, 12.1)])
	_stone_bridge()
	_plank_bridge()
	_gate()
	for i: int in [3, 4, 5]: _crags(i, 1.3)
	for i: int in [13, 15, 16]: _crags(i, 2.0)
	_abyss()
	_bar_way()
	_camp(Vector2(-12.2, 9.3))
	brazier(Vector2(9.9, 3.2)); brazier(Vector2(9.7, -5.0)); brazier(Vector2(-1.2, -10.4))

## Холодное пасмурное утро в горах.
func mood() -> Dictionary: return {moon = Color(0.86, 0.92, 1.0), moon_energy = 1.05, moon_from = Vector2(-48, -32), ambient = Color(0.52, 0.60, 0.70), ambient_energy = 0.55, sky = Color(0.13, 0.15, 0.17), fog = Color(0.16, 0.19, 0.22), fog_density = 0.013}

## Столкновения посчитаны по кускам между мостами, а рисуется пропасть целиком: мосты висят над пустотой.
func _fences() -> void:
	super()
	pits = [_gap]

## Где стоит вещь: точка на полу, поворот в градусах, наклон, высота.
static func _place(at: Vector2, turn := 0.0, lean := Vector3.ZERO, y := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, -deg_to_rad(turn)) * Basis.from_euler(lean), v3(at, y))

## Брусок вещи t: середина и поворот в её координатах.
func _bit(t: Transform3D, at: Vector3, size: Vector3, color: Variant, turn := Vector3.ZERO) -> void:
	kit.stone(t * Transform3D(Basis.from_euler(turn), at), size, MapKit.tint(color) if color is String else color, 0.025, 0.006)

## Место вдоль отрезка контура: x по нему, z внутрь двора.
func _front(i: int) -> Transform3D:
	var a := outline[i]
	return _place(a, rad_to_deg((outline[(i + 1) % outline.size()] - a).angle()))
func _long(i: int) -> float: return outline[i].distance_to(outline[(i + 1) % outline.size()])

# ================================================================ дорога и мосты
## Старая дорога от ворот через мост вниз: ряды светлых тёсаных плит среди дикого камня.
func _road(line: Array[Vector2], wide := 2.9) -> void:
	if not kit.on: return
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	for i in line.size():
		var way := (line[mini(i + 1, line.size() - 1)] - line[i]).normalized() + (line[i] - line[maxi(i - 1, 0)]).normalized()
		left.append(line[i] + way.normalized().orthogonal() * wide * 0.5)
		right.append(line[i] - way.normalized().orthogonal() * wide * 0.5)
	for i in line.size() - 1:
		var n := maxi(1, roundi(line[i].distance_to(line[i + 1]) / 0.92))
		for k in n:
			var a := [left[i].lerp(left[i + 1], float(k) / n), right[i].lerp(right[i + 1], float(k) / n), left[i].lerp(left[i + 1], (k + 1.0) / n), right[i].lerp(right[i + 1], (k + 1.0) / n)]
			var cut := kit.r(0.3, 0.7)
			var mid: Vector2 = a[0].lerp(a[1], cut)
			var end: Vector2 = a[2].lerp(a[3], cut)
			for q: Array in [[a[0], mid, end, a[2]], [mid, a[1], a[3], end]]: kit._lay(PackedVector2Array(q), kit.tone(v3(mid), -0.1).lerp(MapKit.tint("8d8a80"), 0.4))
	right.reverse()
	kit.bare.append(left + right)

## Каменный мост: одна арка, парапет выбит посередине, по концам столбы, на двух огонь.
func _stone_bridge() -> void:
	for q: Array in [[Vector2(-1.85, 2.3), 1.25, true], [Vector2(1.85, 2.2), 0.55, false], [Vector2(-1.85, -2.2), 0.8, false], [Vector2(1.85, -2.1), 1.25, true]]: _post(BRIDGE + q[0], q[1], q[2])
	if not kit.on: return
	var t := _place(BRIDGE)
	for k in 9:
		var z := lerpf(-2.0, 2.0, k / 8.0)
		var deep := 0.55 + 0.42 * z * z
		_bit(t, Vector3(0, -0.12 - deep * 0.5, z), Vector3(3.35, deep, 0.49), null)
	for s: float in [-1.0, 1.0]:
		for k in 6:
			var z := -1.55 + 0.62 * k
			if (k == 2 or k == 3) and s > 0.0 or k == 4 and s < 0.0: continue
			_bit(t, Vector3(1.68 * s, 0.2, z), Vector3(0.34, 0.5 if k % 5 > 0 else 0.62, 0.58), null, Vector3(0, kit.r(-0.05, 0.05), 0))

## Дощатый: две балки, доски поперёк, верёвки между столбами.
func _plank_bridge() -> void:
	if not kit.on: return
	var t := _place(PLANKS, SKEW)
	kit.boards(v2(t * Vector3(0, 0, -2.75)), v2(t * Vector3(0, 0, 2.6)), 2.85, WOOD)
	for s: float in [-1.0, 1.0]:
		_bit(t, Vector3(1.05 * s, -0.2, -0.1), Vector3(0.24, 0.28, 5.2), OLD)
		var ends := [Vector3(1.55 * s, 1.0, -2.45), Vector3(1.55 * s, 1.08, 2.4)]
		for p: Vector3 in ends:
			_bit(t, Vector3(p.x, 0.42, p.z), Vector3(0.2, 1.5, 0.2), OLD, Vector3(kit.r(-0.06, 0.06), 0, -0.07 * s))
			_bit(t, Vector3(p.x, 0.98, p.z), Vector3(0.27, 0.12, 0.27), ROPE)
		var was: Vector3 = ends[0]
		for k in range(1, 9):
			var now_: Vector3 = (ends[0] as Vector3).lerp(ends[1], k / 8.0) + Vector3.DOWN * 0.42 * sin(PI * k / 8.0)
			var d := now_ - was
			_bit(t, (was + now_) * 0.5, Vector3(0.06, 0.06, d.length() + 0.04), ROPE, Vector3(atan2(-d.y, d.z), 0, 0))
			if k % 2 == 0 and k < 8: _bit(t, Vector3(now_.x - 0.05 * s, now_.y * 0.5, now_.z), Vector3(0.035, now_.y, 0.035), ROPE)
			was = now_
	for q: Vector3 in [Vector3(0.3, 0.07, -1.2), Vector3(-0.5, 0.07, 0.9)]: _bit(t, q, Vector3(0.3, 0.06, 1.7), OLD, Vector3(0, kit.r(-0.3, 0.3), 0))

## Каменный столб, на нём чаша с огнём или ничего. Стоит на самом краю, низ уходит в обрыв.
func _post(at: Vector2, high: float, fire: bool) -> void:
	if fire: kit.fire(v3(at, high + 0.4))
	if not kit.on: return
	for k in 3: kit.stone(_place(at, kit.r(-4, 4), Vector3.ZERO, lerpf(-0.6, high - 0.3, k / 2.0)), Vector3(0.72, (high + 0.9) / 2.0, 0.72))
	kit.stone(_place(at, 0.0, Vector3.ZERO, high + 0.04), Vector3(0.88, 0.14, 0.88))
	if not fire: return
	kit.drum(_place(at, 0.0, Vector3.ZERO, high + 0.1), 0.16, 0.36, 0.24, MapKit.tint(IRON), 10)
	for k in 8: kit.rock(v3(at, high + 0.33) + Vector3(kit.r(-0.2, 0.2), kit.r(0, 0.05), kit.r(-0.2, 0.2)), kit.r(0.05, 0.09), MapKit.tint("1d1512"))

# ================================================================ застава, скалы, лагерь
## Ворота между двумя башнями, решётка опущена.
func _gate() -> void:
	for x: float in [-7.9, -1.7]: solid_round(Vector2(x, -13.0), 1.6)
	if not kit.on: return
	for x: float in [-7.9, -1.7]:
		for k in 6: kit.drum(_place(Vector2(x, -13.0), kit.r(0, 30), Vector3.ZERO, k * 0.62), 1.62 - k * 0.03, 1.59 - k * 0.03, 0.61, null, 12)
		for k in 8: kit.stone(_place(Vector2(x, -13.0) + Vector2.from_angle(TAU * k / 8.0) * 1.35, 45.0 * k, Vector3.ZERO, 3.92), Vector3(0.42, 0.5, 0.66))
		var f := _place(Vector2(x, -11.36))
		_bit(f, Vector3(0, 2.95, 0), Vector3(1.0, 0.07, 0.07), OLD)
		for k in 4: _bit(f, Vector3(0, 2.72 - 0.42 * k, 0.03 * (k % 2)), Vector3(0.84 - 0.02 * k, 0.43, 0.03), FLAG)
		for s: float in [-0.25, 0.25]: _bit(f, Vector3(s, 1.12, 0.02), Vector3(0.3, 0.3, 0.03), FLAG)
	var t := _front(1)
	_bit(t, Vector3(1.8, 1.4, -1.2), Vector3(3.6, 2.9, 0.1), HOLE)
	for k in 8: _bit(t, Vector3(0.35 + 0.415 * k, 1.3, -0.45), Vector3(0.09, 2.7, 0.09), IRON)
	for y: float in [0.5, 1.2, 1.9, 2.5]: _bit(t, Vector3(1.8, y, -0.42), Vector3(3.3, 0.09, 0.06), IRON)
	for k in 5: _bit(t, Vector3(0.36 + 0.72 * k, 2.95, -0.6), Vector3(0.70, 0.62, 1.0), null)

## Валун, скатившийся с горы: темнее пола, вокруг осколки и трава.
func _fell(at: Vector2, big: float) -> void:
	solid_round(at, big * 0.92)
	if not kit.on: return
	kit.rock(v3(at, big * 0.35), big * 1.12, MapKit.tint("4b4944"), 0.85)
	for k in 10: kit.rock(v3(at + Vector2.from_angle(kit.r(0, TAU)) * big * kit.r(1.0, 1.35), 0.04), kit.r(0.07, 0.22), MapKit.tint("4b4944"))
	for k in 7: kit.tuft(v3(at + Vector2.from_angle(kit.r(0, TAU)) * big * kit.r(0.95, 1.2), -0.02), kit.r(1.0, 1.7))

## Скалы за краем: ближние у самого контура, дальние выше.
func _crags(i: int, big: float) -> void:
	if not kit.on: return
	var t := _front(i)
	var x := 0.0
	while x < _long(i) + 0.4:
		var s := kit.r(0.55, 0.95) * big
		kit.rock(t * Vector3(x, s * 0.25, -s * 1.02), s, kit.tone(t * Vector3(x, 0, 0)).lerp(Color.BLACK, 0.12), kit.r(0.75, 1.0))
		if kit.rng.randf() < 0.75: kit.rock(t * Vector3(x + kit.r(-0.6, 0.6), s * 0.5, -s * 2.6), s * 1.5, null, 0.95)
		x += s * 1.25
	for k in int(_long(i) * 1.6): kit.rock(t * Vector3(kit.r(0, _long(i)), 0.04, kit.r(-0.1, 0.8)), kit.r(0.07, 0.22))

const MIST := "shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled, cull_disabled;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
varying vec3 at;
void vertex() { at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = at.xz * 0.017 + at.y * 0.37;
	float n = texture(noise_tex, p + vec2(TIME * 0.003, 0.0)).r * 0.7 + texture(noise_tex, p * 1.9 - vec2(0.0, TIME * 0.004)).r * 0.3;
	vec4 back = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_tex, SCREEN_UV).r, 1.0);
	ALBEDO = vec3(0.075, 0.095, 0.115);
	// у стен и скал туман тает, иначе кажется, что там вода
	ALPHA = smoothstep(0.25, 0.8, n) * 0.3 * smoothstep(0.0, 3.0, VERTEX.z - back.z / back.w);
}"

## Глубина: внизу чернота, над ней плывут клочья тумана. По стенам уступы, со дна ущелья торчат скалы, у края сползают плиты.
func _abyss() -> void:
	if not kit.on: return
	var mist := Shader.new()
	mist.code = MIST
	var black := StandardMaterial3D.new()
	black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	black.albedo_color = Color(0.004, 0.005, 0.008)
	black.cull_mode = BaseMaterial3D.CULL_DISABLED
	var wide := Geometry2D.offset_polygon(_gap, 0.45)[0]
	var tris := Geometry2D.triangulate_polygon(wide)
	for y: float in [-3.4, -4.3, -5.2, -6.1, -8.5]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_normal(Vector3.UP)
		for i in tris: st.add_vertex(v3(wide[i]))
		var m := MeshInstance3D.new()
		m.mesh = st.commit()
		m.position.y = y
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.material_override = Fx.mat(mist) if y > -8.0 else black
		add_child(m)
	for q: Array in [[Vector2(15.4, 3.4), -2.2], [Vector2(17.6, 6.6), -3.0], [Vector2(14.4, 9.2), -3.4], [Vector2(17.0, -0.8), -3.6], [Vector2(15.8, 12.6), -2.6]]:
		for k in 4: kit.rock(v3(q[0] + Vector2(kit.r(-0.3, 0.3), kit.r(-0.3, 0.3)) * k, q[1] - 1.15 * k), 0.62 + 0.42 * k, kit.tone(v3(q[0])).lerp(Color.BLACK, 0.12 + 0.2 * k), 1.1)
	for i in 46:
		var k := kit.rng.randi() % _gap.size()
		var a := _gap[k]
		var b := _gap[(k + 1) % _gap.size()]
		var p := a.lerp(b, kit.rng.randf())
		if _to_poly(p, outline) > 6.0 or p.distance_to(BRIDGE) < 3.2 or p.distance_to(PLANKS) < 3.2: continue
		var turn := rad_to_deg((b - a).angle())
		if i % 3 > 0: kit.rock(v3(p, -kit.r(0.7, 2.6)), kit.r(0.35, 0.8), kit.tone(v3(p)).lerp(Color.BLACK, 0.35))
		else: kit.stone(_place(p, turn + kit.r(-20, 20), Vector3(kit.r(-0.6, -0.25), 0, kit.r(-0.15, 0.15)), -0.12), Vector3(kit.r(0.6, 1.1), 0.15, kit.r(0.6, 0.9)))

## Дорога вниз перекрыта жердями, рядом указатель.
func _bar_way() -> void:
	if not kit.on: return
	var t := _front(10)
	for s: float in [0.25, 3.15]: for k: float in [-1.0, 1.0]: _bit(t, Vector3(s, 0.36, -0.4), Vector3(0.11, 1.0, 0.11), OLD, Vector3(0, 0, 0.5 * k))
	_bit(t, Vector3(1.7, 0.62, -0.4), Vector3(3.7, 0.14, 0.14), WOOD, Vector3(0, 0, 0.03))
	_bit(t, Vector3(1.6, 0.3, -0.3), Vector3(3.3, 0.12, 0.12), WOOD, Vector3(0, 0.06, -0.06))
	for k in 9: for s: float in [-0.75, 0.75]: if kit.rng.randf() > k * 0.1: _bit(t, Vector3(1.7 + s + k * 0.12, -0.03, -0.95 - k * 0.9), Vector3(1.4, 0.16, 0.86), MapKit.tint("716e64"), Vector3(0, kit.r(-0.06, 0.06), 0))
	var q := _place(Vector2(-2.7, 11.3), 8.0, Vector3(-0.35, 0, 0))
	_bit(q, Vector3(0, 0.8, 0), Vector3(0.12, 1.7, 0.12), OLD)
	_bit(q, Vector3(0.3, 1.38, 0.08), Vector3(1.0, 0.24, 0.05), WOOD, Vector3(0, 0, 0.06))
	_bit(q, Vector3(-0.22, 1.08, 0.08), Vector3(0.86, 0.22, 0.05), WOOD, Vector3(0, 0, -0.08))

## Лагерь у пропасти: костёр, брёвна, навес.
func _camp(at: Vector2) -> void:
	kit.fire(v3(at, 0.3))
	if not kit.on: return
	for k in 7: kit.rock(v3(at + Vector2.from_angle(TAU * k / 7.0) * 0.5, 0.05), 0.16)
	for k in 3: _bit(_place(at, 60.0 * k), Vector3(0, 0.14, 0), Vector3(0.75, 0.11, 0.11), "1d1512", Vector3(0, 0, 0.2))
	for q: Array in [[Vector2(1.35, 0.2), 80.0], [Vector2(0.55, 1.4), 25.0]]: kit.drum(_place(at + q[0], q[1], Vector3(0, 0, PI * 0.5), 0.17), 0.19, 0.17, 1.5, MapKit.tint(OLD), 8)
	var t := _place(at + Vector2(-2.3, 2.2), 42.0)
	for s: float in [-1.0, 1.0]:
		for k in 5: _bit(t, Vector3(-0.96 + 0.48 * k, 0.62, 0.55 * s), Vector3(0.47, 0.04, 1.7), "6b6555" if k % 2 == 0 else "625c4d", Vector3(0.95 * s, 0, 0))
		_bit(t, Vector3(1.25 * s, 0.7, 0), Vector3(0.09, 1.5, 0.09), OLD)
	_bit(t, Vector3(0, 1.36, 0), Vector3(2.8, 0.08, 0.08), OLD)
