extends BuiltArena
## Площадь: рыночная площадь брошенного городка, самая большая и открытая, ловушек нет. Посередине сухой фонтан, с него рухнул
## бронзовый рыцарь: сапоги остались на постаменте, а шлем, щит и меч лежат по площади. За ними и прячутся, до следующего далеко.

const BRONZE := "3d524c"
const SHINE := "63766c"               ## та же бронза, где её натёрло
const WOOD := "5f4a35"
const OLD := "3d3026"                 ## старое дерево: столбы, балки, рамы
const HOLE := "12100f"
const IRON := "2e2f34"
const GOLD := "706850"
const CREST := "6f2a24"
const PLASTER := "79726a"
const CLOTH := "78736a"

## MapKit.plate теряет верх у плиты, где фаска не влезает: короткий край, узкая шейка, игла. Такие кладём без фаски, а точки посреди прямой убираем.
class Tidy extends MapKit:
	func plate(shape: PackedVector2Array, y := 0.0, color: Variant = null, bevel := 0.03, deep := 0.16) -> void:
		var ok := PackedVector2Array()
		var fits := Geometry2D.offset_polygon(shape, -bevel * 1.2).size() == 1
		for i in shape.size():
			var was := shape[i] - shape[i - 1]
			var turn := absf(was.angle_to(shape[(i + 1) % shape.size()] - shape[i]))
			if turn > 0.02: ok.append(shape[i])
			fits = fits and turn < 2.7 and was.length() > bevel * 3.0
		super(ok, y, color, bevel if fits else 0.0, deep)

func _init() -> void: kit = Tidy.new()

func build() -> void:
	kit.look("pale")
	kit.stones.assign(kit.stones.map(func(c: Color) -> Color: return c.darkened(0.24)))
	kit.floor_kind = "rings"
	kit.slab = 1.35
	kit.cracked = 0.08
	kit.missing = 0.03
	kit.hills = 0.4
	kit.trees = 8
	outline = PackedVector2Array([
		Vector2(-15.5, -15), Vector2(-9, -15.15), Vector2(-3.6, -15), Vector2(-3.6, -17.4), Vector2(1, -17.4), Vector2(1, -15), Vector2(8.4, -15),
		Vector2(11.2, -12.2), Vector2(15.4, -11.2), Vector2(19, -7.2), Vector2(19.15, 4.6), Vector2(19, 10.4), Vector2(14.6, 15),
		Vector2(2.6, 15.15), Vector2(-2.6, 15.15), Vector2(-13.4, 15), Vector2(-19, 10), Vector2(-19, 4.6), Vector2(-21.2, 4.6), Vector2(-21.2, -0.4), Vector2(-19, -0.4), Vector2(-19, -10.6)])
	hero_at = Vector3(1.2, 0, 8.6)
	foe_at = Vector3(-1.6, 0, -9.0)
	show_at = Vector3(0, 0, 8.4)
	spots = [Vector3(-1.6, 0, -9.0), Vector3(-4.2, 0, -6.8), Vector3(1.8, 0, -6.6), Vector3(5.2, 0, -7.6), Vector3(-6.2, 0, -9.4), Vector3(2.6, 0, -10.4),
		Vector3(-3.6, 0, -12.2), Vector3(0.4, 0, -13.0), Vector3(6.6, 0, -11.2), Vector3(-9.6, 0, -11.0), Vector3(12.4, 0, -8.6), Vector3(-13.2, 0, -8.4)]
	_fountain()
	solid_round(Vector2(8.8, 5.0), 1.1); _helmet(_place(Vector2(8.8, 5.0), 24.0, Vector3(-0.62, 0, -0.22), 0.52))
	solid_box(Vector2(9.6, -5.6), Vector2(1.9, 1.4), 12.0); _shield(_place(Vector2(9.45, -4.9), 12.0, Vector3(-0.68, 0, 0.1)))
	solid_round(Vector2(-8.2, -6.0), 0.7); _sword(_place(Vector2(-8.2, -6.0), -16.0, Vector3(-0.36, 0, -0.14)))
	solid_box(Vector2(-9.7, 5.5), Vector2(3.6, 1.7), -18.0); _cart(_place(Vector2(-9.4, 5.4), -18.0))
	# чем закрыт каждый отрезок края. Где ноль, там кладки нет, а стоят дома, лавки и завалы
	for i: int in [0, 1, 3, 5, 6, 7, 8, 9, 11, 13, 16, 18, 20]: rim_wall(0.0, i, i + 1)
	for i: int in [2, 4, 17, 19, 21]: rim_wall(2.2, i, i + 1)
	rim_wall(1.3, 10, 11)
	rim_wall(0.9, 15, 16)
	for i: int in [12, 14]: rim_wall(0.55, i, i + 1)
	_house(0, 2.7, true, PLASTER)
	_house(1, 2.3, false, "7b7a76")
	_house(5, 2.9, true, "8a7f72")
	_house(20, 2.2, false, "847a6a")
	for i: int in [6, 7, 8]: _fallen(i)
	_stub(Vector2(12.6, -18.4), Vector2(20.6, -17.6), 1.2, 3.0, PLASTER)
	_stub(Vector2(20.8, -17.4), Vector2(20.9, -8.6), 3.0, 0.9, PLASTER)
	for i: int in [11, 16]: _goods(i)
	for q: Array in [[Vector2(-26, 9.5), Vector2(6, 5), 8.0, 1.1], [Vector2(-25, -7.5), Vector2(5, 6), -4.0, 1.8], [Vector2(-12, 20.5), Vector2(7, 4.5), 3.0, 0.5], [Vector2(9.5, 20.8), Vector2(6, 4.5), -6.0, 0.5], [Vector2(25.5, 10.5), Vector2(5, 6.5), 5.0, 1.0], [Vector2(26, -1), Vector2(5, 7), -3.0, 1.6]]: _ruin(q[0], q[1], q[2], q[3])
	_road(Vector2(-0.45, -4.8), Vector2(-1.3, -17.4))
	_road(Vector2(-4.8, 0.6), Vector2(-21.2, 2.1))
	_road(Vector2(0, 4.8), Vector2(0, 15))
	_stalls(9)
	for i: int in [3, 18, 13]: _barricade(i, 0.7 if i == 13 else 1.5)
	for q: Array in [[Vector2(-4.05, -14.75), true], [Vector2(1.45, -14.75), false], [Vector2(-18.75, 5.05), false], [Vector2(-18.75, -0.85), true], [Vector2(19.5, 5.1), true], [Vector2(-3.0, 15.4), true]]: _post(q[0], 2.0 if q[0].y < 6.0 else 0.8, q[1])
	_weeds(110)
	for x: float in [-4.9, 2.3]: kit.banner(Vector2(x, -14.7), Color(0.42, 0.07, 0.06), 0.0, 3.0)

