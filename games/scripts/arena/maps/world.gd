class_name OpenWorld
extends "res://scripts/arena/maps/village.gd"
## Общая карта обычной игры, один сплошной мир: зал с ручьём, где герой приходит в себя, карниз над пропастью,
## лагерь гоблинов у выхода, луг на склоне горы, дорога на восток с двумя засадами и место деревни. Дорогу рисует Road. За южными воротами деревни большая зелёная зона с аванпостом (Wilds, Fort). Что здесь происходит с героем (сцены, свет, звуки), ведёт Journey. Картинку делает Land.
##
##   лагерь ── выход ── луг, тропа, разбитая телега ── засада гоблинов ── костёр солдат ── деревня
##     │
##   карниз │ пропасть, водопад
##     │
##   зал с ручьём

const SHORE := Vector2(-1.2, -2.0)    ## здесь герой лежит после ручья
const STUMBLE := Vector2(15.35, -15.5) ## самое узкое место карниза
const CAMP := Vector2(16.0, -41.5)     ## костёр гоблинов
const CHECK := Vector2(15.9, -33.4)    ## отсюда начинаешь заново, если погиб в лагере или дальше
const MOUTH := 30.6                    ## x, где кончается пещера
const MIDDLE := -41.5                  ## z середины луга: севернее склон вверх, южнее вниз
const CART := Vector2(60.5, -43.2)     ## разбитая телега
## Гоблины. В лагере четверо сидят на брёвнах у костра: спереди двое с дубинками, за огнём двое с камнями.
const CAMP_FOES: Array[Vector2] = [Vector2(14.6, -40.3), Vector2(17.7, -41.0), Vector2(15.0, -43.2), Vector2(17.5, -43.3)]
const CAMP_KINDS: Array[String] = ["goblin", "goblin", THROWER, THROWER]
## У телеги хобгоблин и гоблин ломают купол, ещё один сторожит тропу.
const CART_FOES: Array[Vector2] = [Vector2(63.8, -43.9), Vector2(62.3, -40.65), Vector2(57.0, -41.4)]
const CART_KINDS: Array[String] = [HOB, "goblin", "goblin"]
## Дорога в деревню. Гоблины сидят в кустах по обе стороны тропы, солдаты греются у костра прямо на ней.
const AMBUSH := Vector2(105.0, -42.0)
const AMBUSH_FOES: Array[Vector2] = [Vector2(103.4, -46.0), Vector2(107.4, -45.8), Vector2(105.8, -37.6), Vector2(101.8, -38.0), Vector2(110.8, -45.2), Vector2(110.2, -38.4)]
const AMBUSH_KINDS: Array[String] = ["goblin", "goblin", "goblin", "goblin_dagger", THROWER, THROWER]
const FIRE := Vector2(147.0, -44.4)    ## костёр солдат
const FIRE_FOES: Array[Vector2] = [Vector2(143.4, -41.4), Vector2(147.4, -42.0), Vector2(149.6, -44.0), Vector2(148.2, -46.9)]
const FIRE_KINDS: Array[String] = ["sword", "sword", "archer", "archer"]
const GATE := Vector2(182.0, -42.0)    ## западный вход в деревню, сюда ведёт огонёк
const HOME := Vector2(204.0, -42.0)    ## середина деревни
const HOME_SIZE := Vector2(40.0, 26.0)
const TOWN_FOES: Array[Vector2] = [HOME + Vector2(-9, -1.35), HOME + Vector2(-6.4, -8.35), HOME + Vector2(-2.5, 1.7), HOME + Vector2(5.6, -4.4)]
const TOWN_KINDS: Array[String] = ["sword", "sword", "archer", "archer"]
const CHIEF_FOES: Array[Vector2] = [HOME + Vector2(3.9, -8.2)]
const CHIEF_KINDS: Array[String] = ["heavy"]

## Все шайки карты по порядку пути. land: на какой земле гонятся за героем. done_by: кого надо перебить за одну жизнь, чтобы эта шайка больше не вернулась.
const BANDS: Array[Dictionary] = [
	{id = "camp", kinds = CAMP_KINDS, spots = CAMP_FOES, land = Rect2(0, -60, 29, 33), done_by = ["cart"]},
	{id = "cart", kinds = CART_KINDS, spots = CART_FOES, land = Rect2(40, -60, 46, 40), done_by = ["cart"]},
	{id = "ambush", kinds = AMBUSH_KINDS, spots = AMBUSH_FOES, land = Rect2(86, -60, 42, 40), done_by = ["ambush"]},
	{id = "fire", kinds = FIRE_KINDS, spots = FIRE_FOES, land = Rect2(126, -60, 46, 40), done_by = ["fire"]},
	{id = "village", kinds = TOWN_KINDS, spots = TOWN_FOES, land = Rect2(176, -62, 60, 44), done_by = ["village", "village_chief"]},
	{id = "village_chief", kinds = CHIEF_KINDS, spots = CHIEF_FOES, land = Rect2(176, -62, 60, 44), done_by = ["village", "village_chief"]},
	{id = Fort.ID, kinds = Fort.KINDS, spots = Fort.SPOTS, land = Fort.LAND, done_by = [Fort.ID]},
]
## Откуда герой начинает после гибели: самое дальнее место, до которого он дошёл. stone: где стоит камень с синими прожилками, INF: без камня.
const RESTS: Array[Dictionary] = [
	{at = CHECK, look = CAMP, stone = Vector2.INF},
	{at = Vector2(57.1, -41.4), look = CART_FRIEND, stone = Vector2.INF},   # только когда лекарь спасён
	{at = Vector2(92.5, -42.0), look = AMBUSH, stone = Vector2(93.2, -45.0)},
	{at = Vector2(130.0, -41.8), look = FIRE, stone = Vector2(130.6, -44.9)},
	{at = Vector2(177.0, -42.0), look = HOME, stone = Vector2.INF},
]
const THROWER := "goblin_stone"
const HOB := "hobgoblin"
const BEATS := 2
## Кого там надо спасти: лекарь сидит под куполом своего амулета.
const CART_FRIEND := Vector2(62.4, -42.4)

