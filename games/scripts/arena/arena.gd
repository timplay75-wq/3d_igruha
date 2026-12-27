class_name Arena
extends Node3D
## Место боя. Сам этот скрипт это первый двор: круг с колоннами из arena.glb (tools/build_arena.py).
## Остальные арены строит код: BuiltArena и файлы в maps/, список в Maps.
## Где можно стоять, как обойти стену и где край, весь бой спрашивает у текущей арены через функции ниже.

const SH_STONE := preload("res://assets/shaders/stone.gdshader")

static var now: Arena                 ## арена, на которой сейчас идёт бой; null в проверках без арены

var covers: Array[Vector3] = []
var hero_at := Vector3(0, 0, 5.2)     ## где начинает герой
var foe_at := Vector3(0, 0, -4.4)     ## и где встаёт первый враг
var show_at := Vector3.ZERO           ## середина свободного места для заставки
var spots: Array[Vector3] = []        ## готовые места врагов; пусто: встают дугой перед героем
var _fires: Array[OmniLight3D] = []
var _t := 0.0

func _enter_tree() -> void: now = self
func _exit_tree() -> void: if now == self: now = null

func _ready() -> void:
	covers = covers_of(self)
	if DisplayServer.get_name() == "headless": return
	var m := Fx.mat(SH_STONE)
	for i in find_children("*", "MeshInstance3D", true, false): (i as MeshInstance3D).material_override = m
	for f in find_children("Fire_*", "Node3D", true, false): _brazier(f as Node3D)
	_particle_walls()

# ------------------------------------------------------------ что спрашивает бой
## На сколько метров точка ближе к краю, чем spare. Ноль: стоит свободно.
static func past(p: Vector3, spare: float) -> float:
	if now: return now._past(p, spare)
	return maxf(0.0, Vector2(p.x, p.z).length() - (Combat.ARENA_RADIUS - spare))

## Ближайшая точка, от которой до края не меньше spare.
static func keep(p: Vector3, spare := 0.0) -> Vector3:
	if now: return now._keep(Vector3(p.x, 0, p.z), spare)
	return Vector3(p.x, 0, p.z).limit_length(Combat.ARENA_RADIUS - spare)

## Точка вылетела за край: куда отсюда внутрь. Ноль: она внутри.
static func rim(p: Vector3, spare: float) -> Vector3:
	if now: return now._rim(p, spare)
	return -Vector3(p.x, 0, p.z).normalized() if Vector2(p.x, p.z).length() > Combat.ARENA_RADIUS - spare else Vector3.ZERO

## Куда идти прямо сейчас, чтобы дойти до цели. INF: арена простая, обходить умеет сам боец.
static func way(from: Vector3, to: Vector3) -> Vector3: return now._way(from, to) if now else Vector3.INF
## Где окажется бегущий через t секунд. INF: считать по кругу.
static func ahead(at: Vector3, run: Vector3, t: float) -> Vector3: return now._ahead(at, run, t) if now else Vector3.INF
## Сколько метров можно пройти в эту сторону, пока не кончится земля. Стены тут не считаются, их видит луч.
static func walk(from: Vector3, dir: Vector3, far: float) -> float: return now._walk(from, dir, far) if now else far
## Место p, а если туда от from прямо не пройти, то последнее свободное по дороге.
static func beside(from: Vector3, p: Vector3, spare := 1.0) -> Vector3: return now._beside(from, p, spare) if now else keep(p, spare)
## Насколько опасно идти так из-за ловушек: 0 спокойно, от 3 надо уходить.
static func danger(me: Vector3, vel: Vector3) -> float: return now._danger(me, vel) if now else 0.0

func _past(p: Vector3, spare: float) -> float: return maxf(0.0, Vector2(p.x, p.z).length() - (Combat.ARENA_RADIUS - spare))
func _keep(p: Vector3, spare: float) -> Vector3: return p.limit_length(Combat.ARENA_RADIUS - spare)
func _rim(p: Vector3, spare: float) -> Vector3:
	return -Vector3(p.x, 0, p.z).normalized() if Vector2(p.x, p.z).length() > Combat.ARENA_RADIUS - spare else Vector3.ZERO
