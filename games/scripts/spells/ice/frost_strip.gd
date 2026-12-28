class_name FrostStrip
extends Field
## Наледь: бежит по земле вперёд и бьёт фронтом, потом лежит. Ноги на ней вязнут у всех, и у хозяина тоже.
## Гасит огонь под собой, а огонь её топит. Порыв сдувает с неё ледяную крошку, раскол поднимает из неё шипы.

signal bitten(m: Fighter)              ## фронт дошёл до него
signal melted(k: float)
signal blown(dir: Vector3)
signal slashed(a: Vector3, b: Vector3, half: float)   ## рассечение прорезало в ней полосу
signal ended(spiked: bool)

var way := Vector3.FORWARD
var full := 1.0                        ## весь путь
var long := 1.0                        ## а столько пробежит на деле: дальше может быть камень
var done := 0.0                        ## столько уже пробежала
var wide := Vector2.ONE                ## половина ширины в начале и в конце всего пути
var life := 1.0                        ## сколько ещё пролежит
var over := false
var slits: Array = []                  ## прорези: [начало, конец, половина ширины]
var _met: Array[Node] = []
var _tick := 0.0
var _scored := false                   ## для счёта: одно нажатие, одно попадание

static func run(src: Mage, id: String) -> FrostStrip:
	var f := FrostStrip.new()
	var k := src.size(Spells.School.ICE)
	f.way = src.facing()
	f.full = Balance.FROST_LONG * k
	f.wide = Vector2(Balance.FROST_NARROW, Balance.FROST_WIDE) * 0.5 * k
	f.life = Balance.FROST_LIFE * src.lasts(Spells.School.ICE)
	var far := Place.now.land(src.global_position, f.way, Balance.FROST_FROM + f.full, true)      # до пропасти или до лавы
	f.long = clampf(Combat.free_distance(src, src.chest(), f.way, far) - Balance.FROST_FROM, 0.3, f.full)
	f.basis = Basis.looking_at(f.way)
	f.place(src, id, src.global_position + f.way * Balance.FROST_FROM)
	return f

## Половина ширины на расстоянии u от начала.
func half(u: float) -> float: return lerpf(wide.x, wide.y, clampf(u / full, 0.0, 1.0))
func head() -> Vector3: return global_position + way * done
## Рассечение прорезало наледь насквозь: там снова голый камень.
func slit(a: Vector3, b: Vector3, thick: float) -> void:
	if over or slits.size() >= 4 or not covers(a, b, 0.0): return
	slits.append([a, b, thick])
	slashed.emit(a, b, thick)
## Стоит ли тело радиуса size в точке p на наледи.
func on(p: Vector3, size := 0.0) -> bool:
	for q: Array in slits: if gap(p, q[0], q[1]) < q[2]: return false
	var to := flat(p - global_position)
	var u := to.dot(way)
	return u > -size and u < done + size and (to - way * u).length() < half(u) + size

func _physics_process(dt: float) -> void:
	age += dt
	if over: return
	if done < long: _go(dt)
	else: life -= dt
	if life <= 0.0: end(false); return
	_tick -= dt
	if _tick <= 0.0: _tick += 0.25; _douse(0.25)
	for m in Combat.fighters(self): if m.alive() and m.control and on(m.global_position): _hold(m, dt)

## Фронт прошёл ещё немного: бьёт, кого накрыл, и гасит огонь.
func _go(dt: float) -> void:
	var was := done
	done = minf(long, done + Balance.FROST_SPEED * dt)
	for m in Combat.fighters(self):
		if m == source or not m.alive() or _met.has(m): continue
		var to := flat(m.global_position - global_position)
		var u := to.dot(way)
		if u < was - 0.6 or u > done + m.hit_radius() or (to - way * u).length() > half(u) + m.hit_radius() * 0.7 or Combat.wall_between(self, global_position + Vector3.UP * Balance.CHEST, m.chest()): continue
		_met.append(m)
		var h := _hit(Balance.FROST_DAMAGE, m)
		h.chill = Balance.FROST_CHILL
		h.push = way * 2.5
		m.take_hit(h)
		bitten.emit(m)
	# осколки бьют из земли прямо под фаерболом: слабый гаснет, сильный слабеет
	for n in get_tree().get_nodes_in_group("projectiles"):
		var p := n as Projectile
		if p.dead or _met.has(p) or p.school != Spells.School.FIRE or p.cuts() or not covers(p.global_position, p.global_position, p.radius) or flat(p.global_position - global_position).dot(way) < was - 1.2: continue
		_met.append(p)
		p.cool(Balance.FROST_WEARS * source.power(Spells.School.ICE))
	for n in get_tree().get_nodes_in_group("pillars"): if not _met.has(n) and (n as FirePillar).fired and _under(n as FirePillar): _met.append(n); (n as FirePillar).cool(1.0)
	for q in Combat.fields(self): if q != self and not q is FrostStrip and not _met.has(q) and q.covers(global_position + way * was, head(), half(done)): _met.append(q); q.cool(1.0, source)