const STREAM: Array[Vector2] = [Vector2(6.0, -10.2), Vector2(5.4, -7.0), Vector2(3.6, -5.2), Vector2(0.2, -4.35), Vector2(-3.6, -4.1), Vector2(-7.0, -3.0), Vector2(-9.6, -2.3), Vector2(-13.0, -1.8)]
const TRAIL: Array[Vector2] = [Vector2(29, -41.3), Vector2(33.5, -41.0), Vector2(39, -39.2), Vector2(45, -40.0), Vector2(51, -43.0), Vector2(57, -43.0), Vector2(63, -41.0), Vector2(70, -41.6), Vector2(82, -42.5), Vector2(93, -41.8), Vector2(104, -42.6), Vector2(116, -41.6), Vector2(128, -42.4), Vector2(140, -41.4), Vector2(152, -41.8), Vector2(166, -42.6), Vector2(182, -42), Vector2(204, -42)]
const DEEP := 13.0
const LAKE := -12.0                    ## высота воды в пропасти

var art: Land
var road: Road
var chasm_edge := PackedVector2Array()
var river := PackedVector2Array()
var veil: ShaderMaterial              ## сияние в устье, пока герой внутри
var gloom: ShaderMaterial             ## и темнота внутри, пока он снаружи
var _day := 0.0

var ward: Ward                        ## купол над лекарем

var wilds: Wilds
var fort: Fort                        ## первый аванпост
var paved := Rect2()                  ## землю здесь кладёт Land, дальше свою рисует Wilds

var hamlet: Hamlet                    ## деревня, разрушенная или отстроенная
var _own: Array[int] = []             ## сколько препятствий и жителей на карте без деревни

## Ставит деревню: whole отстроенную, иначе разрушенную. Прежняя уходит вместе со своими стенами и жителями.
func settle(whole: bool) -> void:
	var lists: Array[Array] = [solids, lows, covers, folk, dummies]
	if hamlet:
		if hamlet.whole == whole: return
		for i in lists.size(): lists[i].resize(_own[i])
		hamlet.free()
	else: _own.assign(lists.map(func(q: Array) -> int: return q.size()))
	hamlet = Hamlet.new()
	hamlet.whole = whole
	hamlet.position = v3(HOME)
	add_child(hamlet)
	hamlet.lend(self)
	if _wide == 0: return                                               # карта ещё строится, поле посчитает сама
	var box := Rect2(Hamlet.BOX.position + HOME, Hamlet.BOX.size).grow(3.0)
	survey_box(box)

## Заново посчитать поле в этом прямоугольнике: там что-то появилось или исчезло.
func survey_box(box: Rect2) -> void:
	if _wide > 0: _survey(Rect2i(Vector2i(((box.position - _box.position) / CELL).floor()), Vector2i((box.size / CELL).ceil())).intersection(_grid.region))

func calm(p: Vector3) -> bool: return hamlet.calm(p)
## Куда смотрят гоблины: в огонь, на лекаря, на тропу.
func watch(p: Vector3) -> Vector3:
	if p.x < 30.0: return v3(CAMP)
	if fort.holds(v2(p)): return fort.watch(p)
	if p.x > 86.0:
		var at := v2(p)
		if at in AMBUSH_FOES: return v3(AMBUSH)
		if at in FIRE_FOES: return p + Vector3(-5, 0, 0) if at == FIRE_FOES[0] else v3(FIRE)
		return p + Vector3(-5, 0, 0)
	return p + Vector3(-5, 0, 1.0) if v2(p).distance_to(CART_FOES[2]) < 0.6 else v3(CART_FRIEND)

## 0 в пещере, 1 под открытым небом.
func day_at(p: Vector2) -> float: return 1.0 if p.x > 40.0 else smoothstep(29.6, 32.4, p.x + 0.8 * kit._noise.get_noise_2d(p.x * 1.4, p.y * 1.4))
func wet_at(p: Vector2) -> float: return _to_poly(p, river)
func path_at(p: Vector2) -> float:
	if p.x > 226.0 or p.y > -26.0 and p.x > 100.0: return Wilds.path_at(p)
	var d := INF
	for i in TRAIL.size() - 1: d = minf(d, _to_line(p, TRAIL[i], TRAIL[i + 1]))
	return minf(d, Hamlet.path_at(p - HOME))
func fits_ground(p: Vector2) -> bool: return pits.all(func(w: PackedVector2Array) -> bool: return _to_poly(p, w) > 0.3)

# ------------------------------------------------------------ свет
const INSIDE := {sky = Color(0.004, 0.006, 0.010), ambient = Color(0.50, 0.58, 0.74), ambient_energy = 0.72, fog = Color(0.02, 0.05, 0.09), fog_density = 0.010,
	moon = Color(0.80, 0.86, 1.0), moon_energy = 0.50, moon_from = Vector2(-62, -30)}
const OUTSIDE := {sky = Color(0.55, 0.72, 0.90), ambient = Color(0.70, 0.80, 0.95), ambient_energy = 0.62, fog = Color(0.66, 0.78, 0.90), fog_density = 0.003,
	moon = Color(1.0, 0.94, 0.80), moon_energy = 1.75, moon_from = Vector2(-48, -48)}

func mood() -> Dictionary:
	var out := {}
	for k: String in INSIDE: out[k] = lerp(INSIDE[k], OUTSIDE[k], _day)
	return out

## 0 глаза привыкли к пещере, 1 к дневному свету.
func shine(k: float, env: Environment, sun: DirectionalLight3D) -> void:
	_day = k
	light_up(env, sun)
	if kit.sheet: kit.sheet.set_shader_parameter("beyond", 1.0 - k)
	if veil: veil.set_shader_parameter("power", 1.0 - k); gloom.set_shader_parameter("power", k)

# ------------------------------------------------------------ из чего состоит
func build() -> void:
	kit.look("crypt")
	kit.around = "own"; kit.floor_kind = "none"; kit.rubble = 0.0; kit.tufts = 0.0
	hero_at = v3(SHORE)
	foe_at = hero_at + Vector3(0.6, 0, 5)
	show_at = Vector3(-1.2, 0, -0.5)
	art = Land.new(self)
	river = strip(STREAM, 2.5, 0.16)
	wilds = Wilds.new(self)
	_shape_of_world()
	pits = [chasm_edge, river]
	rim_wall(0.0)
	_hall()
	_ledge()
	_camp()
	_meadow()
	road = Road.new(self)
	road.build()
	wilds.build()
	fort = Fort.make(self)
	add_child(fort)
	banner_at = fort.banner_at
	rest_at = fort.rest_at
	settle(Story.stage == Story.Stage.HOME)

