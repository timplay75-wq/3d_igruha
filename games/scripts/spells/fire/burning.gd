class_name Burning
extends Field
## Горящая земля: полоса от a до b, шириной wide в каждую сторону (a и b в одной точке: круг). Жжёт каждого, кто в ней стоит,
## хозяина тоже. Может сначала полежать меткой, потом вспыхнуть от середины к краям.
## Из неё сделаны стена огня, след феникса и земля после метеора.

signal flared                          ## метка вспыхнула
signal scorched(m: Fighter)            ## вспышка застала его здесь
signal fanned(dir: Vector3)            ## порыв погнал с неё волну огня
signal hissed(k: float)                ## холод её гасит

const TICK := 0.25

var a := Vector3.ZERO                  ## концы полосы
var b := Vector3.ZERO
var wide := 0.5                        ## половина толщины
var wait := 0.0                        ## сколько лежит меткой
var spread := 0.0                      ## за сколько огонь добегает от середины до краёв
var flare := 0.0                       ## урон, когда вспыхивает
var burn := 1.0                        ## сколько потом горит
var dps := 10.0
var solid := false                     ## стоит стеной: мана-снаряды и сосульки в ней сгорают
var force := 0.3                       ## сила огня против льда: стена сильнее, след слабее
var scored := false                    ## это нажатие уже попало по врагу: в счёт больше не идёт

var crept := false                     ## огонь отсюда уже уполз по ветру

var _lit := false
var _tick := 0.0
var _met: Array[Fighter] = []          ## кого уже обожгла вспышка
var _due: Array[Array] = []            ## кого настигнет волна: через сколько секунд, кто и чей был порыв

func burning() -> bool: return age >= wait and age < wait + burn
## Сколько ещё гореть.
func left() -> float: return wait + burn - age
## Докуда огонь уже добежал от середины: 0..1.
func open() -> float: return 1.0 if spread <= 0.0 else clampf((age - wait) / spread, 0.0, 1.0)

func _physics_process(dt: float) -> void:
	age += dt
	_reach(dt)
	if age < wait or not is_in_group("fields"): return
	if not _lit:
		_lit = true
		_tick = TICK if flare <= 0.0 else spread + TICK
		flared.emit()
		Combat.heat(self, a, b, wide, 0.4, source)
	if not burning(): gone(1.5); return
	if flare > 0.0 and age < wait + spread + dt * 2.0:
		for m in _inside():
			if _met.has(m): continue
			_met.append(m)
			scorched.emit(m)
			m.take_hit(_burn(flare, m, true))
	_tick -= dt
	if _tick > 0.0: return
	_tick += TICK
	Combat.heat(self, a, b, wide, 0.06, source)
	Laws.on_ice(self, a, b, wide, TICK)
	for m in _inside(): m.take_hit(_burn(dps * TICK, m, false))

func _inside() -> Array[Fighter]:
	var k := open()
	var from := global_position.lerp(a, k)
	var to := global_position.lerp(b, k)
	var out: Array[Fighter] = []
	for m in Combat.fighters(self): if m.alive() and gap(m.global_position, from, to) <= wide + Balance.BODY_RADIUS * 0.5: out.append(m)
	return out

func _burn(amount: float, m: Fighter, breaks: bool, who := source) -> Hit:
	var h := Hit.make(Hit.Kind.FLAME, amount, who, m.chest())
	h.breaks_cast = breaks
	h.burns = true
	h.ground = true
	if who != source: return h
	h.skill = skill
	h.again = scored
	if source.against(m): scored = true
	return h

# ------------------------------------------------------------ что с ней делают другие
func hot() -> bool: return burning()
func might() -> float: return force * source.power(Spells.School.FIRE)
func loose() -> bool: return flare <= 0.0
func covers(p: Vector3, q: Vector3, w: float) -> bool:
	var near := Geometry2D.get_closest_points_between_segments(Vector2(p.x, p.z), Vector2(q.x, q.z), Vector2(a.x, a.z), Vector2(b.x, b.z))
	return near[0].distance_to(near[1]) < w + wide
func eats(kind: Projectile.Kind, school: Spells.School) -> bool:
	return solid and burning() and Balance.FIREWALL_EATS and Laws.burns(kind, school)
func cool(k: float, _who: Mage) -> void:
	if not burning(): return
	age += k * Balance.ICE_EATS_FIRE
	hissed.emit(k)