## Закат: низкое тёплое солнце, длинные тени.
func mood() -> Dictionary: return {moon = Color(1.0, 0.80, 0.60), moon_energy = 1.05, moon_from = Vector2(-34, -50), ambient = Color(0.46, 0.53, 0.78), ambient_energy = 0.48, sky = Color(0.12, 0.11, 0.14), fog = Color(0.17, 0.15, 0.18)}

## Где стоит вещь: точка на полу, поворот в градусах, наклон, высота.
static func _place(at: Vector2, turn := 0.0, lean := Vector3.ZERO, y := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, -deg_to_rad(turn)) * Basis.from_euler(lean), v3(at, y))

## Брусок вещи t: середина и поворот в её координатах.
func _bit(t: Transform3D, at: Vector3, size: Vector3, color: Variant, turn := Vector3.ZERO) -> void:
	kit.stone(t * Transform3D(Basis.from_euler(turn), at), size, MapKit.tint(color) if color is String else color, 0.025, 0.006)

func _tub(t: Transform3D, at: Vector3, low_r: float, top_r: float, high: float, color: String, sides := 10, turn := Vector3.ZERO) -> void:
	kit.drum(t * Transform3D(Basis.from_euler(turn), at), low_r, top_r, high, MapKit.tint(color), sides)

## Место вдоль отрезка контура: x по нему, z внутрь площади.
func _front(i: int) -> Transform3D:
	var a := outline[i]
	return _place(a, rad_to_deg((outline[(i + 1) % outline.size()] - a).angle()))
func _long(i: int) -> float: return outline[i].distance_to(outline[(i + 1) % outline.size()])