func _shape_of_world() -> void:
	var left := PackedVector2Array([Vector2(14.0, 2.6), Vector2(13.9, -3), Vector2(14.5, -8), Vector2(13.8, -12), Vector2(14.55, -15), Vector2(14.45, -16.5), Vector2(13.8, -21), Vector2(14.3, -26), Vector2(13.9, -31), Vector2(14.3, -37)])
	var right := PackedVector2Array([Vector2(18.2, 1.7), Vector2(17.1, -0.6), Vector2(16.8, -4), Vector2(17.3, -8), Vector2(16.5, -12), Vector2(16.25, -14.6), Vector2(16.3, -16.6), Vector2(17.0, -20), Vector2(16.7, -25), Vector2(17.3, -29), Vector2(18.4, -31.6)])
	chasm_edge = right.duplicate()
	chasm_edge.append_array(PackedVector2Array([Vector2(24, -32.3), Vector2(31.2, -31.8), Vector2(31.6, -20), Vector2(31.2, -8), Vector2(31.0, 2.4), Vector2(24, 2.0)]))
	var gallery := left.duplicate()
	gallery.append_array(PackedVector2Array([Vector2(17.7, -37), Vector2(17.9, -33.6), Vector2(18.6, -31.4), Vector2(24, -31.7), Vector2(30.6, -31.2), Vector2(30.9, -20), Vector2(30.5, -8), Vector2(30.3, 1.8), Vector2(24, 1.6), Vector2(18.2, 2.9)]))
	var parts: Array[PackedVector2Array] = [oval(Vector2(0, 0), Vector2(8.8, 6.4), 26, 0.06), strip([Vector2(6.5, 0.9), Vector2(10.5, 1.5), Vector2(15.4, 0.9)], 2.9, 0.18), gallery,
		oval(CAMP + Vector2(0.2, 0.2), Vector2(8.4, 6.3), 26, 0.06), strip([Vector2(22.5, -41), Vector2(27, -41.5), Vector2(32.5, -41)], 3.2, 0.15),
		PackedVector2Array([Vector2(31.6, -44.4), Vector2(35, -45.8), Vector2(41, -45.2), Vector2(47, -46.4), Vector2(52, -49.2), Vector2(58, -50.8), Vector2(66, -50.2), Vector2(71, -47.4), Vector2(76.5, -47.6), Vector2(77, -36.8), Vector2(71, -35.6), Vector2(65, -33.4), Vector2(56, -33.6), Vector2(50, -36.2), Vector2(43, -34.6), Vector2(36, -35.8), Vector2(31.6, -38.4)]), Road.shape(), rect(HOME, HOME_SIZE), wilds.zone]
	outline = parts[0]
	for i in range(1, parts.size()):
		var got := Geometry2D.merge_polygons(outline, parts[i])
		got = got.filter(func(q: PackedVector2Array) -> bool: return not Geometry2D.is_polygon_clockwise(q))
		got.sort_custom(func(a: PackedVector2Array, b: PackedVector2Array) -> bool: return MapKit._area(a) > MapKit._area(b))
		outline = got[0]
		if i == parts.size() - 2: paved = Rect2(outline[0], Vector2.ZERO); for p in outline: paved = paved.expand(p)
	paved = paved.grow(1.5)

## Мелочь ставим только там, где под ней пол.
func _free(mid: Vector2, r: Vector2, spare := 0.4) -> Vector2:
	for i in 30:
		var p := mid + Vector2(kit.r(-1, 1), kit.r(-1, 1)) * r
		if _to_poly(p, outline) < -spare and fits_ground(p): return p
	return Vector2.INF

# ------------------------------------------------------------ зал с ручьём
func _hall() -> void:
	art.trunk(Vector2(-5.0, 1.9), 0.62)
	art.trunk(Vector2(4.7, -1.5), 0.50)
	art.trunk(Vector2(2.6, 4.2), 0.42, 2.4)
	for q: Array in [[Vector2(-6.9, -0.4), 0.55], [Vector2(6.6, 3.1), 0.6], [Vector2(-2.9, 4.9), 0.5]]: boulder(q[0], q[1])
	if not kit.on: return
	# галька вдоль берега
	for i in 420:
		var t := kit.r(1.6, 6.2)
		var a := STREAM[int(t)].lerp(STREAM[int(t) + 1], t - int(t))
		var p := a + Vector2(kit.r(-0.6, 0.6), absf(kit.rng.randfn(0.0, 0.75)) + 1.12)
		if _to_poly(p, outline) > -0.1 or wet_at(p) < 0.02: continue
		var s := kit.r(0.05, 0.15)
		kit.rock(v3(p, s * 0.15 - 0.03), s, MapKit.tint(kit.pick(["6f7885", "59626f", "808895", "4c5562"])) * lerpf(0.6, 1.0, clampf(wet_at(p), 0.0, 1.0)), 0.55)
	# камни в самом ручье
	for q: Array in [[Vector2(-2.6, -4.5), 0.42], [Vector2(2.0, -4.9), 0.34], [Vector2(-6.0, -3.6), 0.38], [Vector2(-0.4, -5.3), 0.3]]: kit.rock(v3(q[0], -0.52), q[1], MapKit.tint("3d4653"))
	# дыры, откуда вода приходит и куда уходит: валуны сверху, внутри черно
	for q: Array in [[Vector2(3.9, -8.0), 1.25, 0.9], [Vector2(5.9, -8.9), 1.5, 2.3], [Vector2(7.2, -7.6), 1.2, 0.8], [Vector2(-10.0, -4.0), 1.2, 0.8], [Vector2(-11.0, -2.3), 1.4, 2.2], [Vector2(-10.2, -0.5), 1.0, 0.5], [Vector2(-8.4, -4.7), 1.0, 0.5], [Vector2(-9.2, -3.9), 0.9, 0.9]]: kit.rock(v3(q[0], q[2]), q[1], art.pick(Land.ROCK) * 0.7, 0.8)
	var line: Array[Vector3] = []
	var wide: Array[float] = []
	var shade: Array[Color] = []
	for i in STREAM.size() * 4 - 3:
		var k := mini(i / 4, STREAM.size() - 2)
		line.append(v3(STREAM[k].lerp(STREAM[k + 1], (i - k * 4) / 4.0), -0.42))
		wide.append(3.0)
		var t := float(i) / (STREAM.size() * 4 - 4)
		shade.append(Color(smoothstep(0.0, 0.16, t) * (1.0 - smoothstep(0.86, 1.0, t)), 0.12 if t < 0.3 else 0.0, 0, 1))
	art.water(line, wide, shade, {speed = 0.75, across = 1.6, glow = 0.30})
	for q: Array in [[Vector2(-6.6, 1.2), 11, 0.42, 1.5], [Vector2(3.7, -2.4), 8, 0.32, 1.1], [Vector2(-1.8, -6.0), 9, 0.34, 1.1], [Vector2(7.2, -0.7), 7, 0.30, 0.9], [Vector2(-3.8, 5.0), 9, 0.36, 1.1], [Vector2(3.6, 5.2), 7, 0.30, 0.8], [Vector2(-8.0, -1.4), 6, 0.28, 0.0], [Vector2(5.8, 4.0), 6, 0.26, 0.0], [Vector2(1.2, -6.15), 5, 0.24, 0.0], [Vector2(-4.4, 2.8), 4, 0.2, 0.0]]: art.patch(q[0], q[1], q[2], q[3])
	for i in 26:
		var p := _free(Vector2.ZERO, Vector2(8.4, 6.0), 0.15)
		if p != Vector2.INF and (absf(_to_poly(p, outline)) < 1.4 or wet_at(p) < 0.8): art.fern(p, kit.r(0.6, 1.1))

