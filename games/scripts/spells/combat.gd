class_name Combat
## Общие проверки боя: стены, взрывы, поиск магов.

const LAYER_WORLD := 1
const LAYER_MAGE := 2
const ARENA_RADIUS := 13.35       ## дальше этого от центра стоять нельзя

static func mages(n: Node) -> Array[Mage]:
	var out: Array[Mage] = []
	for m in n.get_tree().get_nodes_in_group("mages"): out.append(m as Mage)
	return out

static func ray(n: Node3D, from: Vector3, to: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to, LAYER_WORLD)
	return n.get_world_3d().direct_space_state.intersect_ray(q)

static func wall_between(n: Node3D, a: Vector3, b: Vector3) -> bool:
	return not ray(n, a, b).is_empty()

static func free_distance(n: Node3D, from: Vector3, dir: Vector3, far: float) -> float:
	var r := ray(n, from, from + dir * far)
	return far if r.is_empty() else from.distance_to(r.position)

## Сколько метров прямого пути от a до b проходит над горящей землёй.
static func fire_on_way(n: Node, a: Vector3, b: Vector3) -> float:
	var sum := 0.0
	var way := Vector2(b.x - a.x, b.z - a.z)
	var far := way.length()
	if far < 0.001: return 0.0
	for p in n.get_tree().get_nodes_in_group("pillars"):
		var z := p as FirePillar
		if not z.burning(): continue
		var from := Vector2(a.x - z.global_position.x, a.z - z.global_position.z)
		var mid := -from.dot(way) / far                                # здесь путь ближе всего к середине круга
		var half := Balance.PILLAR_RADIUS * Balance.PILLAR_RADIUS - (from + way * (mid / far)).length_squared()
		if half > 0.0: sum += maxf(0.0, minf(far, mid + sqrt(half)) - maxf(0.0, mid - sqrt(half)))
	return sum

## Сгорит ли мана-снаряд по дороге. Край огня он проскочит, врага у ближнего края достанет, насквозь не пролетит.
static func burns_bolt(n: Node, a: Vector3, b: Vector3) -> bool:
	return Balance.FIRE_STOPS_BOLTS and fire_on_way(n, a, b) > Balance.PILLAR_RADIUS

static func clamp_to_arena(p: Vector3) -> Vector3:
	var f := Vector3(p.x, 0, p.z)
	return f.limit_length(ARENA_RADIUS)

## Взрыв. Бьёт всех вокруг, хозяина тоже. direct получает полный урон, остальные долю по расстоянию.
static func explode(n: Node3D, at: Vector3, radius: float, damage: float, kind: Hit.Kind, src: Mage, direct: Mage, push: float, stagger: float) -> void:
	for m in mages(n):
		if not m.alive(): continue
		var to := m.global_position - Vector3(at.x, 0, at.z)
		to.y = 0
		var d := maxf(0.0, to.length() - m.hit_radius())
		if m != direct:
			if d > radius: continue
			if wall_between(n, at, m.chest()): continue
		var k := 1.0 if m == direct else lerpf(Balance.FIREBALL_SPLASH, Balance.FIREBALL_SPLASH_EDGE, d / radius)
		var dir := to.normalized() if to.length() > 0.05 else -m.facing()
		var h := Hit.make(kind, damage * k, src, m.chest() - dir * m.hit_radius())
		h.push = dir * push * lerpf(0.5, 1.0, k)
		h.stagger = stagger * k
		h.burns = true
		m.take_hit(h)