# ================================================================ фонтан и рыцарь
## Чаша с низким бортом: не войти, но стреляют поверх. Прячет только постамент.
func _fountain() -> void:
	var rim := PackedVector2Array()
	for i in 8: rim.append(Vector2.from_angle(TAU * (i + 0.5) / 8.0) * 3.0)
	pit(rim)
	solid_round(Vector2.ZERO, 1.15)
	for i: int in [3, 7]: kit.fire(v3(rim[i] * 0.93, 1.06))
	if not kit.on: return
	# вокруг чаши пояс клиньев, светлых и тёмных
	for i in 24:
		var w := ring_piece(Vector2.ZERO, 3.1, 4.9, TAU * i / 24.0, TAU * (i + 1) / 24.0, 3)
		kit._lay(w, kit.tone(v3(w[0])).lerp(Color.BLACK, 0.6 if i % 2 == 0 else 0.1))
		kit.bare.append(w)
	for i in 8:
		var mid := rim[i].lerp(rim[(i + 1) % 8], 0.5)
		kit.plate(PackedVector2Array([Vector2.ZERO, rim[i], rim[(i + 1) % 8]]), 0.05, kit.tone(v3(mid), 0.35).lerp(Color.BLACK, 0.45))
		var t := _place(mid * 0.91, rad_to_deg(mid.angle()) - 90.0)
		if i == 0:
			# сюда рыцарь и упал
			for x: float in [-0.95, 0.9]: _bit(t, Vector3(x, 0.24, 0), Vector3(0.6, 0.5, 0.5), null)
			for k in 9: kit.rock(t * Vector3(kit.r(-0.8, 0.8), 0.08, kit.r(-1.0, 0.5)), kit.r(0.12, 0.3))
		else:
			for x: float in [-0.55, 0.55]: _bit(t, Vector3(x, 0.28, 0), Vector3(1.08, 0.58, 0.46), null)
		var p := _place(rim[i] * 0.93, 45.0 * i + 22.5)
		_bit(p, Vector3(0, 0.36, 0), Vector3(0.6, 0.74, 0.6), null)
		if i == 3 or i == 7: _bowl(rim[i] * 0.93, 0.74)
	for k in 14:
		var q := Vector2.from_angle(kit.r(0, TAU)) * kit.r(1.4, 2.3)
		if k < 6: kit.tuft(v3(q, 0.05), kit.r(0.9, 1.5))
		else: kit.rock(v3(q, 0.08), kit.r(0.06, 0.18))
	var up := _place(Vector2.ZERO, 22.5)
	kit.drum(up, 1.35, 1.3, 0.22, null, 8)
	kit.drum(up.translated(Vector3.UP * 0.2), 1.05, 0.95, 0.52, null, 8)
	kit.drum(up.translated(Vector3.UP * 0.7), 1.18, 1.18, 0.16, null, 8)
	for s: float in [-1.0, 1.0]: _boot(_place(Vector2(0.34 * s, -0.12), -9.0 * s, Vector3.ZERO, 0.86), 0.72 if s < 0.0 else 0.46, s)

func _boot(t: Transform3D, high: float, s: float) -> void:
	_bit(t, Vector3(0, 0.13, 0.12), Vector3(0.40, 0.26, 0.66), BRONZE)
	_bit(t, Vector3(0, 0.09, 0.54), Vector3(0.32, 0.18, 0.34), BRONZE)
	_bit(t, Vector3(0, 0.06, 0.78), Vector3(0.17, 0.12, 0.22), SHINE)
	var slope := Vector3(0.45 * s, 1, 0.3).normalized()
	var at := t * Transform3D(Basis.IDENTITY, Vector3(0, 0.2, -0.02))
	kit.drum(at, 0.21, 0.28, high, MapKit.tint(BRONZE), 8, false, slope)
	kit.drum(at.translated(Vector3.UP * high), 0.21, 0.21, 0.015, MapKit.tint(HOLE), 8, false, slope)

## Шлем с прорезью и гребнем, как у живых рыцарей, только в рост человека.
func _helmet(t: Transform3D) -> void:
	if not kit.on: return
	_tub(t, Vector3(0, -0.55, 0), 0.80, 0.90, 1.35, BRONZE, 14)
	_tub(t, Vector3(0, 0.80, 0), 0.90, 0.64, 0.34, BRONZE, 14)
	_tub(t, Vector3(0, 1.14, 0), 0.64, 0.14, 0.2, BRONZE, 14)
	for a: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
		var turn := Vector3(0, a, 0)
		var out := Basis.from_euler(turn) * Vector3.BACK
		_bit(t, out * 0.90 + Vector3.UP * 0.60, Vector3(0.47, 0.15, 0.12), SHINE, turn)
		_bit(t, out * 0.88 + Vector3.UP * 0.44, Vector3(0.47, 0.18, 0.08), HOLE, turn)
		_bit(t, out * 0.88 + Vector3.UP * 0.29, Vector3(0.47, 0.12, 0.12), SHINE, turn)
	_bit(t, Vector3(0, -0.12, 0.86), Vector3(0.15, 0.8, 0.16), SHINE)
	for x: float in [-0.42, -0.26, 0.26, 0.42]: for y: float in [-0.05, -0.25]: _bit(t, Vector3(x, y, sqrt(0.70 - x * x)), Vector3(0.07, 0.1, 0.06), HOLE)
	var top: Array[Vector2] = [Vector2(0.94, 0.70), Vector2(0.92, 0.88), Vector2(0.68, 1.20), Vector2(0.17, 1.42), Vector2(-0.17, 1.42), Vector2(-0.68, 1.20), Vector2(-0.92, 0.88), Vector2(-0.94, 0.2)]
	for k in top.size() - 1:
		var way := top[k + 1] - top[k]
		var mid := (top[k] + top[k + 1]) * 0.5
		_bit(t, Vector3(0, mid.y, mid.x), Vector3(0.16, 0.28, way.length() + 0.1), CREST, Vector3(atan2(way.y, -way.x), 0, 0))
	_shards(Vector2(t.origin.x, t.origin.z), 1.15, 9)

