class_name FieldSense
## Чутьё поля для тех, кто не колдует: куда сейчас ударит свой маг, куда целит герой и где под ногами плохо.
## Danger отвечает про то, что уже летит или горит, а здесь то, что ещё только готовится, и то, что надо обойти заранее.
## Насколько боец это видит, говорит Knight.wits: простой рыцарь замечает не всякий каст и поздно, сильный почти всегда и сразу.

const SPOTS := {meteor = Balance.METEOR_RADIUS, hail = Balance.HAIL_RADIUS, ice_spikes = Balance.SPIKES_RADIUS}      ## бьёт в круг под прицелом
const LANES := {ice_beam = [8.0, 0.35], ice_breath = [4.8, 1.5], frost = [8.0, 1.0], shackles = [13.0, 0.5], blade_fan = [6.5, 2.4], phoenix = [7.2, 0.8], fire_swarm = [6.0, 0.6]}   ## бьёт перед собой: докуда и какой полосой
const AROUND := {fire_ring = Balance.FIRERING_RADIUS, hurricane = Balance.HURRICANE_RADIUS_FULL}                     ## бьёт вокруг себя

## Куда придётся то, что этот маг сейчас колдует: отрезки [откуда, куда, полширины]. Круг это отрезок нулевой длины.
## at: в кого он целит. early: разглядеть и то, что только начато.
static func casts(m: Mage, at: Vector3, early: bool) -> Array:
	var me := Field.flat(m.global_position)
	var way := m.facing()
	var fire := m.size(Spells.School.FIRE)
	match m.act:
		Mage.Act.CHARGE:
			if m.charge < (0.15 if early else 0.3): return []
			var c := maxf(m.charge, 0.6)
			# шар рвётся у цели, а по дороге об любого, кто встал на пути
			var far := minf(Field.flat(at - me).length(), 14.0)
			return [[me, me + way * far, Balance.fireball_radius(c) * fire + 0.3], [me + way * far, me + way * far, Balance.fireball_blast(c) * fire]]
		Mage.Act.FLAME: return [[me, me + way * m.flame_range(), 1.3]]
		Mage.Act.DRILL: return [[me, me + way * 16.0, 0.5]] if m.charge > (0.3 if early else 0.6) else []
		Mage.Act.WAVE: return [[me, me + way * (Balance.WAVE_RANGE + 0.6), Balance.WAVE_WIDTH]]
		Mage.Act.BLADE: return [[me, me + way * (Balance.BLADE_RANGE + 0.6), Balance.BLADE_WIDTH]]
		Mage.Act.SWEEP: return [[me + way * 2.0, me + way * 2.0, 2.6]]
		Mage.Act.VORTEX: return [[me, me + way * 7.0, Balance.VORTEX_RADIUS]]
		Mage.Act.PILLAR when m.pillar_point != Vector3.INF: return [[Field.flat(m.pillar_point), Field.flat(m.pillar_point), Balance.PILLAR_RADIUS * fire]]
		Mage.Act.SPELL when m.casting:
			var id := m.casting.id
			var to := Field.flat(m.intent.ground)
			if SPOTS.has(id): return [[to, to, float(SPOTS[id]) * (fire if id == "meteor" else m.size(Spells.School.ICE))]]
			if AROUND.has(id): return [[me, me, float(AROUND[id])]]
			if LANES.has(id): return [[me, me + way * float(LANES[id][0]), float(LANES[id][1])]]
			if id == "fire_wall":
				var side := Field.flat(to - me).normalized().cross(Vector3.UP) * Balance.FIREWALL_LONG * 0.5 * fire
				return [[to - side, to + side, Balance.FIREWALL_HALF * fire + 0.2]]
	return []

## Насколько плохо оказаться там, куда бежишь: 0 ничего, от 3 уходить. Глубже в зоне хуже, поэтому выход найдётся сам.
static func worry(zones: Array, size: float, at: Vector3, vel: Vector3) -> float:
	var worst := 0.0
	for z: Array in zones:
		var r: float = z[2] + size + 0.25
		var d := Field.gap(at + vel * 0.4, z[0], z[1])
		if d < r: worst = maxf(worst, 3.0 * (1.0 - d / r) + 0.7)
	return worst

## Плохо ли стоять в этой точке: горит, лёд под ногами, вихрь. Холод вокруг мага ходит вместе с ним, его не переждать и не обойти, он не в счёт.
static func bad(n: Node, p: Vector3, size: float, hot_only := false) -> bool:
	for q in n.get_tree().get_nodes_in_group("pillars"):
		var z := q as FirePillar
		if (z.burning() or not z.fired) and Field.gap(p, z.global_position, z.global_position) < z.radius + size: return true
	for q in Combat.fields(n):
		if not q is IceWall and not q is ChillRing and (not hot_only or q.hot()) and q.danger(p, Vector3.ZERO, size) > 0.3: return true
	if hot_only: return false
	for v in Combat.vortexes(n): if not v.over and Field.gap(p, v.global_position, v.global_position) < v.radius() + size: return true
	return false

## Дорога в сторону way на far метров свободна от плохого?
static func clear(n: Node, at: Vector3, way: Vector3, far: float, size: float, hot_only := false, from := 0.7) -> bool:
	var i := from
	while i <= far:
		if bad(n, at + way * i, size, hot_only): return false
		i += 0.8
	return true

## Куда повернуть, чтобы обойти огонь и лёд, а не упереться в них. Ноль: обхода рядом нет, лучше подождать.
## side: какой стороной начал обходить, той и держится, а то метался бы у середины стены. 0: ещё не решил.
static func detour(me: Fighter, way: Vector3, far: float, side: float) -> Vector3:
	var at := Field.flat(me.global_position)
	var size := me.hit_radius() * 0.7
	var edge := 1.5 if bad(me, at, size) else 0.7                                       # уже у самого края или внутри: первый шаг не в счёт, его ведёт Danger
	if clear(me, at, way, minf(far, 5.0), size, false, 0.7): return way
	var turns: Array[float] = [30.0, -30.0, 60.0, -60.0, 90.0, -90.0, 115.0, -115.0]
	if side != 0.0: turns = [30.0 * side, 60.0 * side, 90.0 * side, 115.0 * side, -30.0 * side, -60.0 * side, -90.0 * side, -115.0 * side]
	for a in turns:
		var dir := way.rotated(Vector3.UP, deg_to_rad(a))
		if Place.now.room(me, dir, 2.0) > 1.6 and clear(me, at, dir, 2.8, size, false, edge): return dir
	return Vector3.ZERO

## Опасен ли маг для своих одним соседством: у огненного вокруг взрывы.
static func fiery(m: Mage) -> bool:
	var b := m.brain as AIBrain
	return b != null and b.lvl.school in [AILevel.School.FIRE, AILevel.School.BOTH]