func _way(_from: Vector3, _to: Vector3) -> Vector3: return Vector3.INF
func _ahead(_at: Vector3, _run: Vector3, _t: float) -> Vector3: return Vector3.INF
func _walk(_from: Vector3, _dir: Vector3, far: float) -> float: return far
func _beside(_from: Vector3, p: Vector3, spare: float) -> Vector3: return _keep(Vector3(p.x, 0, p.z), spare)
func _danger(_me: Vector3, _vel: Vector3) -> float: return 0.0
## Места для n врагов. Пусто: рыцари встают дугой перед героем.
func places(_n: int) -> Array[Vector3]: return []
## Можно ли поставить сюда бойца.
func fits(p: Vector3) -> bool: return _past(p, 0.4) <= 0.0 and not covers.any(func(c: Vector3) -> bool: return Vector2(p.x - c.x, p.z - c.z).length() < c.y + 0.5)
## Ловушки в начало: зовут перед каждым боем.
func restart() -> void: pass
## Появилось препятствие (ледяная стена): пусть враги идут в обход. id любой, по нему же убрать. На простой арене её обходят сами.
func block_way(_id: Variant, _a: Vector3, _b: Vector3, _thick := 0.6) -> void: pass
func free_way(_id: Variant) -> void: pass
## Свет и туман этой арены: {sky, ambient, ambient_energy, fog, fog_density, moon, moon_energy, moon_from}. Пусто: как в первом дворе.
## moon_from: наклон и поворот луны в градусах.
func mood() -> Dictionary: return {}

## Ставит этот свет. Чего в mood() нет, то как в первом дворе.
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

func _brazier(at: Node3D) -> void:
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 10.0
	pm.initial_velocity_min = 0.6
	pm.initial_velocity_max = 1.5
	pm.gravity = Vector3(0.2, 1.4, 0)
	pm.scale_min = 0.40
	pm.scale_max = 0.85
	pm.angle_min = -30.0
	pm.angle_max = 30.0
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.16
	pm.scale_curve = Fx.curve([Vector2(0, 0.7), Vector2(0.25, 1), Vector2(1, 0.25)])
	var p := Fx.particles(22, 0.7, Fx.quad(Vector2.ONE), Fx.fire_mat(1.4, 0.15), pm)
	p.position.y = 0.12
	p.preprocess = 1.0
	at.add_child(p)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.55, 0.22)
	l.light_energy = 3.0
	l.omni_range = 7.5
	l.shadow_enabled = true
	l.position.y = 0.6
	at.add_child(l)
	_fires.append(l)

func _process(dt: float) -> void:
	_t += dt
	for i in _fires.size():
		_fires[i].light_energy = 3.0 + 0.5 * sin(_t * 9.0 + i * 2.1) + 0.35 * sin(_t * 17.3 + i) + 0.2 * sin(_t * 31.0 + i * 0.7)

## Огонь огнемёта разбивается о колонны и стены.
func _particle_walls() -> void:
	for c in covers:
		var b := GPUParticlesCollisionBox3D.new()
		b.size = Vector3(c.y * 1.75, 5.0, c.y * 1.75)
		b.position = Vector3(c.x, 2.5, c.z)
		add_child(b)
	var n := 16
	for i in n:
		var a := TAU * i / n
		var b := GPUParticlesCollisionBox3D.new()
		b.size = Vector3(6.2, 6.0, 2.0)
		b.position = Vector3(sin(a), 0, cos(a)) * (Combat.ARENA_RADIUS + 1.55) + Vector3.UP * 3.0
		b.rotation.y = a
		add_child(b)
	var floor_box := GPUParticlesCollisionBox3D.new()
	floor_box.size = Vector3(34, 1, 34)
	floor_box.position.y = -0.5
	add_child(floor_box)

## Колонны как круги укрытия: x, z центр, y радиус. Берём прямо из коллайдеров, чтобы не дублировать числа.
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