## Щит откинулся на обломок колонны. t: остриё.
func _shield(t: Transform3D) -> void:
	if not kit.on: return
	var half := func(y: float) -> float: return 0.95 * (1.0 if y > 1.4 else 1.0 - pow(1.0 - maxf(y, 0.0) / 1.4, 1.9))
	for k in 9: _bit(t, Vector3(0, 0.13 + 0.25 * k, 0), Vector3(half.call(0.13 + 0.25 * k) * 2.0 - 0.06, 0.26, 0.10), BRONZE)
	for s: float in [-1.0, 1.0]:
		for k in 7:
			var a := Vector2(half.call(0.33 * k) * s, 0.33 * k)
			var b := Vector2(half.call(0.33 * (k + 1)) * s, 0.33 * (k + 1))
			_bit(t, Vector3((a.x + b.x) * 0.5, (a.y + b.y) * 0.5, 0.02), Vector3(0.13, a.distance_to(b) + 0.06, 0.18), SHINE, Vector3(0, 0, (b - a).angle() - PI * 0.5))
	_bit(t, Vector3(0, 2.32, 0.02), Vector3(2.02, 0.14, 0.18), SHINE)
	_bit(t, Vector3(0, 1.18, 0.05), Vector3(0.24, 2.1, 0.09), GOLD)
	_bit(t, Vector3(0, 1.55, 0.05), Vector3(1.78, 0.24, 0.09), GOLD)
	var at := t.origin + Basis(Vector3.UP, t.basis.get_euler().y) * Vector3(0.1, 0.4, -1.25)
	kit.drum(Transform3D(Basis.from_euler(Vector3(0, t.basis.get_euler().y + 0.2, PI * 0.5)), at + Vector3(0.55, 0, 0)), 0.46, 0.46, 1.15, null, 12, true)
	_shards(Vector2(t.origin.x, t.origin.z), 0.45, 5)

func _sword(t: Transform3D) -> void:
	if not kit.on: return
	_bit(t, Vector3(0, 0.45, 0), Vector3(0.62, 1.4, 0.12), BRONZE)
	_bit(t, Vector3(0, 0.45, 0), Vector3(0.15, 1.3, 0.17), SHINE)
	_bit(t, Vector3(0, 1.22, 0), Vector3(1.6, 0.18, 0.24), SHINE)
	for s: float in [-1.0, 1.0]: _bit(t, Vector3(0.78 * s, 1.15, 0), Vector3(0.18, 0.36, 0.27), BRONZE)
	_tub(t, Vector3(0, 1.28, 0), 0.09, 0.08, 0.46, OLD, 6)
	_tub(t, Vector3(0, 1.74, 0), 0.12, 0.17, 0.12, SHINE, 8)
	_tub(t, Vector3(0, 1.86, 0), 0.17, 0.08, 0.1, SHINE, 8)
	_shards(Vector2(t.origin.x, t.origin.z), 0.7, 10)

## Вздыбленные плиты вокруг того, что упало.
func _shards(at: Vector2, far: float, n: int) -> void:
	for i in n:
		var a := TAU * i / n + kit.r(-0.25, 0.25)
		var p := at + Vector2.from_angle(a) * (far + kit.r(-0.1, 0.2))
		kit.stone(_place(p, rad_to_deg(a) + kit.r(-25, 25), Vector3(kit.r(-0.1, 0.1), 0, kit.r(0.2, 0.55)), 0.04), Vector3(kit.r(0.35, 0.7), 0.13, kit.r(0.35, 0.65)))

# ================================================================ рынок
func _crate(t: Transform3D, k := 0.7) -> void:
	_bit(t, Vector3(0, k * 0.5, 0), Vector3.ONE * k, WOOD)
	for s: float in [-1.0, 1.0]:
		_bit(t, Vector3(0, k, k * 0.42 * s), Vector3(k * 1.04, 0.06, 0.12), OLD)
		_bit(t, Vector3(k * 0.42 * s, k * 0.5, k * 0.5), Vector3(0.12, k * 1.02, 0.05), OLD)
	_bit(t, Vector3(0, k * 0.5, k * 0.5), Vector3(0.1, k * 1.1, 0.04), OLD, Vector3(0, 0, 0.72))

