class_name Place
extends Node3D
## Карта, на которой идёт бой. Всё, что зависит от её формы, спрашивают здесь: где край, куда можно встать,
## как дойти, где укрыться. Арена и аванпост отвечают каждый по-своему.

const SH_STONE := preload("res://assets/shaders/stone.gdshader")

static var now: Place                 ## карта, на которой сейчас бой

var id := ""                          ## имя карты в Maps.LIST
var title := ""
var look := 0                         ## вариант карты (Maps.look_of)
var hero: Fighter                     ## за кем следит карта: у аванпоста, например, крыша
var layout := 0                       ## расстановка стражи, если карта предлагает несколько
var covers: Array[Vector3] = []       ## столбы, за которыми можно укрыться: x, z центр, y радиус
var hero_at := Vector3.ZERO           ## где герой начинает бой
var foe_at := Vector3.ZERO            ## и куда он при этом смотрит
var show_at := Vector3.ZERO           ## где все стоят на заставке и вокруг чего летает камера
var maze := false                     ## прямой дорогой тут пройдёшь не везде: маг заранее ищет обход
var peaceful := false                 ## мирное место: врагов нет, есть жители
var hushed := false                   ## мирное только одно место на карте, где именно, говорит calm
var folk: Array[Villager] = []
var dummies: Array[Dummy] = []        ## манекены на площадке
var _fires: Array[OmniLight3D] = []
var _t := 0.0

func _enter_tree() -> void: now = self
func _exit_tree() -> void: if now == self: now = null

# ------------------------------------------------------------ форма карты
static func flat(p: Vector3) -> Vector3: return Vector3(p.x, 0, p.z)

## Ближайшая к p точка на полу, где можно стоять не ближе margin к краю.
func hold(p: Vector3, _margin := 0.0) -> Vector3: return flat(p)
## На сколько метров p заходит за край, если отступить от него на margin. 0: место хорошее.
func over(_p: Vector3, _margin := 0.0) -> float: return 0.0
## Край без настоящей стены: куда от него отскочить тому, кто летит в сторону dir. Ноль, если отскакивать не от чего.
func edge(_p: Vector3, _dir: Vector3) -> Vector3: return Vector3.ZERO
## Куда идти сейчас, чтобы прийти в goal: сама цель или край того, что её загораживает. size: радиус тела, side: с какой стороны обходить.
func toward(_from: Vector3, goal: Vector3, _size: float, _side: float) -> Vector3: return goal
## Место на расстоянии far от p в сторону dir, куда правда можно дойти.
func around(p: Vector3, dir: Vector3, far: float) -> Vector3: return hold(p + dir * far, 1.0)
## Где через t секунд окажется тот, кто бежит отсюда со скоростью run.
func ahead(p: Vector3, run: Vector3, t: float) -> Vector3: return hold(p + run * t, 1.8)
## Сколько метров в сторону dir свободно для ног.
func room(who: Fighter, dir: Vector3, far: float) -> float: return Combat.free_distance(who, who.chest(), dir, far)
## Магия здесь не действует.
func calm(_p: Vector3) -> bool: return false
## Скрыта ли точка от игрока крышей.
func hidden(_p: Vector3) -> bool: return false
## Последняя точка на пути от from к to, не закрытая крышей.
func in_sight(_from: Vector3, to: Vector3) -> Vector3: return to

## Прямоугольник (x, z), в который влезает карта. По нему расстановка показывает её сверху целиком.
func bounds() -> Rect2: return Rect2(-14.0, -14.0, 28.0, 28.0)
## Снять крыши, чтобы на карту можно было посмотреть сверху, и вернуть их.
func open_up(_on: bool) -> void: pass

## Ближайшее к p место, где можно стоять и никто из уже расставленных не мешает. Не у самого края: соседи чуть толкаются.
func beside(p: Vector3, taken: Array[Vector3] = []) -> Vector3:
	for ring in 60:                                                   # толпа на маленькой карте расходится далеко
		for i in maxi(1, ring * 6):
			var q := flat(p) + Vector3.BACK.rotated(Vector3.UP, TAU * i / maxi(1, ring * 6)) * 0.45 * ring
			if fits(q) and over(q, 0.2) <= 0.0 and taken.all(func(t: Vector3) -> bool: return t.distance_to(q) > 1.0): return q
	return hold(p, 1.0)

# ------------------------------------------------------------ вещи и следы
## Что-то сломалось или взорвалось. loud: на сколько метров это слышно.
signal sounded(at: Vector3, loud: float)
## Вещи с этим коллайдером больше нет: на её месте можно ходить.
func opened(_s: CollisionShape3D) -> void: pass