# ------------------------------------------------------------ карниз над пропастью
func _ledge() -> void:
	if not kit.on: return
	kit.cliff(chasm_edge, true, DEEP, -0.04)
	kit.cliff(river, true, 1.3, -0.04)
	art.skirt(river, 1.1)
	for i in chasm_edge.size() - 5:
		# обкрошенный край карниза
		for k in 5:
			var p := chasm_edge[i].lerp(chasm_edge[(i + 1) % chasm_edge.size()], kit.rng.randf()) + Vector2(kit.r(-0.16, 0.05), 0)
			var s := kit.r(0.07, 0.2)
			kit.rock(v3(p, -0.02), s, art.pick(Land.ROCK), 0.6)
	art.skirt(chasm_edge)
	_buttress()
	# озеро внизу: по форме пропасти, под стены не заходит
	var shore: PackedVector2Array = Geometry2D.offset_polygon(chasm_edge, 0.7)[0]
	art.pool(shore, LAKE, [Vector3(23.0, -30.0, 1.7), Vector3(29.6, -14.4, 0.8)], {speed = 0.22, across = 9.0, glow = 0.35, deep = Color(0.02, 0.11, 0.19), cover = 1.0})
	# большой водопад сбегает по уступам дальней стены, второй, тонкий, по правой
	_fall([Vector3(22.2, 2.6, -32.6), Vector3(22.3, 1.6, -31.4), Vector3(22.6, -3.2, -30.6), Vector3(23.3, -3.6, -30.2), Vector3(23.0, -7.4, -29.9), Vector3(22.7, -7.8, -29.7), Vector3(23.0, LAKE, -29.5)], [2.2, 3.0, 3.0, 4.0, 3.5, 4.4, 4.6], Vector3.RIGHT)
	_fall([Vector3(22.0, -3.4, -31.1), Vector3(20.9, -3.9, -30.8), Vector3(20.6, -8.6, -30.5), Vector3(20.9, LAKE, -30.2)], [0.9, 1.1, 1.0, 1.5], Vector3.RIGHT)
	_fall([Vector3(24.0, -7.6, -30.2), Vector3(25.2, -8.1, -29.9), Vector3(25.4, LAKE, -29.6)], [1.0, 1.1, 1.5], Vector3.RIGHT)
	_fall([Vector3(31.9, 0.6, -14.8), Vector3(31.0, 0.1, -14.6), Vector3(30.6, -4.6, -14.2), Vector3(30.2, -5.0, -14.5), Vector3(29.9, LAKE, -14.3)], [0.6, 0.8, 0.7, 1.1, 1.2], Vector3(0, 0, 1))
	# уступы, о которые бьётся вода, и камни вокруг истока
	for q: Array in [[Vector3(23.0, -4.3, -31.6), 1.25], [Vector3(21.2, -4.7, -31.5), 0.9], [Vector3(24.6, -8.7, -30.9), 1.15], [Vector3(22.6, -8.7, -31.1), 1.2], [Vector3(20.6, 1.0, -32.7), 1.15], [Vector3(24.0, 1.1, -32.8), 1.25], [Vector3(22.2, 3.2, -32.7), 1.25], [Vector3(20.9, 2.0, -32.3), 1.0], [Vector3(23.6, 2.1, -32.3), 1.0], [Vector3(30.9, -5.8, -14.4), 0.9], [Vector3(31.8, 0.5, -13.7), 0.8], [Vector3(31.9, 0.6, -15.8), 0.85], [Vector3(32.4, 1.1, -14.7), 0.8]]: kit.rock(q[0], q[1], art.pick(Land.ROCK) * 0.62, 0.7)
	art.splash(Vector3(23.0, LAKE + 0.1, -29.7), 3.6, 90, 4.2)
	art.splash(Vector3(23.2, -3.4, -30.7), 2.6, 34, 2.4)
	art.splash(Vector3(23.0, -7.6, -30.0), 3.0, 34, 2.4)
	art.splash(Vector3(29.8, LAKE + 0.1, -14.2), 1.2, 30, 3.0)
	art.mist(Vector3(23.0, LAKE + 0.6, -29.2), Vector3(3.0, 0.5, 1.4), 26, 3.2, Color(0.45, 0.72, 1.0), 0.8)
	art.mist(Vector3(29.4, LAKE + 0.4, -14.3), Vector3(0.9, 0.4, 0.9), 10, 2.0, Color(0.45, 0.72, 1.0), 0.6)
	for q: Array in [[Vector3(24, -7.5, -28), 14.0, 3.6], [Vector3(24, -7.0, -14), 14.0, 2.8], [Vector3(24.5, -7.0, -2), 13.0, 2.6]]:
		var l := OmniLight3D.new()
		l.light_color = Color(0.25, 0.60, 1.0)
		l.omni_range = q[1]; l.light_energy = q[2]; l.position = q[0]; l.light_specular = 0.0
		add_child(l)
	# каменные зубья со дна
	for i in 24:
		var foot := Vector3(kit.r(19.5, 30.0), -DEEP, kit.r(-29, 0))
		art.fang(foot, foot + Vector3(kit.r(-0.3, 0.3), kit.r(2.0, 7.5), kit.r(-0.3, 0.3)), kit.r(0.5, 1.2), 50.0)
	# редкие кристаллы маны, до них не добраться: растут из уступов на стене
	for q: Array in [[Vector3(30.7, -3.4, -23.5), 1.15, 1.6, Vector3.RIGHT], [Vector3(30.6, -6.2, -8.0), 0.9, 1.1, Vector3.RIGHT], [Vector3(27.2, -4.6, -31.4), 0.85, 1.0, Vector3.FORWARD]]:
		var foot: Vector3 = q[0]
		var into: Vector3 = q[3]
		var along := into.cross(Vector3.UP)
		for r: Array in [[0.0, 0.0, 0.62], [0.55, 0.35, 0.85], [0.35, -0.6, 0.6], [1.0, -0.1, 1.0]]: kit.rock(foot + into * float(r[0]) + along * float(r[1]) + Vector3.DOWN * 0.42, r[2], art.pick(Land.ROCK) * 0.75, 0.75)
		kit.crystal(foot + Vector3.DOWN * 0.12, q[1], Color(0.25, 0.62, 1.0), q[2])
	# грибы вдоль карниза у стены, их здесь поменьше
	for q: Array in [[Vector2(14.3, -4.6), 7, 0.32, 1.1], [Vector2(14.2, -11.3), 5, 0.26, 0.0], [Vector2(14.3, -20.3), 8, 0.34, 1.2], [Vector2(14.6, -27.4), 6, 0.28, 0.9], [Vector2(11.0, 0.35), 5, 0.26, 0.8], [Vector2(17.4, -34.9), 4, 0.22, 0.0]]: art.patch(q[0], q[1], q[2], q[3], 0.4)
	for q: Vector2 in [Vector2(14.3, -1.6), Vector2(14.5, -9.2), Vector2(14.3, -18.4), Vector2(14.7, -24.6), Vector2(9.2, 2.4)]: art.fern(q, kit.r(0.6, 0.95))