func _barrel(t: Transform3D, k := 1.0) -> void:
	_tub(t, Vector3.ZERO, 0.27 * k, 0.34 * k, 0.4 * k, WOOD)
	_tub(t, Vector3.UP * 0.4 * k, 0.34 * k, 0.28 * k, 0.38 * k, WOOD)
	for y: float in [0.14, 0.58]: _tub(t, Vector3.UP * y * k, 0.335 * k, 0.335 * k, 0.07 * k, IRON)
	_tub(t, Vector3.UP * 0.775 * k, 0.23 * k, 0.23 * k, 0.012, OLD)

func _sack(at: Vector3, k := 0.36) -> void: kit.rock(at + Vector3.UP * k * 0.45, k, MapKit.tint("85775c"), 0.75)

func _wheel(t: Transform3D, k := 0.55) -> void:
	_tub(t, Vector3(0, -0.05, 0), k, k, 0.1, OLD, 14)
	_tub(t, Vector3(0, -0.07, 0), k * 0.8, k * 0.8, 0.14, "2a211a", 14)
	_tub(t, Vector3(0, -0.11, 0), 0.1, 0.1, 0.22, OLD, 8)
	for i in 4: _bit(t, Vector3.ZERO, Vector3(k * 1.8, 0.17, 0.07), WOOD, Vector3(0, PI * i / 4.0, 0))

## Телега с добром: одно колесо отвалилось, она осела набок.
func _cart(t: Transform3D) -> void:
	if not kit.on: return
	var bed := t * Transform3D(Basis.from_euler(Vector3(0.07, 0, -0.10)), Vector3(0, 0.62, 0))
	for i in 5: _bit(bed, Vector3(0, 0, -0.6 + 0.3 * i), Vector3(2.8, 0.08, 0.28), WOOD)
	for s: float in [-1.0, 1.0]:
		for y: float in [0.2, 0.42]: _bit(bed, Vector3(0, y, 0.74 * s), Vector3(2.8, 0.14, 0.05), WOOD)
		for x: float in [-1.3, 0.0, 1.3]: _bit(bed, Vector3(x, 0.24, 0.79 * s), Vector3(0.09, 0.62, 0.07), OLD)
		_bit(bed, Vector3(-1.8, -0.2, 0.42 * s), Vector3(1.1, 0.08, 0.08), OLD, Vector3(0, 0, 0.3))
		_wheel(bed * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(-0.85, -0.05, 0.93 * s)))
	_wheel(bed * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.95, -0.05, -0.93)))
	_wheel(t * Transform3D(Basis.from_euler(Vector3(0.12, 0.3, 0)), Vector3(1.5, 0.09, 1.55)))
	_crate(bed.translated_local(Vector3(-0.85, 0.04, -0.2)), 0.72)
	_crate(bed * Transform3D(Basis(Vector3.UP, 0.4), Vector3(0.05, 0.04, -0.28)), 0.62)
	_barrel(bed.translated_local(Vector3(0.85, 0.04, -0.25)))
	for p: Vector3 in [Vector3(0.35, 0.04, 0.4), Vector3(-0.35, 0.04, 0.42), Vector3(1.05, 0.04, 0.42)]: _sack(bed * p)
	for i in 9: kit.rock(t * Vector3(kit.r(-1.2, 0.7), 0.08, kit.r(1.15, 1.9)), kit.r(0.10, 0.15), MapKit.tint(["6f7d45", "8a5a34"][i % 2]))

