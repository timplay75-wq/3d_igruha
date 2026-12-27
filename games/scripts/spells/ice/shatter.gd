extends Spell
## Раскол: добивание. В сведённых руках вырастает ледяной клин, удар в землю, и во все стороны бежит волна трещин.
## Замёрзшего разбивает, озябшего бьёт тем больнее, чем он холоднее. Стена, наледь и ледяной вихрь разлетаются осколками.
## Камень волну держит, хозяина она не трогает.

var _done := false
var _wedge: Node3D

func cost() -> float: return Balance.SHATTER_COST
func walk() -> float: return Balance.SHATTER_MOVE

func begin() -> void:
	_done = false
	_wedge = IceShotsFx.wedge(mage)
	Sfx.play("shatter_rise", mage.muzzle())

func run(_dt: float) -> bool:
	if t < Balance.SHATTER_WINDUP: return false
	if not _done: _done = true; _drop(); strike()
	return t >= Balance.SHATTER_WINDUP + Balance.SHATTER_RECOVER

func strike() -> Wave:
	var ahead := Combat.free_distance(mage, mage.global_position + Vector3.UP * Wave.LOW, mage.facing(), 0.9)
	var w := _make(mage.global_position + mage.facing() * maxf(0.0, ahead - 0.3))
	Sfx.play("shatter", w.global_position)
	mage.spell_cast.emit(id)
	return w

func _make(at: Vector3) -> Wave:
	var w := Wave.new()
	w.far = Balance.SHATTER_REACH * mage.size(Spells.School.ICE)
	w.place(mage, id, at)
	IceShotsFx.quake(w)
	return w

func _drop() -> void: if _wedge: _wedge.queue_free(); _wedge = null

func stop(broken: bool) -> void:
	if _wedge and broken: IceFx.shards(_wedge.global_position, Vector3.UP, IceFx.of(mage), 8, 3.5, 80.0, 0.25, 0.4)
	_drop()

func warm() -> void: _make(Vector3(-1, 0, -1)).set_physics_process(false)

# ---------- вид
func hands() -> Array: return [IceFx.of(mage), 0.4 if _done else 0.6 + 1.6 * minf(1.0, t / Balance.SHATTER_WINDUP)]
## Заносит клин обеими руками над головой и вбивает в землю перед собой.
func pose(s: float, _mine: bool) -> Dictionary:
	if t < Balance.SHATTER_WINDUP * 0.62:
		return {pos = Vector3(s * 0.07, 1.80, 0.16), dir = Vector3(-s * 0.1, 0.9, 0.35), palm = Vector3(-s, 0.0, 0.25), pole = Vector3(s, 0.0, 0.3), bend = -0.20, nod = -0.10, curl = 0.65, k = 30.0}
	return {pos = Vector3(s * 0.07, 0.72, 0.52), dir = Vector3(-s * 0.1, -0.55, 0.85), palm = Vector3(-s, 0.0, 0.1), pole = Vector3(s, 0.3, -0.5), bend = 0.62, nod = -0.18, curl = 0.65, k = 46.0}
func frame(_dt: float, mid: Vector3) -> void: IceShotsFx.hold_wedge(_wedge, mid, t / Balance.SHATTER_WINDUP)