# ------------------------------------------------------------ охрана
## Враги стоят на постах и сначала о герое не знают. Кто кого заметил, следит Garrison.
var posted := false
## Здесь гоблины: видят хуже стражи, зато стоит задеть одного, и поднимаются все.
var wild := false
## Что сказать герою в начале, когда враги на постах.
var hello := "Войди в ворота. Заметит один: есть две секунды, потом узнают все"
## Кто стоит здесь на посту, тот пока сидит у костра.
func seat_at(_p: Vector3) -> bool: return false
## Стандартное место i-го из n: рыцаря или мага. Рыцари дугами перед героем, маги в ряд там, куда он смотрит.
func spot(i: int, n: int, mage: bool) -> Vector3:
	var away := flat(foe_at - hero_at)
	if mage: return foe_at + away.normalized().cross(Vector3.UP) * (i - (n - 1) * 0.5) * 3.0
	var turn := Vector3.FORWARD.signed_angle_to(away, Vector3.UP)
	return hero_at + Squad.start_at(i, n, Vector3.ZERO, away.length() - 1.0).rotated(Vector3.UP, turn)
## Куда смотрит часовой, который стоит в p.
func watch(p: Vector3) -> Vector3: return p + Vector3.BACK * 5.0
## Пока герой на этой земле, за ним гонятся. Ушёл с неё, возвращаются на места.
func guarded(_p: Vector3) -> bool: return true
## Откуда маг не выходит, x и z. Пусто: ходит где хочет.
func lair() -> Rect2: return Rect2()
## Здесь герой уже у мага в доме.
func at_lair(_p: Vector3) -> bool: return true
## Где после победы забирают знамя и где потом отдыхают. Нет знамени: победа сразу, как упал последний враг.
var banner_at := Vector3.INF
var rest_at := Vector3.INF
## Знамёна: 0 чужие, 1 свои.
func paint(_k: float) -> void: pass
## Стул мага: 1 придвинут к столу, на нём сидят; 0 отодвинут.
func chair(_k: float) -> void: pass

# ------------------------------------------------------------ ловушки, места, свет
## Насколько опасно идти отсюда с такой скоростью из-за ловушек: 0 спокойно, от 3 пора уходить.
func danger(_me: Vector3, _vel: Vector3) -> float: return 0.0
## Сколько метров до лавы, внутри неё минус. INF: лавы на этой карте нет.
func heat(_p: Vector3) -> float: return INF
## Ближайший источник маны. INF: на этой карте их нет.
func well(_me: Vector3) -> Vector3: return Vector3.INF
## Новый бой: ловушки в начало, сломанное снова целое.
func restart() -> void: pass
## Можно ли поставить сюда бойца.
func fits(p: Vector3) -> bool:
	return over(p, 0.1) <= 0.0 and covers.all(func(c: Vector3) -> bool: return Vector2(p.x - c.x, p.z - c.z).length() > c.y + 0.5)
## Готовые места для n врагов, первое главное. Пусто: своих мест у карты нет, их считает spot.
func places(_n: int) -> Array[Vector3]: return []
## Кому из списка (строки как в Roster.list) где стоять: куда поставили руками, а кого не ставили, тому место выбирает карта.
## Маги берут главные места, лучники самые дальние от героя.
func posts(crew: Array[Dictionary]) -> Array[Vector3]:
	var mages := Roster.count(Roster.MAGE, crew)
	var ready := places(crew.size())
	var main := ready.slice(0, mages)
	var rest := ready.slice(mages)
	rest.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(hero_at) < b.distance_squared_to(hero_at))
	var out: Array[Vector3] = []
	var own := crew.filter(func(q: Dictionary) -> bool: return q.at != null).map(func(q: Dictionary) -> Vector3: return q.at)
	var m := 0                                                        # сколько магов и остальных уже прошли
	var k := 0
	for q in crew:
		var mage: bool = q.kind == Roster.MAGE
		if mage: m += 1
		else: k += 1
		if q.at != null: out.append(q.at if fits(q.at) else hold(q.at, 0.6))
		elif not ready.is_empty(): out.append(main.pop_front() if mage else rest.pop_back() if q.kind in Foes.SHOOTERS else rest.pop_front())
		else:
			var p := spot(m - 1, mages, true) if mage else spot(k - 1, crew.size() - mages, false)
			var away := flat(p - hero_at).normalized()
			if posted:
				# место занято, своими или тем, кого поставили руками: встаём рядом
				var busy := out.duplicate()
				busy.append_array(own)
				if not fits(p) or busy.any(func(t: Vector3) -> bool: return t.distance_to(p) < 0.9): p = beside(p, busy)
				out.append(p)
				continue
			# маг за спинами рыцарей, лучник за спинами мечников
			if mage and crew.size() > mages: p += away * 1.4
			elif q.kind in Foes.SHOOTERS: p += away * 1.8
			out.append(beside(p, out))
	return out