## Ряд лавок: прилавки, навесы в полоску, между ними бочки и ящики.
func _stalls(i: int) -> void:
	if not kit.on: return
	var t := _front(i)
	var x := 0.5
	for color: String in ["62342f", "66583a", "3b4e54"]:
		var q := t.translated_local(Vector3(x + 1.4, 0, 0))
		_bit(q, Vector3(0, 0.9, -0.45), Vector3(2.7, 0.08, 0.8), WOOD)
		for k in 4: _bit(q, Vector3(-0.99 + 0.66 * k, 0.44, -0.12), Vector3(0.62, 0.84, 0.06), OLD)
		for s: float in [-1.0, 1.0]:
			_bit(q, Vector3(1.3 * s, 0.9, -0.1), Vector3(0.11, 1.8, 0.11), OLD)
			_bit(q, Vector3(1.3 * s, 1.1, -1.8), Vector3(0.11, 2.2, 0.11), OLD)
		var torn := kit.rng.randi() % 7
		for k in 7:
			if k == torn: _bit(q, Vector3(-1.14 + 0.38 * k, 1.0, -0.02), Vector3(0.34, 1.3, 0.03), color if k % 2 == 0 else CLOTH, Vector3(0.05, 0, 0.1)); continue
			var hue := color if k % 2 == 0 else CLOTH
			_bit(q, Vector3(-1.14 + 0.38 * k, 1.98 + kit.r(-0.02, 0.02), -0.95), Vector3(0.375, 0.03, 1.95), hue, Vector3(0.21, 0, 0))
			_bit(q, Vector3(-1.14 + 0.38 * k, 1.68, 0.02), Vector3(0.36, 0.24, 0.025), hue)
		for k in 7: kit.rock(q * Vector3(kit.r(-1.2, 1.2), 1.0, kit.r(-0.7, -0.2)), kit.r(0.08, 0.13), MapKit.tint(["6f7d45", "8a5a34", "8a7748"][kit.rng.randi() % 3]))
		_crate(q * Transform3D(Basis(Vector3.UP, kit.r(-0.3, 0.3)), Vector3(kit.r(-0.6, 0.6), 0, -1.3)), 0.6)
		x += 3.9
		_barrel(t.translated_local(Vector3(x - 0.5, 0, -0.45)))
		if color != "3b4e54": _sack(t * Vector3(x - 0.75, 0, -1.0), 0.4)

# ================================================================ город вокруг
## Трава в щелях мостовой: у края густо, к середине пусто.
func _weeds(n: int) -> void:
	if not kit.on: return
	while n > 0:
		var p := Vector2(kit.r(-19, 19), kit.r(-15, 15))
		var in_ := -_to_poly(p, outline)
		if in_ < 0.1 or in_ > 4.0 * kit.rng.randf(): continue
		kit.tuft(v3(p, -0.02), kit.r(0.8, 1.6))
		n -= 1

## Дом у края: каменный низ, штукатурка в тёмной раме, дверь и окна. roof: крыша цела, иначе верх обвалился.
func _house(i: int, high: float, roof: bool, color: String) -> void:
	if not kit.on: return
	var t := _front(i)
	var long := _long(i)
	var bays := roundi(long / 1.75)
	var w := long / bays
	var door := kit.rng.randi_range(1, bays - 2) if bays > 2 else 0
	for k in bays:
		var x := (k + 0.5) * w
		var h := high if roof else high - kit.r(0.0, 0.9)
		_bit(t, Vector3(x, 0.38, -0.30), Vector3(w * 0.98, 0.8, 0.52), null)
		_bit(t, Vector3(x, (h + 0.75) * 0.5, -0.32), Vector3(w, h - 0.75, 0.3), color)
		_bit(t, Vector3(k * w + 0.08, h * 0.5 + 0.38, -0.28), Vector3(0.18, h - 0.7, 0.36), OLD)
		_bit(t, Vector3(x, 0.84, -0.28), Vector3(w, 0.15, 0.38), OLD)
		if roof: _bit(t, Vector3(x, high - 0.1, -0.28), Vector3(w, 0.18, 0.38), OLD)
		if k == door:
			_bit(t, Vector3(x, 0.98, -0.22), Vector3(1.0, 1.96, 0.42), HOLE)
			for s: float in [-1.0, 1.0]: _bit(t, Vector3(x + 0.56 * s, 1.0, -0.2), Vector3(0.14, 2.05, 0.48), OLD)
			_bit(t, Vector3(x, 2.05, -0.2), Vector3(1.3, 0.16, 0.5), OLD)
			_bit(t, Vector3(x + 0.1, 0.95, 0.02), Vector3(0.9, 1.85, 0.06), WOOD, Vector3(0, 0.3, 0.05))
		elif h > 1.9:
			_bit(t, Vector3(x, 1.52, -0.22), Vector3(0.78, 0.86, 0.36), HOLE)
			_bit(t, Vector3(x, 1.06, -0.16), Vector3(1.0, 0.09, 0.42), OLD)
			_bit(t, Vector3(x, 1.52, -0.18), Vector3(0.06, 0.86, 0.36), OLD)
			for s: float in [-1.0, 1.0]: if kit.rng.randf() < 0.75: _bit(t, Vector3(x + 0.57 * s, 1.5, -0.1), Vector3(0.36, 0.86, 0.05), WOOD, Vector3(0, 0, kit.r(-0.05, 0.05) if kit.rng.randf() < 0.7 else 0.3))
	_bit(t, Vector3(long - 0.08, high * 0.5 + 0.2, -0.28), Vector3(0.18, high - 0.5, 0.36), OLD)
	for s: float in [0.15, long - 0.15]: for k in 3:
		var h := high + 0.43 + 0.62 * k if roof else high * (0.9 - 0.25 * k)
		_bit(t, Vector3(s, h * 0.5, -0.95 - k), Vector3(0.3, h, 0.99), color)
	if not roof:
		for k in 3: _bit(t, Vector3(kit.r(1.0, long - 1.0), 0.5, kit.r(-3.0, -1.2)), Vector3(0.16, 0.16, kit.r(2.0, 3.0)), OLD, Vector3(kit.r(-0.5, 0.3), kit.r(-0.8, 0.8), 0))
		return
	var slope := Vector3(0.55, 0, 0)
	var n := ceili((long + 0.6) / 1.5)
	for row in 7:
		var at := Vector3(0, high + 0.02 + row * 0.29, 0.38 - row * 0.47)
		for k in n:
			if kit.rng.randf() < 0.07 + 0.02 * row: continue
			_bit(t, at + Vector3(-0.3 + (k + 0.5) * (long + 0.6) / n, kit.r(-0.02, 0.02), 0), Vector3((long + 0.6) / n * 0.985, 0.07, 0.62), ["4a4a50", "53504f", "43464d"][kit.rng.randi() % 3], slope)
	for k in bays + 1: _bit(t, Vector3(k * w, high + 0.80, -1.1), Vector3(0.12, 0.12, 3.9), OLD, slope)
	_bit(t, Vector3(long * 0.5, high + 2.0, -3.0), Vector3(long + 0.7, 0.16, 0.3), "3b3b40")
	_bit(t, Vector3(long * 0.72, high + 1.5, -2.0), Vector3(0.75, 2.4, 0.75), null)
	_bit(t, Vector3(long * 0.72, high + 2.74, -2.0), Vector3(0.95, 0.14, 0.95), null)