## Волна по земле. До каждого доходит один раз, за камень не забегает.
class Wave extends Field:
	signal met(m: Fighter, cold: float)            ## дошла до бойца. cold: сколько на нём было холода, 1 замёрз
	signal scattered(at: Vector3)                  ## разнесла ледяной вихрь

	const LOW := 0.4                               ## на такой высоте от земли её держит камень
	var far := 7.0
	var front := 0.0
	var _passed: Array[Node] = []
	var _counted := false

	func _physics_process(dt: float) -> void:
		if not is_in_group("fields"): return
		age += dt
		front = minf(far, front + Balance.SHATTER_SPEED * dt)
		# сначала лёд: стена на пути рушится, и волна бежит дальше
		for q in Combat.fields(self):
			if q != self and q.cold() and not _passed.has(q) and q.covers(global_position, global_position, front):
				_passed.append(q)
				if _open(q.global_position, q): q.crack(source)
		for v in Combat.vortexes(self):
			if v.frost > 0.3 and not _passed.has(v) and flat(v.global_position - global_position).length() - v.radius() * 0.5 < front:
				_passed.append(v)
				if _open(v.global_position): _scatter(v)
		for m in Combat.fighters(self):
			if source.against(m) and m.alive() and not _passed.has(m) and flat(m.global_position - global_position).length() - m.hit_radius() < front:
				_passed.append(m)
				if _open(m.global_position): _reach(m)
		if front >= far: gone(2.0)

	## Нет ли камня или пропасти между местом удара и этой точкой. Сам лёд, до которого дошла волна, не в счёт.
	func _open(to: Vector3, ice: Field = null) -> bool:
		var way := flat(to - global_position)
		if Place.now.land(global_position, way.normalized(), way.length()) < way.length() - 0.05: return false
		var r := Combat.ray(self, flat(global_position) + Vector3.UP * LOW, flat(to) + Vector3.UP * LOW)
		return r.is_empty() or ice != null and r.collider is Node and (r.collider as Node).get_parent() == ice

	func _reach(m: Fighter) -> void:
		var to := flat(m.global_position - global_position)
		var tied := m.bound_left > 0.0
		var cold := 1.0 if m.frozen() else m.chill
		if cold <= 0.0 and not tied and to.length() > Balance.SHATTER_NEAR: return
		var dmg := Balance.SHATTER_PLAIN
		if m.frozen(): dmg = Balance.SHATTER_FROZEN
		elif cold > 0.0: dmg = Balance.SHATTER_COLD.x + Balance.SHATTER_COLD.y * cold
		if tied: dmg += Balance.SHATTER_BOUND
		var h := Hit.make(Hit.Kind.ICE, dmg, source, m.global_position + Vector3.UP * 0.6)
		h.heavy = m.frozen()                       # замёрзшего разбивает в любом режиме
		h.push = to.normalized() * lerpf(1.5, 5.0, cold)
		if not _counted: _counted = true; h.skill = skill
		var safe := m.shielded()
		met.emit(m, cold)
		m.take_hit(h)
		if Balance.SHATTER_EATS and not safe and m.alive(): m.chill = 0.0; m.bound_left = 0.0

	## Ледяной вихрь разлетается сосульками во все стороны, одна из них всегда летит в ближайшего врага.
	func _scatter(v: Vortex) -> void:
		var at := flat(v.global_position) + Vector3.UP * Balance.CHEST
		var way := Vector3.FORWARD
		var best := INF
		for m in Combat.fighters(self):
			var to := flat(m.global_position - v.global_position)
			if source.against(m) and m.alive() and to.length() < best and to.length() > 0.1: best = to.length(); way = to.normalized()
		v.spend()
		scattered.emit(at)
		for i in Balance.SHATTER_SPIKES:
			var dir := way.rotated(Vector3.UP, TAU * i / Balance.SHATTER_SPIKES)
			var p := Projectile.shard(source, "", {vel = dir * Balance.ICICLE_SPEED, radius = Balance.ICICLE_RADIUS * source.size(Spells.School.ICE), life = Balance.SHATTER_REACH / Balance.ICICLE_SPEED,
				force = Balance.ICICLE_MIGHT, damage = Balance.ICICLE_DAMAGE, chill = Balance.ICICLE_CHILL, school = Spells.School.ICE, push = 1.6}, at + dir * 0.4)
			IceShotsFx.icicle(p, i == 0)
			p.burst.connect(func(_at: Vector3, _n: Vector3, m: Fighter) -> void: if source.against(m) and not _counted: _counted = true; p.skill = skill)
