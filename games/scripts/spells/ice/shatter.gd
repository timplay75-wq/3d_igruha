class_name Shatter
extends Spell
## Раскол: мана-всплеск. Маг сжимает ману в ладонях и отпускает, круг бежит во все стороны, и весь лёд, до которого он дошёл,
## взрывается: стены, наледь, следы от снарядов, ледяной вихрь и холод на врагах. Чем больше льда успел оставить, тем сильнее.
## Льду камень не помеха, а бойца за камнем сам круг не достаёт. Хозяина взрывы следов и стен не трогают.

var _done := false
var _knot: Node3D

func cost() -> float: return Balance.SHATTER_COST
func walk() -> float: return Balance.SHATTER_MOVE

func begin() -> void:
	_done = false
	_knot = ManaBurstFx.gather(mage)
	Sfx.play("shatter_rise", mage.muzzle())

func run(_dt: float) -> bool:
	if t < Balance.SHATTER_WINDUP: return false
	if not _done: _done = true; _drop(); strike()
	return t >= Balance.SHATTER_WINDUP + Balance.SHATTER_RECOVER

func strike() -> Wave:
	var w := _make(mage.global_position)
	Sfx.play("shatter", w.global_position)
	mage.spell_cast.emit(id)
	return w

func _make(at: Vector3) -> Wave:
	var w := Wave.new()
	w.far = reach(mage)
	w.place(mage, id, at)
	ManaBurstFx.burst(w)
	return w

func _drop() -> void: if _knot: _knot.queue_free(); _knot = null

func stop(broken: bool) -> void:
	if _knot and broken: ManaBurstFx.lost(_knot.global_position, mage)
	_drop()

func warm() -> void:
	_make(Vector3(-1, 0, -1)).set_physics_process(false)
	IceTraceFx.warm(mage)

func zone() -> Dictionary: return {} if _done else {far = reach(mage), angle = 180.0, speed = Balance.SHATTER_SPEED, left = Balance.SHATTER_WINDUP - t, cost = cost()}

# ---------- сколько он сейчас стоит
static func reach(who: Mage) -> float: return Balance.SHATTER_REACH * who.size(Spells.School.ICE)

## Сколько урона раскол нанёс бы этому бойцу прямо сейчас: холод на нём, следы, стены и наледь рядом. Ничего не меняет.
static func worth(who: Mage, m: Fighter) -> float:
	if who == null or not m.alive(): return 0.0
	var far := reach(who)
	var sum := 0.0
	if Field.flat(m.global_position - who.global_position).length() - m.hit_radius() < far and open(who, who.global_position, m.global_position):
		sum = _bite(m, who.global_position, m.chill) * (Balance.CRACK_DAMAGE if m.frozen() else 1.0) * (0.25 if m.shielded() and not m.frozen() else 1.0)
	var all: Array[float] = []
	for q in Combat.fields(who):
		if not q.breaks() or not q.covers(who.global_position, who.global_position, far): continue
		var k := q.crack_worth(m)
		if k > 0.0: all.append(k * (0.25 if m.shielded() else 1.0))
	all.sort()
	all.reverse()
	for i in all.size(): sum += all[i] * pow(Balance.SHATTER_NEXT, i)
	return sum * who.power(Spells.School.ICE)

## Удар самого круга по бойцу, без режимов.
static func _bite(m: Fighter, from: Vector3, chill: float) -> float:
	var cold := 1.0 if m.frozen() else chill
	var tied := m.bound_left > 0.0
	if cold <= 0.0 and not tied and Field.flat(m.global_position - from).length() > Balance.SHATTER_NEAR: return 0.0
	var dmg := Balance.SHATTER_PLAIN
	if m.frozen(): dmg = Balance.SHATTER_FROZEN
	elif cold > 0.0: dmg = Balance.SHATTER_COLD.x + Balance.SHATTER_COLD.y * cold
	return dmg + (Balance.SHATTER_BOUND if tied else 0.0)

## Нет ли камня или пропасти между местом удара и этой точкой.
static func open(n: Node3D, from: Vector3, to: Vector3) -> bool:
	var way := Field.flat(to - from)
	if Place.now.land(from, way.normalized(), way.length()) < way.length() - 0.05: return false
	return Combat.ray(n, Field.flat(from) + Vector3.UP * Wave.LOW, Field.flat(to) + Vector3.UP * Wave.LOW).is_empty()

# ---------- взрывы льда
static var _wave: Wave                 ## круг, который прямо сейчас взрывает лёд: он помнит, кого уже задело

## Сколько достанется бойцу от взрыва радиусом far в точке at. Дальше или за камнем ничего.
static func falls(n: Node3D, at: Vector3, far: float, amount: float, m: Fighter) -> float:
	var d := maxf(0.0, Field.flat(m.global_position - at).length() - m.hit_radius())
	if d > far or Combat.wall_between(n, Field.flat(at) + Vector3.UP * Balance.CHEST, m.chest()): return 0.0
	return amount * lerpf(1.0, Balance.SHATTER_EDGE, d / far)