## Рухнувший дом: куча кладки, черепицы и балок сползла на площадь.
func _fallen(i: int) -> void:
	if not kit.on: return
	var t := _front(i)
	var long := _long(i)
	for k in int(long * 5.5):
		var z := -absf(kit.rng.randfn(0.0, 1.9))
		var at := Vector3(kit.r(-0.3, long + 0.3), 1.35 * sin(minf(-z / 3.6, 1.0) * 1.9), z - 0.4)
		var turn := Basis.from_euler(Vector3(kit.r(-0.5, 0.5), kit.r(0, PI), kit.r(-0.5, 0.5)))
		kit.stone(t * Transform3D(turn, at), Vector3(kit.r(0.4, 1.0), kit.r(0.25, 0.5) if k % 4 < 3 else 0.09, kit.r(0.35, 0.65)), [null, null, MapKit.tint(PLASTER), MapKit.tint("4a4a50")][k % 4])
	for k in int(long * 0.9): _bit(t, Vector3(kit.r(0.3, long - 0.3), 1.15, kit.r(-2.6, -1.2)), Vector3(0.2, 0.2, kit.r(2.2, 3.6)), OLD, Vector3(kit.r(-0.2, 0.5), kit.r(-0.9, 0.9), 0))
	for k in int(long * 2.0): kit.rock(t * Vector3(kit.r(0, long), 0.04, kit.r(-0.3, 0.7)), kit.r(0.07, 0.2))

## Остаток стены от a до b: высота от high до low, верх рваный, низ уходит в землю.
func _stub(a: Vector2, b: Vector2, high: float, low: float, color: Variant = null) -> void:
	if not kit.on: return
	var t := _place(a, rad_to_deg((b - a).angle()))
	var n := ceili(a.distance_to(b) / 1.8)
	var w := a.distance_to(b) / n
	for k in n:
		var h := lerpf(high, low, (k + 0.5) / n) * kit.r(0.8, 1.12)
		_bit(t, Vector3((k + 0.5) * w, h * 0.5 - 0.3, 0), Vector3(w * 0.99, h + 0.6, 0.38), color)
		if color != null and h > 1.0: _bit(t, Vector3(k * w, h * 0.45, 0), Vector3(0.17, h * 0.95, 0.46), OLD)

func _ruin(at: Vector2, size: Vector2, turn: float, high: float) -> void:
	var q := rect(at, size, turn)
	for i in 4: _stub(q[i], q[(i + 1) % 4], high * (1.0 if i % 2 == 0 else 0.35), high * (0.35 if i % 2 == 0 else 1.0), "7b7468" if i < 2 and high > 0.7 else null)
	if not kit.on: return
	for k in 3: _bit(_place(at, turn), Vector3(kit.r(-0.3, 0.3) * size.x, 0.25, kit.r(-0.3, 0.3) * size.y), Vector3(0.18, 0.18, kit.r(2.0, 3.4)), OLD, Vector3(kit.r(-0.15, 0.15), kit.r(0, 3), 0))