func burns_for() -> float: return left() if burning() else 0.0
func snuff() -> void:
	if not burning(): return
	age = wait + burn
	hissed.emit(1.0)
	Fx.dust(global_position + Vector3.UP * 0.3, Vector3.UP, 8, 1.6, 1.0, 0.9, true)
func creep(dir: Vector3, who: Mage) -> void:
	if crept: return
	crept = true
	crawl(self, a, b, wide, dir, who, dps, solid, force)

## Огонь с места from (полоса от p до q) переполз по ветру: рядом загорелась такая же земля и догорит вместе с ним.
static func crawl(from: Field, p: Vector3, q: Vector3, half: float, dir: Vector3, who: Mage, hurts: float, stands: bool, strong: float) -> void:
	var z := Burning.new()
	z.wide = clampf(half * 0.65, 0.8, 1.6)
	# ветер вдоль полосы: ползёт только её передний край
	if absf((q - p).normalized().dot(dir)) > 0.7: p = p if p.dot(dir) > q.dot(dir) else q; q = p
	var step := dir * (half + z.wide * 0.8)
	var mid := flat((p + q) * 0.5)
	if Combat.wall_between(who, mid + Vector3.UP * 0.5, mid + step + Vector3.UP * 0.5) or Place.now and (Place.now.chasm(mid + step) or Place.now.over(mid + step, 0.0) > 0.0): z.free(); return
	z.a = p + step
	z.b = q + step
	z.burn = from.burns_for()
	z.dps = hurts
	z.solid = stands
	z.force = strong
	z.scored = true
	z.place(from.source if from.source else who, from.skill, mid + step)
	if p == q: FireFx.ground(z)
	else: FireFx.wall(z)
	FireFx.hear(z, "flame_start", "ground_fire_loop", -6.0)

## Порыв: огонь срывается с неё волной, а сама она ползёт по ветру. Что именно, решают правила.
func blow(dir: Vector3, who: Mage) -> void:
	if not burning() or age <= 0.0 or not Balance.WIND_FEEDS_FIRE: return        # только что переползла: этот же порыв её не трогает
	if not Laws.gust_ground(self, dir, who): return
	fanned.emit(dir)
	# достанется всем, кто был на пути волны, даже если тот же ветер их и уносит
	for m in Combat.fighters(self):
		if m == who or not m.alive(): continue
		for i in 8:
			var gone_ := Balance.FAN_WAVE_LENGTH * i / 7.0
			var from := m.global_position - dir * gone_
			if gap(from, a, b) > wide + m.hit_radius(): continue
			if not Combat.wall_between(self, _nearest(from) + Vector3.UP, m.chest()): _due.append([gone_ / Balance.FAN_SPEED, m, who])
			break

func _reach(dt: float) -> void:
	for q: Array in _due.duplicate():
		q[0] -= dt
		if q[0] > 0.0: continue
		_due.erase(q)
		if not is_instance_valid(q[1]) or not (q[1] as Fighter).alive(): continue
		scorched.emit(q[1])
		(q[1] as Fighter).take_hit(_burn(Balance.FAN_WAVE, q[1], true, q[2]))

func _nearest(p: Vector3) -> Vector3:
	var q := Geometry2D.get_closest_point_to_segment(Vector2(p.x, p.z), Vector2(a.x, a.z), Vector2(b.x, b.z))
	return Vector3(q.x, 0, q.y)

# ------------------------------------------------------------ как её видят враги
func danger(me: Vector3, vel: Vector3, size: float) -> float:
	var r := wide + size + 0.2
	if left() <= 0.0: return 0.0
	if not burning():
		var d := gap(me + vel * clampf(wait - age, 0.15, 0.7), a, b)
		if d < r: return 5.0 * (1.0 - d / r) + 1.0
	if gap(me, a, b) < r:
		var d := gap(me + vel * 0.25, a, b)
		return 4.0 * (1.0 - d / r) + 1.5 if burning() and d < r else 0.0
	for k: float in [0.15, 0.3, 0.45, 0.6]:
		if gap(me + vel * k, a, b) < r: return 6.0 - 5.0 * k if left() > k else 0.0
	return 0.0

func way_out(me: Vector3) -> Vector3:
	var out := flat(me - _nearest(me))
	if out.length() > 0.05: return out.normalized()
	return flat(b - a).cross(Vector3.UP).normalized()
