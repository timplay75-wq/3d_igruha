class_name Combat
## Общие проверки боя: стены, взрывы, поиск бойцов.

const LAYER_WORLD := 1
const LAYER_BODY := 2
const LAYER_LOW := 4                ## край пропасти, низкая ограда: не пройти, но снаряды летят
const ARENA_RADIUS := Arena.RADIUS

## Все, кто на поле: герой, маг, рыцари. И живые, и мёртвые.
static func fighters(n: Node) -> Array[Fighter]:
	var out: Array[Fighter] = []
	for m in n.get_tree().get_nodes_in_group("fighters"): out.append(m as Fighter)
	return out

static func ray(n: Node3D, from: Vector3, to: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to, LAYER_WORLD)
	return n.get_world_3d().direct_space_state.intersect_ray(q)

static func wall_between(n: Node3D, a: Vector3, b: Vector3) -> bool:
	return not ray(n, a, b).is_empty()

static func free_distance(n: Node3D, from: Vector3, dir: Vector3, far: float) -> float:
	var r := ray(n, from, from + dir * far)
	return far if r.is_empty() else from.distance_to(r.position)

## Сколько метров прямого пути от a до b проходит над горящей землёй. Огонь больше или меньше обычного считается по своему размеру.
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
		var half := z.radius * z.radius - (from + way * (mid / far)).length_squared()
		if half > 0.0: sum += maxf(0.0, minf(far, mid + sqrt(half)) - maxf(0.0, mid - sqrt(half))) * Balance.PILLAR_RADIUS / z.radius
	return sum

static func vortexes(n: Node) -> Array[Vortex]:
	var out: Array[Vortex] = []
	for v in n.get_tree().get_nodes_in_group("vortexes"): out.append(v as Vortex)
	return out

static func fields(n: Node) -> Array[Field]:
	var out: Array[Field] = []
	for q in n.get_tree().get_nodes_in_group("fields"): out.append(q as Field)
	return out

## Огонь прошёл полосой от a до b (для взрыва a == b, wide радиус): греет всё, что там стоит. k: 1 это полный фаербол.
static func heat(n: Node, a: Vector3, b: Vector3, wide: float, k: float, who: Mage) -> void:
	for q in fields(n): if q.covers(a, b, wide): q.warm(k, who)

## Холод прошёл полосой: горящая земля догорает раньше, вихрь леденеет, фаерболы слабеют, прочее решает само.
static func cool(n: Node, a: Vector3, b: Vector3, wide: float, k: float, who: Mage) -> void:
	for p in n.get_tree().get_nodes_in_group("pillars"):
		var z := p as FirePillar
		if z.fired and Field.gap(z.global_position, a, b) < z.radius + wide: z.cool(k)
	for v in vortexes(n): if Field.gap(v.global_position, a, b) < v.radius() + wide: v.freeze(k)
	for q in n.get_tree().get_nodes_in_group("projectiles"):
		var p := q as Projectile
		if not p.dead and Field.gap(p.global_position, a, b) < p.radius + wide: p.cool(k)
	for q in fields(n): if q.covers(a, b, wide): q.cool(k, who)

## Что на пути от a до b погубит такой снаряд, или null.
static func eaten_by(n: Node, a: Vector3, b: Vector3, wide: float, kind: Projectile.Kind, school: Spells.School) -> Field:
	for q in fields(n): if q.eats(kind, school) and q.covers(a, b, wide): return q
	return null

## Удар на far метров вперёд пришёлся в стену, которую поставил скилл. Возвращает её или null.
static func strike(who: Fighter, from: Vector3, dir: Vector3, far: float, amount: float, school: Spells.School) -> Field:
	return hit_stone(ray(who, from, from + dir * far), amount, school, who)

## То же, если луч уже пущен.
static func hit_stone(r: Dictionary, amount: float, school: Spells.School, who: Fighter) -> Field:
	if r.is_empty() or not r.collider is Node: return null
	var q := (r.collider as Node).get_parent() as Field
	if q: q.struck(amount, school, r.position, who)
	return q

## Разрез от a до b проходит через лёд: наледь, стену, ледяной вихрь.
static func ice_across(n: Node, a: Vector3, b: Vector3, wide := 0.5) -> bool:
	if not Balance.WIND_TAKES_ICE: return false
	for v in vortexes(n): if v.frost > 0.3 and Field.gap(v.global_position, a, b) < v.radius() * 0.75: return true
	return fields(n).any(func(q: Field) -> bool: return q.cold() and q.covers(a, b, wide))