## Дорога от фонтана к улице: ряды крупных тёмных плит.
func _road(a: Vector2, b: Vector2, wide := 2.7) -> void:
	if not kit.on: return
	var turn := rad_to_deg((b - a).angle())
	var t := _place(a, turn)
	var x := 0.0
	while x < a.distance_to(b):
		var w := kit.r(0.8, 1.15)
		var cut := kit.r(-0.45, 0.45)
		for s: Vector2 in [Vector2(-wide * 0.5, cut), Vector2(cut, wide * 0.5)]:
			var q := PackedVector2Array()
			for c: Vector2 in [Vector2(x, s.x), Vector2(x + w, s.x), Vector2(x + w, s.y), Vector2(x, s.y)]: q.append(v2(t * v3(c)))
			kit._lay(q, kit.tone(v3(q[0])).lerp(Color.BLACK, 0.45))
		x += w
	kit.bare.append(rect((a + b) * 0.5, Vector2(a.distance_to(b), wide), turn))

## Бочки, ящики и мешки вдоль края, за ними низкая стена.
func _goods(i: int) -> void:
	var t := _front(i)
	kit.masonry(v2(t * Vector3(0, 0, -1.5)), v2(t * Vector3(_long(i), 0, -1.5)), 0.9, 0.6)
	if not kit.on: return
	var x := 0.5
	while x < _long(i) - 0.4:
		var q := t * Transform3D(Basis(Vector3.UP, kit.r(-0.35, 0.35)), Vector3(x, 0, kit.r(-0.7, -0.5)))
		match kit.rng.randi() % 4:
			0: _crate(q, kit.r(0.65, 0.85)); x += 1.0
			1: _barrel(q); x += 0.8
			2:
				_barrel(q * Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0.4, 0.32, 0))); x += 1.05
			3:
				for k in 3: _sack(q * Vector3(kit.r(-0.3, 0.3), 0.32 * (k / 2), kit.r(-0.3, 0.2)), kit.r(0.3, 0.38))
				x += 1.0

## Завал поперёк улицы: колья, доски, ящики. За ним видна мостовая.
func _barricade(i: int, high: float) -> void:
	if not kit.on: return
	var t := _front(i)
	var long := _long(i)
	for k in 10: for m in 4:
		if kit.rng.randf() > k * 0.1: _bit(t, Vector3((m + 0.5) * long / 4.0, k * 0.02 + kit.r(-0.02, 0.02), -1.3 - k * 0.85), Vector3(long / 4.0 * 0.97, 0.16, 0.82), kit.tone(t.origin).lerp(Color.BLACK, 0.45), Vector3(0, kit.r(-0.01, 0.01) * k, 0))
	for k in int(long / 0.55): _bit(t, Vector3((k + 0.5) * 0.55, high * 0.42, -0.5), Vector3(0.12, high * kit.r(1.0, 1.35), 0.12), OLD, Vector3(kit.r(0.1, 0.35), 0, kit.r(-0.3, 0.3)))
	for y: float in [0.35, 0.8]: _bit(t, Vector3(long * 0.5, high * y, -0.42), Vector3(long * 0.96, 0.2, 0.09), WOOD, Vector3(0, 0, kit.r(-0.05, 0.05)))
	_bit(t, Vector3(long * 0.4, high * 0.6, -0.34), Vector3(long * 0.6, 0.18, 0.08), WOOD, Vector3(0, 0, 0.16))
	if high > 1.0:
		_crate(t * Transform3D(Basis(Vector3.UP, 0.3), Vector3(long * 0.78, 0, -1.15)), 0.85)
		_barrel(t.translated_local(Vector3(long * 0.2, 0, -1.2)))

## Каменный столб на углу улицы, на нём чаша с огнём или ничего.
func _post(at: Vector2, high: float, fire: bool) -> void:
	if fire: kit.fire(v3(at, high + 0.42))
	if not kit.on: return
	for k in ceili(high / 0.5): kit.stone(_place(at, kit.r(-3, 3), Vector3.ZERO, 0.25 + k * high / ceili(high / 0.5)), Vector3(0.95, high / ceili(high / 0.5) * 0.98, 0.95))
	kit.stone(_place(at, 0.0, Vector3.ZERO, high + 0.06), Vector3(1.12, 0.16, 1.12))
	if fire: _bowl(at, high + 0.12)

func _bowl(at: Vector2, y: float) -> void:
	kit.drum(_place(at, 0.0, Vector3.ZERO, y), 0.17, 0.38, 0.24, MapKit.tint(IRON), 10)
	for k in 8: kit.rock(v3(at, y + 0.23) + Vector3(kit.r(-0.2, 0.2), kit.r(0, 0.05), kit.r(-0.2, 0.2)), kit.r(0.05, 0.09), MapKit.tint("1d1512"))