func _under(z: FirePillar) -> bool: return covers(z.global_position, z.global_position, z.radius)
## Горящее, что оказалось на ней потом, гасит понемногу.
func _douse(k: float) -> void:
	for n in get_tree().get_nodes_in_group("pillars"): if (n as FirePillar).burning() and _under(n as FirePillar): (n as FirePillar).cool(k)
	for q in Combat.fields(self): if q.hot() and q.covers(global_position, head(), half(done)): q.cool(k, source)

## Ноги вязнут: холод сам подтягивается и не уходит, но заморозить так нельзя. Щит держит большую часть.
func _hold(m: Fighter, dt: float) -> void: grip(m, source, Balance.FROST_HOLDS, dt)
static func grip(m: Fighter, who: Mage, holds: float, dt: float) -> void:
	if m.frozen(): return
	var lets := m.lets_cold(who)
	var most := minf(0.9, holds * who.power(Spells.School.ICE)) * (Balance.SHIELD_COLD if m.shielded() else 1.0) * lets
	if m.burn_left > 0.0 and not m.shielded(): m.burn_left = 0.0; m.doused.emit()
	if lets <= 0.0: return
	if m.chill <= most + 0.01: m._chilled_at = m.clock
	m.chill = maxf(m.chill, minf(most, m.chill + Balance.FROST_GRIP * dt))

func _hit(amount: float, m: Fighter) -> Hit:
	var h := Hit.make(Hit.Kind.ICE, amount, source, m.chest() - way * m.hit_radius())
	h.skill = skill
	h.again = _scored
	if source.against(m): _scored = true
	return h

# ------------------------------------------------------------ что с ней делают
func cold() -> bool: return not over
func covers(a: Vector3, b: Vector3, by: float) -> bool:
	if over or done < 0.05: return false
	var s := Vector2(global_position.x, global_position.z)
	var e := Vector2(head().x, head().z)
	var q := Vector2(a.x, a.z)
	if a.distance_to(b) < 0.01: var o := Geometry2D.get_closest_point_to_segment(q, s, e); return o.distance_to(q) < by + half(o.distance_to(s))
	var p := Geometry2D.get_closest_points_between_segments(q, Vector2(b.x, b.z), s, e)
	return p[0].distance_to(p[1]) < by + half(p[1].distance_to(s))

func warm(k: float, _who: Mage) -> void:
	if over: return
	life -= k * Balance.FROST_MELTS
	melted.emit(k)

## Порыв: ледяная крошка летит по ветру и сечёт тех, кто на наледи и чуть дальше.
func blow(dir: Vector3, who: Mage) -> void:
	if over: return
	life -= Balance.FROST_GUST_EATS
	blown.emit(dir)
	for m in Combat.fighters(self):
		if m == who or not m.alive() or flat(m.global_position - who.global_position).dot(dir) < 0.0 or Combat.wall_between(self, who.chest(), m.chest()): continue
		var back := 0.0
		while back <= Balance.FROST_GUST_FAR and not on(m.global_position - dir * back, m.hit_radius()): back += 0.25
		if back > Balance.FROST_GUST_FAR: continue
		var h := _hit(Balance.FROST_GUST_DAMAGE, m)
		h.source = who
		h.chill = Balance.FROST_GUST_CHILL
		m.take_hit(h)

## Раскол: шипы разом по всей длине, и наледи больше нет. Хозяина они тоже достанут.
func crack(who: Mage) -> void:
	if over: return
	for m in Combat.fighters(self):
		if not m.alive() or not on(m.global_position, m.hit_radius() * 0.5): continue
		var h := _hit(Balance.FROST_SPIKES * Shatter.share(m), m)
		h.source = who
		h.stagger = 0.2
		m.take_hit(h)
	end(true)
func crack_worth(m: Fighter) -> float: return Balance.FROST_SPIKES if on(m.global_position, m.hit_radius() * 0.5) else 0.0

func end(spiked: bool) -> void:
	if over: return
	over = true
	ended.emit(spiked)
	gone(1.8)

## Фронт бежит прямо на него: в сторону. А на саму наледь лучше просто не заходить.
func danger(me: Vector3, vel: Vector3, size: float) -> float:
	if over: return 0.0
	var to := flat(me + vel * 0.3 - global_position)
	var u := to.dot(way)
	var off := (to - way * u).length()
	if done < long and u > done and u < long + size and off < half(u) + size and (u - done) / Balance.FROST_SPEED < 0.7: return 2.4 * (1.0 - off / (half(u) + size)) + 0.6
	return 0.8 if on(me + vel * 0.3, size * 0.5) else 0.0
## Через сколько фронт добежит до ближайшего врага: по этому враг-маг успевает отскочить рывком.
func strikes_in() -> float:
	var best := INF
	if over or done >= long: return best
	for m in Combat.fighters(self):
		var far := flat(m.global_position - global_position).dot(way) - done
		if source.against(m) and m.alive() and far > 0.0: best = minf(best, far / Balance.FROST_SPEED)
	return best
func way_out(me: Vector3) -> Vector3:
	var side := way.cross(Vector3.UP)
	return side if side.dot(me - global_position) >= 0.0 else -side