## Сколько метров от p в сторону dir под ногами земля: дальше яма или край. Стены не в счёт, их видит луч. cold: и до лавы, лёд на ней не держится.
func land(_p: Vector3, _dir: Vector3, far: float, _cold := false) -> float: return far
## Точка над пропастью.
func chasm(_p: Vector3) -> bool: return false
## Сколько метров идти отсюда к to с обходом всего, что мешает. INF: не дойти.
func steps(from: Vector3, to: Vector3) -> float: return from.distance_to(to)
## Появилось препятствие (ледяная стена): пусть враги идут в обход. id любой, по нему же убрать.
func block_way(_id: Variant, _a: Vector3, _b: Vector3, _thick := 0.6) -> void: pass
func free_way(_id: Variant) -> void: pass
## Свет и туман карты: {sky, ambient, ambient_energy, fog, fog_density, moon, moon_energy, moon_from}. Чего нет, то как на первой арене.
## moon_from: наклон и поворот луны в градусах.
func mood() -> Dictionary: return {}
func light_up(env: Environment, moon: DirectionalLight3D) -> void:
	var m := {sky = Color(0.1, 0.11, 0.135), ambient = Color(0.52, 0.6, 0.78), ambient_energy = 0.55, fog = Color(0.13, 0.15, 0.19), fog_density = 0.012, moon = Color(0.86, 0.88, 1.0), moon_energy = 1.25, moon_from = Vector2(-42, -38)}
	m.merge(mood(), true)
	env.background_color = m.sky
	env.ambient_light_color = m.ambient
	env.ambient_light_energy = m.ambient_energy
	env.fog_light_color = m.fog
	env.fog_density = m.fog_density
	moon.light_color = m.moon
	moon.light_energy = m.moon_energy
	moon.rotation_degrees = Vector3(m.moon_from.x, m.moon_from.y, 0)

# ------------------------------------------------------------ огонь в жаровнях
func _fire(at: Node3D, size := 1.0, reach := 7.5, energy := 3.0, shadow := true, glow := 1.4) -> void:
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 10.0
	pm.initial_velocity_min = 0.6 * size
	pm.initial_velocity_max = 1.5 * size
	pm.gravity = Vector3(0.2, 1.4, 0) * size
	pm.scale_min = 0.40 * size
	pm.scale_max = 0.85 * size
	pm.angle_min = -30.0
	pm.angle_max = 30.0
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.16 * size
	pm.scale_curve = Fx.curve([Vector2(0, 0.7), Vector2(0.25, 1), Vector2(1, 0.25)])
	var p := Fx.particles(22, 0.7, Fx.quad(Vector2.ONE), Fx.fire_mat(glow, 0.15), pm)
	p.position.y = 0.12 * size
	p.preprocess = 1.0
	at.add_child(p)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.55, 0.22)
	l.light_energy = energy
	l.omni_range = reach
	l.shadow_enabled = shadow
	l.position.y = 0.6 * size
	l.set_meta("energy", energy)
	at.add_child(l)
	_fires.append(l)

func _process(dt: float) -> void:
	_t += dt
	for i in _fires.size():
		var k: float = _fires[i].get_meta("energy") / 3.0
		_fires[i].light_energy = k * (3.0 + 0.5 * sin(_t * 9.0 + i * 2.1) + 0.35 * sin(_t * 17.3 + i) + 0.2 * sin(_t * 31.0 + i * 0.7))

## Огонь огнемёта разбивается о такие коробки.
func _stops_fire(size: Vector3, at: Vector3, turn := 0.0) -> void:
	var b := GPUParticlesCollisionBox3D.new()
	b.size = size
	b.position = at
	b.rotation.y = turn
	add_child(b)

## Колонны как круги укрытия. Берём прямо из коллайдеров, чтобы не дублировать числа.
static func covers_of(root: Node) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for b in root.find_children("Pillar*", "StaticBody3D", true, false):
		for s in b.find_children("*", "CollisionShape3D", true, false):
			var shape := (s as CollisionShape3D).shape as ConvexPolygonShape3D
			var lo := Vector3.INF
			var hi := -Vector3.INF
			for p in shape.points:
				var q: Vector3 = (s as CollisionShape3D).global_transform * p
				lo = lo.min(q); hi = hi.max(q)
			var c := (lo + hi) * 0.5
			out.append(Vector3(c.x, (hi.x - lo.x) * 0.5, c.z))
	return out