## Разрез от a до b проходит через огонь: горящую землю, огненный вихрь или струю огнемёта.
static func fire_across(n: Node, a: Vector3, b: Vector3, wide := 0.5) -> bool:
	if not Balance.WIND_FEEDS_FIRE: return false
	if fire_on_way(n, a, b) > 0.0: return true
	var v := vortex_on_way(n, a, b)
	if v != null and v.heat > 0.3: return true
	if fields(n).any(func(q: Field) -> bool: return q.hot() and q.covers(a, b, wide)): return true
	return fighters(n).any(func(m: Fighter) -> bool: return m is Mage and (m as Mage).in_flame(b, wide))

## Удар ветром от a до b прошёл сквозь огонь или лёд. was: что в нём было (Mage.gale). 1 горит, -1 леденит, противное только гасит.
static func tempered(n: Node, a: Vector3, b: Vector3, was: int) -> int:
	return clampi(was + int(fire_across(n, a, b)) - int(Balance.WIND_TEMPER and ice_across(n, a, b)), -1, 1)

## Сильный разрез прошёлся по воздуху: чужие снаряды гаснут, любой фаербол взрывается. Возвращает, что задело.
static func cut_air(n: Node, who: Mage, touches: Callable) -> Array[Projectile]:
	var out: Array[Projectile] = []
	if not Balance.WIND_CLASH: return out
	for q in n.get_tree().get_nodes_in_group("projectiles"):
		var p := q as Projectile
		var fire := p.kind == Projectile.Kind.FIREBALL and Balance.WIND_FEEDS_FIRE
		if p.dead or not fire and (p.kind != Projectile.Kind.BOLT and p.kind != Projectile.Kind.SHARD or p.source == who) or not touches.call(p): continue
		out.append(p)
		p.shatter()
	return out

## Вихрь, который стоит на прямом пути от a до b.
static func vortex_on_way(n: Node, a: Vector3, b: Vector3) -> Vortex:
	for v in vortexes(n):
		var p := Vector2(v.global_position.x, v.global_position.z)
		if Geometry2D.get_closest_point_to_segment(p, Vector2(a.x, a.z), Vector2(b.x, b.z)).distance_to(p) < v.radius() * 0.75: return v
	return null

## Пропадёт ли мана-снаряд по дороге: в вихре или над горящей землёй.
## Край огня он проскочит, врага у ближнего края достанет, насквозь не пролетит.
static func burns_bolt(n: Node, a: Vector3, b: Vector3) -> bool:
	if Balance.VORTEX_EATS_BOLTS and vortex_on_way(n, a, b) != null or eaten_by(n, a, b, Balance.BOLT_RADIUS, Projectile.Kind.BOLT, Spells.School.MANA) != null: return true
	return Balance.FIRE_STOPS_BOLTS and fire_on_way(n, a, b) > Balance.PILLAR_RADIUS

## Ближайшая к p точка карты, где можно стоять.
static func clamp_to_arena(p: Vector3) -> Vector3: return Place.now.hold(p) if Place.now else Place.flat(p)

## Взрыв. Бьёт всех вокруг, хозяина тоже. direct получает полный урон, остальные долю по расстоянию.
static func explode(n: Node3D, at: Vector3, radius: float, damage: float, kind: Hit.Kind, src: Fighter, direct: Fighter, push: float, stagger: float, middle := Balance.FIREBALL_SPLASH, edge := Balance.FIREBALL_SPLASH_EDGE, heavy := false, skill := "") -> void:
	heat(n, at, at, radius, damage / Balance.FIREBALL_DAMAGE_MAX, src as Mage)
	for m in fighters(n):
		if not m.alive(): continue
		var to := m.global_position - Vector3(at.x, 0, at.z)
		to.y = 0
		var d := maxf(0.0, to.length() - m.hit_radius())
		if m != direct:
			if d > radius: continue
			if wall_between(n, at, m.chest()): continue
		var k := 1.0 if m == direct else lerpf(middle, edge, d / radius)
		var dir := to.normalized() if to.length() > 0.05 else -m.facing()
		var h := Hit.make(kind, damage * k, src, m.chest() - dir * m.hit_radius())
		h.push = dir * push * lerpf(0.5, 1.0, k)
		h.stagger = stagger * k
		h.burns = true
		h.heavy = heavy
		h.skill = skill
		m.take_hit(h)