## Стена за водопадом видна до самой воды: иначе уступы и кристаллы будто висят в темноте.
func _buttress() -> void:
	for q: Array in [[Vector2(17.6, -32.0), Vector2(31.0, -31.8), Vector2(0, 1)], [Vector2(31.5, -31.0), Vector2(31.0, 1.5), Vector2(-1, 0)]]:
		var a: Vector2 = q[0]
		var b: Vector2 = q[1]
		var into: Vector2 = q[2]
		var n := ceili(a.distance_to(b) / 1.5)
		var last: Array[Vector3] = []
		for i in n + 1:
			var row: Array[Vector3] = []
			var p := a.lerp(b, float(i) / n)
			for k in 9: row.append(v3(p + into * (0.05 + 0.055 * k + kit.r(-0.05, 0.38)), -0.25 - (k * 1.6 + (kit.r(-0.35, 0.35) if k > 0 else 0.0))))
			if not last.is_empty():
				for k in 8:
					var c := art.pick(Land.ROCK) * lerpf(0.62, 0.34, k / 7.0)
					var face := v3(into, 0.2)
					kit._tri(kit._at(row[k]), last[k], row[k], row[k + 1], face, kit._vary(c, 0.12))
					kit._tri(kit._at(row[k]), last[k], row[k + 1], last[k + 1], face, kit._vary(c, 0.12))
			last = row

## Струя по точкам: между ними плавно, края рваные, у воды тает в пене.
func _fall(points: Array, wide: Array, side: Vector3) -> void:
	var line: Array[Vector3] = []
	var wides: Array[float] = []
	var shade: Array[Color] = []
	var n := (points.size() - 1) * 6
	for i in n + 1:
		var k := mini(i / 6, points.size() - 2)
		var t := (i - k * 6) / 6.0
		var p := (points[k] as Vector3).lerp(points[k + 1], t)
		p += side * kit.r(-0.10, 0.10)
		line.append(p)
		wides.append(lerpf(wide[k], wide[k + 1], t) * kit.r(0.88, 1.12))
		# на уступах и внизу вода белее
		var rough := pow(absf(t - 0.5) * 2.0, 3.0) * 0.35
		shade.append(Color(minf(1.0, minf(i * 0.5, (n - i) * 0.6 + 0.25)), 0.26 + rough + 0.3 * smoothstep(0.7, 1.0, float(i) / n), 0, 1))
	art.water(line, wides, shade, {speed = 3.4, across = maxf(0.6, wide[0] * 0.8), glow = 0.42, deep = Color(0.06, 0.22, 0.36), ragged = 0.38, cover = 0.94}, side)

