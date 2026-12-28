class_name IceSpikes
extends Field
## Клыки в мире: сперва метка из инея, потом шипы бьют из земли, полторы секунды стоят и осыпаются. Пока стоят, это лёд: ветер сквозь них леденеет.

signal erupted
signal bitten(m: Fighter, held: bool)  ## задело; held: щит удержал
signal ended(cracked: bool)            ## осыпались сами или разбиты

var radius := 1.7
var left := 1.5                        ## сколько ещё стоять
var up := false                        ## шипы уже выросли
var _tick := 0.0

static func grow(src: Mage, id: String, at: Vector3) -> IceSpikes:
	var s := IceSpikes.new()
	s.radius = Balance.SPIKES_RADIUS * src.size(Spells.School.ICE) * (Balance.SPIKES_DEEP if src.deep() else 1.0)
	s.left = Balance.SPIKES_STAY * src.lasts(Spells.School.ICE)
	s.place(src, id, at)
	return s

func _physics_process(dt: float) -> void:
	age += dt
	if not up:
		if age >= Balance.SPIKES_DELAY: _burst()
		return
	left -= dt
	if left <= 0.0: _end(false); return
	_tick -= dt
	if _tick > 0.0: return
	_tick += 0.25
	for m in _inside():
		var h := Hit.make(Hit.Kind.ICE, 0.0, source, m.chest())
		h.breaks_cast = false
		h.chill = Balance.SPIKES_RATE * 0.25
		m.take_hit(h)

func _burst() -> void:
	up = true
	_tick = 0.4
	erupted.emit()
	Combat.cool(self, global_position, global_position, radius, Balance.SPIKES_COOLS, source)
	var counted := false
	for m in _inside():
		var out := flat(m.global_position - global_position)
		out = out.normalized() if out.length() > 0.1 else -m.facing()
		var h := Hit.make(Hit.Kind.ICE, Balance.SPIKES_DAMAGE, source, m.chest() - out * m.hit_radius())
		h.chill = Balance.SPIKES_CHILL
		h.stagger = Balance.SPIKES_TOSS
		h.push = out * Balance.SPIKES_PUSH
		h.skill = skill
		h.again = counted                                     # задели двоих: в счёте одно попадание
		if source.against(m): counted = true
		var held := m.shielded()
		m.take_hit(h)
		bitten.emit(m, held)

func _inside() -> Array[Fighter]:
	var out: Array[Fighter] = []
	for m in Combat.fighters(self): if m.alive() and flat(m.global_position - global_position).length() <= radius + Balance.BODY_RADIUS * 0.5: out.append(m)
	return out

func _end(cracked: bool) -> void:
	if not is_in_group("fields"): return
	set_physics_process(false)
	ended.emit(cracked)
	if not cracked: IceTrace.leave(source, global_position, Balance.SPIKES_TRACE)
	gone(1.4)

func cold() -> bool: return up
func covers(a: Vector3, b: Vector3, wide: float) -> bool: return gap(global_position, a, b) < radius + wide
func warm(k: float, _who: Mage) -> void: if up: left -= k * 2.0       # огонь их топит
func crack(who: Mage) -> void: if up: _end(true); Shatter.blast(who, global_position, radius + Balance.TRACE_REACH, Balance.SPIKES_BLAST, Balance.TRACE_CHILL)
func crack_worth(m: Fighter) -> float: return Shatter.falls(self, global_position, radius + Balance.TRACE_REACH, Balance.SPIKES_BLAST, m) if up else 0.0

func danger(me: Vector3, vel: Vector3, size: float) -> float:
	var r := radius + size + 0.15
	var soon := flat(me + vel * 0.3 - global_position).length()
	if soon >= r: return 0.0
	return 1.0 + (1.0 - soon / r) if up else 2.4 + 2.0 * (1.0 - soon / r)
func strikes_in() -> float: return INF if up else Balance.SPIKES_DELAY - age