## Лёд взорвался. Каждый следующий взрыв одного раскола бьёт того же бойца слабее.
static func blast(who: Mage, at: Vector3, far: float, amount: float, chill := 0.0, heavy := false, but: Fighter = null) -> void:
	for q in who.get_tree().get_nodes_in_group("projectiles"):
		var p := q as Projectile
		if not p.dead and p.school == Spells.School.FIRE and not p.cuts() and Field.flat(p.global_position - at).length() < far + p.radius: p.cool(Balance.FROST_WEARS * who.power(Spells.School.ICE))
	for m in Combat.fighters(who):
		if m == who or m == but or not m.alive(): continue
		var k := falls(who, at, far, amount, m)
		if k <= 0.0: continue
		var way := Field.flat(m.global_position - at)
		var h := Hit.make(Hit.Kind.ICE, k * share(m), who, m.chest() - way.normalized() * m.hit_radius())
		h.chill = chill
		h.heavy = heavy
		h.push = way.normalized() * 2.5
		if who.against(m): h.skill = score()
		m.take_hit(h)

## Доля урона для этого бойца: первый взрыв целиком, дальше меньше.
static func share(m: Fighter) -> float:
	if not is_instance_valid(_wave): return 1.0
	var n: int = _wave.hurt.get(m, 0)
	_wave.hurt[m] = n + 1
	return pow(Balance.SHATTER_NEXT, n)
## В счёт идёт одно попадание за раскол.
static func score() -> String:
	if not is_instance_valid(_wave) or _wave.counted: return ""
	_wave.counted = true
	return _wave.skill

# ---------- вид
func hands() -> Array: return [Fx._mana_of(mage), 0.4 if _done else 0.6 + 1.6 * minf(1.0, t / Balance.SHATTER_WINDUP)]
## Сжимает ману у груди, чуть присев, и рывком раскидывает руки в стороны.
func pose(s: float, _mine: bool) -> Dictionary:
	if t < Balance.SHATTER_WINDUP * 0.8:
		return {pos = Vector3(s * 0.10, 1.12, 0.34), dir = Vector3(-s * 0.2, 0.7, 0.6), palm = Vector3(-s, 0.0, 0.1), pole = Vector3(s, -0.2, 0.0), bend = 0.24, nod = 0.16, curl = 0.35, k = 32.0}
	return {pos = Vector3(s * 0.66, 1.18, 0.16), dir = Vector3(s, 0.10, 0.25), palm = Vector3(s * 0.4, -0.1, 0.9), pole = Vector3(s * 0.3, -0.8, -0.4), bend = -0.22, nod = -0.20, curl = 0.0, k = 52.0}
func frame(dt: float, mid: Vector3) -> void: ManaBurstFx.hold(_knot, mid, t / Balance.SHATTER_WINDUP, dt)

## Круг маны. До каждого льда и бойца доходит один раз.
class Wave extends Field:
	signal met(m: Fighter, cold: float)            ## дошёл до бойца. cold: сколько на нём было холода, 1 замёрз
	signal scattered(at: Vector3)                  ## взорвал ледяной вихрь
	signal burst(q: Field)                         ## взорвал лёд, который лежал в мире

	const LOW := 0.4                               ## на такой высоте от земли его держит камень
	var far := 7.0
	var front := 0.0
	var hurt := {}                                 ## сколько взрывов уже задело каждого
	var counted := false
	var _passed: Array[Node] = []
	var _was := {}                                 ## сколько холода было на каждом до раскола: свои же взрывы урона не добавляют

	func _ready() -> void: for m in Combat.fighters(self): _was[m] = m.chill

	func _physics_process(dt: float) -> void:
		if not is_in_group("fields"): return
		age += dt
		front = minf(far, front + Balance.SHATTER_SPEED * dt)
		Shatter._wave = self
		# сначала лёд: стена на пути рушится, и круг бежит дальше
		for q in Combat.fields(self):
			if q != self and q.breaks() and not _passed.has(q) and q.covers(global_position, global_position, front):
				_passed.append(q)
				burst.emit(q)
				q.crack(source)
		for v in Combat.vortexes(self):
			if v.frost > 0.3 and not _passed.has(v) and flat(v.global_position - global_position).length() - v.radius() * 0.5 < front:
				_passed.append(v)
				_scatter(v)
		for m in Combat.fighters(self):
			if source.against(m) and m.alive() and not _passed.has(m) and flat(m.global_position - global_position).length() - m.hit_radius() < front:
				_passed.append(m)
				if Shatter.open(self, global_position, m.global_position): _reach(m)
		Shatter._wave = null
		if front >= far: gone(2.0)

	func _reach(m: Fighter) -> void:
		var chill: float = _was.get(m, m.chill)
		var dmg := Shatter._bite(m, global_position, chill)
		if dmg <= 0.0: return
		var cold := 1.0 if m.frozen() else chill
		var h := Hit.make(Hit.Kind.ICE, dmg, source, m.global_position + Vector3.UP * 0.6)
		h.heavy = m.frozen()                       # замёрзшего разбивает в любом режиме
		h.push = flat(m.global_position - global_position).normalized() * lerpf(1.5, 5.0, cold)
		h.skill = Shatter.score()
		var safe := m.shielded()
		met.emit(m, cold)
		m.take_hit(h)
		if Balance.SHATTER_EATS and not safe and m.alive(): m.chill = 0.0; m.bound_left = 0.0
		# лёд на нём взорвался: достаётся и тем, кто стоит рядом
		if cold > 0.3 and not safe: Shatter.blast(source, m.global_position, Balance.SHATTER_BODY_FAR * (Balance.SHATTER_DEEP if source.deep() else 1.0), Balance.SHATTER_BODY * cold, 0.15, false, m)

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
			p.burst.connect(func(_at: Vector3, _n: Vector3, m: Fighter) -> void: if source.against(m) and not counted: counted = true; p.skill = skill)