# ------------------------------------------------------------ лагерь у выхода
func _camp() -> void:
	art.trunk(Vector2(10.6, -39.0), 0.5)
	# через костёр не пройти, но видно и снаряды летят
	var half := Vector2(0.3, 0)
	lows.append([CAMP - half, CAMP + half, 0.9])
	_shape(_low_body, Vector3(0.95, TALL, 0.95), CAMP, 0.0)
	_tent(Vector2(12.0, -45.0), 24.0)
	for q: Vector2 in [Vector2(19.9, -45.6), Vector2(20.8, -45.0), Vector2(21.3, -44.0)]: _barrel(q)
	_crate(Vector2(18.6, -46.2), 0.85, 8.0); _crate(Vector2(17.5, -46.5), 0.7, -14.0)
	boulder(Vector2(9.4, -42.4), 0.55)
	if not kit.on: return
	# мешки и свёрток рядом с бочками
	for q: Array in [[Vector2(19.0, -45.0), 0.34], [Vector2(18.5, -44.9), 0.28], [Vector2(22.0, -43.2), 0.32]]:
		kit.rock(v3(q[0], q[1] * 0.45), q[1], MapKit.tint("8a7450"), 0.85)
		kit.drum(Transform3D(Basis.IDENTITY, v3(q[0], q[1] * 1.0)), 0.08, 0.13, 0.12, MapKit.tint("6d5a3c"), 6)
	# костёр: камни кругом, поленья шалашиком
	for i in 11: kit.rock(v3(CAMP + Vector2.from_angle(TAU * i / 11.0) * 0.62, 0.05), kit.r(0.12, 0.18), MapKit.tint("4a4a4e"))
	for i in 5:
		var d := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 5.0)
		_log(v3(CAMP) + d * 0.42, v3(CAMP) - d * 0.06 + Vector3.UP * 0.5, 0.06, "3a2a1e", 6)
	kit.fire(v3(CAMP, 0.28))
	for q: Array in [[Vector2(14.6, -40.3), 40.0], [Vector2(17.7, -41.0), -70.0], [Vector2(15.0, -43.2), 20.0], [Vector2(17.5, -43.3), -28.0]]:
		var way := Vector2.from_angle(deg_to_rad(q[1])) * 0.7
		_log(v3(q[0] - way, 0.17), v3(q[0] + way, 0.17), 0.19, "4b3829", 8)
	# вертел над огнём
	for s: float in [-1.0, 1.0]: _log(v3(CAMP + Vector2(s * 0.85, 0)), v3(CAMP + Vector2(s * 0.85, 0), 1.05), 0.04, DARK, 5)
	_log(v3(CAMP + Vector2(-1.0, 0), 1.02), v3(CAMP + Vector2(1.0, 0), 1.02), 0.03, DARK, 5)
	kit.rock(v3(CAMP, 1.02), 0.17, MapKit.tint("6b3b26"), 0.8)
	for q: Vector2 in [Vector2(14.0, -44.3), Vector2(18.6, -42.7), Vector2(13.0, -40.4), Vector2(20.6, -42.6)]: _bones(q)
	_skull(Vector2(17.1, -39.7), 30.0); _skull(Vector2(13.4, -44.0), -40.0)
	for q: Array in [[Vector2(8.7, -40.2), 6, 0.28, 0.8], [Vector2(22.4, -38.6), 4, 0.22, 0.0], [Vector2(11.7, -36.7), 5, 0.24, 0.6]]: art.patch(q[0], q[1], q[2], q[3])
	_mouth()

## Шатёр из шкур на двух кольях.
func _tent(at: Vector2, turn: float) -> void:
	solid_box(at, Vector2(2.3, 2.5), turn)
	if not kit.on: return
	var o := _spot(at, turn)
	for s: float in [-1.0, 1.0]:
		for z: float in [-1.15, 1.2]: _log(o * Vector3(s * 1.2, 0, z), o * Vector3(-s * 0.16, 2.0, z), 0.05, DARK, 5)
		for k in 5:
			var z := -1.05 + 0.52 * k
			_board(o, Vector3(s * 0.56, 0.93, z), Vector3(0.05, 2.12, 0.55), ["7a5d3f", "6b5036", "856849"][k % 3], Basis(Vector3.BACK, s * 0.545) * Basis(Vector3.UP, kit.r(-0.05, 0.05)))
	_log(o * Vector3(0, 1.84, -1.35), o * Vector3(0, 1.84, 1.45), 0.05, DARK, 5)
	kit._tri(kit._at(o.origin), o * Vector3(-1.0, 0, -1.1), o * Vector3(1.0, 0, -1.1), o * Vector3(0, 1.8, -1.1), o.basis * Vector3.FORWARD, MapKit.tint("3d2e20"))
	kit._tri(kit._at(o.origin), o * Vector3(-1.02, 0.02, 0.9), o * Vector3(1.02, 0.02, 0.9), o * Vector3(0, 1.8, 0.9), o.basis * Vector3.BACK, MapKit.tint("140f0b"))
	_board(o, Vector3(0.62, 0.8, 1.22), Vector3(0.7, 1.5, 0.04), "7a5d3f", Basis(Vector3.BACK, 0.50) * Basis(Vector3.UP, -0.5))
	kit.stone(o * Transform3D(Basis(Vector3.UP, 0.2), Vector3(0, 0.03, 1.9)), Vector3(1.3, 0.06, 0.9), MapKit.tint("5b4632"))

func _bones(at: Vector2) -> void:
	for i in 5:
		var p := at + Vector2(kit.r(-0.45, 0.45), kit.r(-0.35, 0.35))
		var d := Vector2.from_angle(kit.r(0, TAU)) * kit.r(0.13, 0.24)
		_log(v3(p - d, 0.04), v3(p + d, 0.05), 0.028, "c9c2ab", 5)
		for s: float in [-1.0, 1.0]: kit.rock(v3(p + d * s, 0.05), 0.05, MapKit.tint("d3ccb6"))

func _skull(at: Vector2, turn: float) -> void:
	var o := _spot(at, turn)
	kit.rock(o * Vector3(0, 0.14, 0), 0.15, MapKit.tint("d3ccb6"), 0.95)
	kit.stone(o * Transform3D(Basis.IDENTITY, Vector3(0, 0.06, 0.11)), Vector3(0.15, 0.1, 0.12), MapKit.tint("c4bda6"), 0.02)
	for s: float in [-1.0, 1.0]: kit.rock(o * Vector3(s * 0.055, 0.155, 0.125), 0.036, MapKit.tint("17130f"))

