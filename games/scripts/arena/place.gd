class_name Place
extends Node3D
## Карта, на которой идёт бой. Всё, что зависит от её формы, спрашивают здесь: где край, куда можно встать,
## как дойти, где укрыться. Арена и аванпост отвечают каждый по-своему.

const SH_STONE := preload("res://assets/shaders/stone.gdshader")

static var now: Place                 ## карта, на которой сейчас бой

var id := ""                          ## имя карты в Maps.LIST
var title := ""
var hero: Fighter                     ## за кем следит карта: у аванпоста, например, крыша
var layout := 0                       ## расстановка стражи, если карта предлагает несколько
var covers: Array[Vector3] = []       ## столбы, за которыми можно укрыться: x, z центр, y радиус
var hero_at := Vector3.ZERO           ## где герой начинает бой
var foe_at := Vector3.ZERO            ## и куда он при этом смотрит
var show_at := Vector3.ZERO           ## где все стоят на заставке и вокруг чего летает камера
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
## Скрыта ли точка от игрока крышей.
func hidden(_p: Vector3) -> bool: return false
## Последняя точка на пути от from к to, не закрытая крышей.
func in_sight(_from: Vector3, to: Vector3) -> Vector3: return to

## Чтобы стоять в p, не задевая колонн.
func beside(p: Vector3, size := 0.7) -> Vector3:
	for c in covers:
		var off := flat(p) - Vector3(c.x, 0, c.z)
		if off.length() < c.y + size: p = Vector3(c.x, 0, c.z) + (off.normalized() if off.length() > 0.05 else Vector3.BACK) * (c.y + size)
	return hold(p, 0.8)

# ------------------------------------------------------------ свет
## Своё небо и своя луна. По умолчанию как на арене.
func light_up(_env: Environment, _moon: DirectionalLight3D) -> void: pass

# ------------------------------------------------------------ вещи и следы
## Что-то сломалось или взорвалось. loud: на сколько метров это слышно.
signal sounded(at: Vector3, loud: float)
## Новый бой: сломанное снова целое.
func restart() -> void: pass
## Вещи с этим коллайдером больше нет: на её месте можно ходить.
func opened(_s: CollisionShape3D) -> void: pass

# ------------------------------------------------------------ охрана
## Враги стоят на постах и сначала о герое не знают. Кто кого заметил, следит Garrison.
var posted := false
## Стандартное место i-го из n: рыцаря или мага. Рыцари дугами перед героем, маги в ряд там, куда он смотрит.
func spot(i: int, n: int, mage: bool) -> Vector3:
	var away := flat(foe_at - hero_at)
	if mage: return beside(foe_at + away.normalized().cross(Vector3.UP) * (i - (n - 1) * 0.5) * 3.0)
	var turn := Vector3.FORWARD.signed_angle_to(away, Vector3.UP)
	return beside(hero_at + (Squad.start_at(i, n, Vector3.ZERO, away.length() - 1.0)).rotated(Vector3.UP, turn))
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

# ------------------------------------------------------------ огонь в жаровнях
func _fire(at: Node3D, size := 1.0, reach := 7.5, energy := 3.0, shadow := true) -> void:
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
	var p := Fx.particles(22, 0.7, Fx.quad(Vector2.ONE), Fx.fire_mat(1.4, 0.15), pm)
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
