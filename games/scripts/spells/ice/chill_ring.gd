class_name ChillRing
extends Field
## Холод вокруг мага. Круг ходит за ним и студит всех внутри, кроме него самого: сначала медленнее идут, потом замерзают.
## Гасит горящую землю, чужой фаербол в нём теряет заряд. Огонь ненадолго прогоняет холод из круга. За камнем не достаёт.

signal touched(m: Fighter)
signal steamed(at: Vector3, k: float)  ## лёд встретил огонь
signal ended

var radius := 1.0
var power := 1.0                       ## сколько холода сейчас в круге
var over := false
var _tick := Balance.CHILL_TICK
var _met: Array[Node] = []             ## какие фаерболы уже остудил
var _scored := false                   ## для счёта: одно включение, одно попадание

static func raise(src: Mage, id: String) -> ChillRing:
	var r := ChillRing.new()
	r.radius = r.reach(src)
	r.place(src, id, flat(src.global_position))
	return r

## Сам по себе круг себя не раздувает: его размер решает режим.
func reach(who: Mage) -> float: return Balance.CHILL_RADIUS * who.size(Spells.School.ICE) if who.mode == Mage.Mode.ICE and Balance.DEEP_OWN else Balance.CHILL_RADIUS * who._by_mode(Spells.School.ICE, Balance.MODE_WIDE, Balance.MODE_NARROW)

func _physics_process(dt: float) -> void:
	age += dt
	if over: return
	if not source.alive(): end(); return
	global_position = flat(source.global_position)
	radius = reach(source)                                               # режим могли сменить на ходу
	power = minf(1.0, power + Balance.CHILL_RECOVERS * dt)
	for n in get_tree().get_nodes_in_group("projectiles"):
		var p := n as Projectile
		if p.source == source or p.dead or _met.has(p) or p.school != Spells.School.FIRE or p.cuts() or flat(p.global_position - global_position).length() > radius + p.radius: continue
		_met.append(p)
		steamed.emit(p.global_position, 0.5)
		p.cool(Balance.CHILL_EATS_BALL * power)
	_tick -= dt
	if _tick > 0.0: return
	_tick += Balance.CHILL_TICK
	_met.assign(_met.filter(func(n: Variant) -> bool: return is_instance_valid(n)))
	var k := Balance.CHILL_TICK * power
	for n in get_tree().get_nodes_in_group("pillars"):
		var z := n as FirePillar
		if z.burning() and gap(z.global_position, global_position, global_position) < z.radius + radius: z.cool(k * Balance.CHILL_DOUSES); steamed.emit(z.global_position, 0.2)
	for q in Combat.fields(self): if q.hot() and q.covers(global_position, global_position, radius): q.cool(k * Balance.CHILL_DOUSES, source)
	if power < 0.05: return
	for m in Combat.fighters(self):
		if m == source or not m.alive() or flat(m.global_position - global_position).length() > radius + m.hit_radius() * 0.5 or Combat.wall_between(self, source.chest(), m.chest()): continue
		var h := Hit.make(Hit.Kind.ICE, Balance.CHILL_DPS * k, source, m.chest() - flat(m.global_position - global_position).normalized() * m.hit_radius())
		h.skill = skill
		h.again = _scored
		if source.against(m): _scored = true
		h.chill = Balance.CHILL_RATE * k
		h.breaks_cast = false
		m.take_hit(h)
		touched.emit(m)

func cold() -> bool: return not over and power > 0.1
func covers(a: Vector3, b: Vector3, wide: float) -> bool: return not over and gap(global_position, a, b) < radius + wide

func warm(k: float, _who: Mage) -> void:
	if over: return
	power = maxf(0.0, power - k * Balance.CHILL_FEARS)
	steamed.emit(global_position, k)

func end() -> void:
	if over: return
	over = true
	ended.emit()
	gone(1.4)

## Рядом с ним неуютно, и чем ближе, тем хуже. Самого хозяина это не касается.
func danger(me: Vector3, vel: Vector3, size: float) -> float:
	if over or flat(me - global_position).length() < 0.1: return 0.0
	var d := flat(me + vel * 0.3 - global_position).length()
	return (0.4 + 0.9 * (1.0 - d / (radius + size))) * power if d < radius + size else 0.0