## Устье пещеры: каменная арка и сияние снаружи.
func _mouth() -> void:
	# плечи прохода: груда камней от земли до верха, ничего не висит
	for q: Array in [[Vector3(29.6, 0.5, -44.6), 1.5], [Vector3(31.0, 0.4, -44.9), 1.5], [Vector3(30.2, 1.7, -45.2), 1.5], [Vector3(28.6, 1.6, -45.4), 1.3], [Vector3(31.8, 0.2, -46.2), 1.3], [Vector3(30.8, 2.6, -46.0), 1.2], [Vector3(30.1, 0.1, -38.5), 0.95], [Vector3(31.4, 0.0, -38.0), 0.9], [Vector3(29.0, 0.1, -38.2), 0.8]]: kit.rock(q[0], q[1], art.pick(Land.CLIFF) * 0.8, 0.85)
	# лёгкая дымка света в проходе; сам день снаружи даёт шейдер камня (beyond)
	veil = _veil([[24.0, 1.3, 0.0], [27.0, 2.0, 0.015], [30.0, 2.6, 0.045], [32.0, 4.5, 0.05], [34.5, 9.0, 0.0]], 0.12, 0.0, Color(1.0, 0.96, 0.86), 1.1)
	# а со двора внутри темно
	gloom = _veil([[29.6, 14.0, 0.0], [27.0, 14.0, 0.55], [22.5, 14.0, 0.93], [18.0, 16.0, 1.0], [2.0, 30.0, 1.0]], 3.6, 0.0, Color(0.012, 0.016, 0.026), 1.0)
	gloom.set_shader_parameter("power", 0.0)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.93, 0.78)
	l.light_energy = 2.6
	l.omni_range = 11.0
	l.position = Vector3(29.0, 2.0, -41.2)
	l.shadow_enabled = true
	add_child(l)

## Полотно вдоль x: каждая строка это x, половина ширины, плотность.
func _veil(rows: Array, y: float, rise: float, c: Color, energy: float) -> ShaderMaterial:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in rows.size() - 1:
		for q: Array in [[i, -1.0], [i, 1.0], [i + 1, 1.0], [i, -1.0], [i + 1, 1.0], [i + 1, -1.0]]:
			var w: Array = rows[q[0]]
			st.set_color(Color(1, 1, 1, w[2]))
			st.add_vertex(Vector3(w[0], y + rise * maxf(0.0, w[0] - 28.0), -41.2 + q[1] * w[1]))
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://assets/shaders/daylight.gdshader")
	mat.set_shader_parameter("color", c)
	mat.set_shader_parameter("energy", energy)
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	return mat

# ------------------------------------------------------------ луг на склоне
func _meadow() -> void:
	_wreck()
	_person("healer", CART_FRIEND, -100.0)
	# лекарь потом уйдёт, поэтому стоит не в стенах карты, а сам по себе
	solids.pop_back()
	_body.remove_child(_body.get_child(-1))
	ward = Ward.new()
	ward.position = v3(CART_FRIEND)
	add_child(ward)
	for q: Array in [[Vector2(43.5, -43.6), 0.8], [Vector2(53.5, -36.6), 0.75], [Vector2(69.0, -47.0), 1.1]]: boulder(q[0], q[1])
	for q: Vector2 in [Vector2(49.5, -46.6), Vector2(67.4, -36.4)]: solid_round(q, 0.45); _leafy(v3(q, -0.1), 1.25, true)
	if not kit.on: return
	for i in 1500:
		var p := Vector2(kit.r(32.5, 78.0), kit.r(-60.0, -28.0))
		var o := _to_poly(p, outline)
		if path_at(p) < 1.1 or day_at(p) < 0.9 or o > 7.0: continue
		var y := art.height(p, o, 99.0) if o > 0.0 else -0.05
		var patchy := kit._noise.get_noise_2d(p.x * 1.1 + 15.0, p.y * 1.1)
		if i % 3 == 0 and patchy > -0.05:
			var c := MapKit.tint(["e8e2c4", "e3c04a", "c96f8e", "8f86d6"][int(absf(kit._noise.get_noise_2d(p.x * 0.5, p.y * 0.5 + 90.0)) * 14.0) % 4])
			for k in 4: _spray(v3(p + Vector2(kit.r(-0.4, 0.4), kit.r(-0.4, 0.4)), y), kit.r(0.6, 1.0), c)
		else: for k in 2: kit.tuft(v3(p + Vector2(kit.r(-0.3, 0.3), kit.r(-0.3, 0.3)), y - 0.02), kit.r(0.8, 1.6))
	for i in 46:
		var p := Vector2(kit.r(33.0, 82.0), kit.r(-64.0, -27.0))
		var o := _to_poly(p, outline)
		if o < 0.6 or o > 11.0 or day_at(p) < 1.0: continue
		var y := art.height(p, o, 99.0)
		if p.y < MIDDLE and i % 3 == 0: _leafy(v3(p, y - 0.2), kit.r(1.0, 1.7))
		elif i % 3 == 1: _bush(v3(p, y), kit.r(0.4, 0.8), ["c96f8e", "e8e2c4"])
		else: kit.rock(v3(p, y + 0.1), kit.r(0.35, 1.1), art.pick(Land.CLIFF))
	_motes()

## Разбитая телега: одно колесо отлетело, груз рассыпан.
func _wreck() -> void:
	solid_box(CART, Vector2(2.7, 1.6), 18.0)
	if not kit.on: return
	var o := Transform3D(_spot(CART, 18.0).basis * Basis(Vector3.RIGHT, 0.30) * Basis(Vector3.BACK, -0.10), v3(CART, 0.08))
	for k in 5: if k != 3: _board(o, Vector3(0, 0.5, -0.5 + 0.25 * k), Vector3(2.4 - 0.5 * (k % 2), 0.07, 0.24), null, Basis(Vector3.UP, kit.r(-0.05, 0.05)))
	for y: float in [0.68, 0.9]: _board(o, Vector3(0, y, -0.64), Vector3(2.45, 0.17, 0.06))
	_board(o, Vector3(-0.55, 0.68, 0.64), Vector3(1.2, 0.17, 0.06), null, Basis(Vector3.BACK, 0.25))
	for s: float in [-1.0, 1.0]: _board(o, Vector3(1.9, 0.36, s * 0.4), Vector3(1.6 if s < 0 else 0.7, 0.09, 0.09), DARK, Basis(Vector3.BACK, -0.2))
	_wheel(o * Transform3D(Basis.IDENTITY, Vector3(-0.2, 0.45, -0.84)))
	_wheel(Transform3D(Basis(Vector3.RIGHT, PI * 0.5 - 0.12), v3(CART + Vector2(-0.9, 2.2), 0.08)))
	for q: Array in [[Vector2(1.9, 1.6), 0.34], [Vector2(0.9, 2.0), 0.28], [Vector2(-2.2, 1.0), 0.32]]: kit.rock(v3(CART + q[0], q[1] * 0.4), q[1], MapKit.tint(kit.pick(["a5906a", "97835f"])), 0.8)
	for i in 7: _board(_spot(CART + Vector2(kit.r(-2.8, 2.8), kit.r(0.9, 2.8)), kit.r(0, 180)), Vector3(0, 0.03, 0), Vector3(kit.r(0.5, 1.1), 0.05, 0.16))
	_crate(CART + Vector2(-2.4, -0.9), 0.6, 24.0)

func _wheel(o: Transform3D) -> void:
	for i in 12:
		var a := TAU * i / 12.0
		_board(o, Vector3(cos(a) * 0.46, sin(a) * 0.46, 0), Vector3(0.1, 0.27, 0.09), DARK, Basis(Vector3.BACK, a))
		if i % 2 == 0 and i != 4: _log(o.origin, o * Vector3(cos(a) * 0.44, sin(a) * 0.44, 0), 0.028, null, 4)
	_log(o * Vector3(0, 0, -0.1), o * Vector3(0, 0, 0.1), 0.09, DARK, 8)

# ------------------------------------------------------------ аванпост
func hidden(p: Vector3) -> bool: return fort.hidden(p)
func in_sight(from: Vector3, to: Vector3) -> Vector3:
	if not hidden(to): return to
	var n := ceili(from.distance_to(to) / 0.2)
	var out := flat(from)
	for i in range(1, n):
		var p := from.lerp(to, float(i) / n)
		if hidden(p): break
		out = p
	return hold(out)
func lair() -> Rect2: return Rect2(fort.lair().position + Wilds.FORT, fort.lair().size)
func at_lair(p: Vector3) -> bool: return fort.at_lair(p)
## Единственный маг со своим местом на этой карте сидит в аванпосте.
func spot(i: int, n: int, mage: bool) -> Vector3: return v3(Fort.SPOTS[0]) if mage and i == 0 else super(i, n, mage)
func chair(k: float) -> void: fort.chair(k)
func paint(k: float) -> void: fort.paint(k)

const FORT_WAKES := 70.0               ## дальше этого от героя аванпост замирает
func _process(dt: float) -> void:
	super(dt)
	if hero == null: return
	fort.hero = hero
	var near := v2(hero.global_position).distance_to(Wilds.FORT) < FORT_WAKES
	fort.process_mode = Node.PROCESS_MODE_INHERIT if near else Node.PROCESS_MODE_DISABLED

# ------------------------------------------------------------ сборка
func _ready() -> void:
	super()

func _fences() -> void:
	# в отличие от клумб деревни, здесь ямы нужны и картинке
	var keep := pits.duplicate()
	super()
	pits.assign(keep)
	if not kit.on: return
	art.ground()
	art.teeth()
	art.finish()
	pits.clear()                                                         # дальше MapKit.finish: его обрывы и бордюры тут не нужны

func restart() -> void:
	hamlet.restart()
	fort.restart()
	for id: Variant in _guests.keys(): free_way(id)
	for t in traps: t.restart()

## Контур только рядом с этим x: на длинной карте до дальних его отрезков незачем мерить расстояние. Верно до 24 метров от края.
var _near := {}
func outline_at(x: float) -> PackedVector2Array:
	var k := floori(x / 16.0)
	if not _near.has(k):
		var got := Geometry2D.intersect_polygons(outline, PackedVector2Array([Vector2(k * 16 - 24, -200), Vector2(k * 16 + 40, -200), Vector2(k * 16 + 40, 200), Vector2(k * 16 - 24, 200)]))
		_near[k] = got[0] if got.size() == 1 else outline
	return _near[k]

# ------------------------------------------------------------ рисунок для мини-карты
const MARGIN := 64                     ## сколько клеток вокруг карты: там пустой луг или темнота
func chart_frame() -> Rect2: return Rect2(_box.position - Vector2.ONE * MARGIN * CELL, Vector2(_wide + MARGIN * 2, _edge.size() / _wide + MARGIN * 2) * CELL)

## Вид сверху, клетка на точку. Берётся из тех же полей, что и столкновения, поэтому новое на карте появится и здесь само.
func chart() -> Image:
	var size := Vector2i(_wide, _edge.size() / _wide) + Vector2i.ONE * MARGIN * 2
	var out := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGB8)
	var green := Color("4f6a34")
	var rock := Color("15181f")
	for y in size.y:
		for x in size.x:
			var p := chart_frame().position + Vector2(x, y) * CELL
			var i := x - MARGIN
			var j := y - MARGIN
			var inside := i >= 0 and i < _wide and j >= 0 and j * _wide < _edge.size()
			var day := day_at(p)
			var c := rock.lerp(green * (0.94 + 0.16 * kit._noise.get_noise_2d(p.x * 1.5, p.y * 1.5)), day)
			if inside:
				var k := j * _wide + i
				var e := _edge[k]
				if e > 0.0:
					c = Color("4a5160").lerp(Color("7c9a4c"), day)
					if day > 0.5: c = c.lerp(Color("c2a272"), 1.0 - smoothstep(0.9, 1.5, path_at(p)))
					if _room[k] < 0.0: c = Color("5b5a55") if day > 0.5 else Color("2b303a")
				elif day < 0.5 and _to_poly(p, river) < 0.0: c = Color("2f6f9c")
				elif day < 0.5 and _to_poly(p, chasm_edge) < 0.0: c = Color("16324a")
				elif day > 0.5 and wilds.in_pond(p): c = Color("3f86a8")
				elif e > -0.8: c = c.darkened(0.35)
			out.set_pixel(x, y, c)
	return out
