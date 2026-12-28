class_name RingWave
extends Field
## Огненное кольцо: пока маг набирает огонь, на земле видно, докуда оно достанет, потом от середины бежит вал пламени.
## Каждого задевает один раз. Кто за камнем, того вал обходит.

signal burst                           ## вал побежал
signal caught(m: Fighter)              ## вал кого-то настиг
signal spent                           ## добежал до края
signal pierced(at: Vector3)            ## лёд пробил в нём дыру
signal dropped                         ## каст сбили, огонь рассыпался

const THICK := 0.9                     ## толщина самого вала

var radius := 1.0
var wait := 1.0                        ## через сколько побежит
var front := -1.0                      ## где он сейчас, метров от середины. Меньше нуля: ещё не побежал

var holes: Array[Vector2] = []         ## дыры от льда: угол и половина ширины, радианы
var _met := {}                         ## кого и что вал уже прошёл
var _scored := false

func running() -> bool: return front >= 0.0 and front < radius
func go() -> void:
	front = 0.0
	burst.emit()
func drop() -> void:
	if front >= 0.0: return
	dropped.emit()
	gone(0.5)

func _physics_process(dt: float) -> void:
	age += dt
	if not running(): return
	front = minf(radius, front + Balance.FIRERING_SPEED * dt)
	_sweep()
	if front < radius: return
	spent.emit()
	gone(1.4)

func _sweep() -> void:
	var here := global_position
	for v in Combat.vortexes(self): if gap(v.global_position, here, here) < front + v.radius() * 0.5 and _first(v): v.feed(Balance.FIRERING_HEAT)
	for q in Combat.fields(self): if q != self and q.covers(here, here, front) and _first(q): q.warm(Balance.FIRERING_HEAT, source)
	for m in Combat.fighters(self):
		if m == source or not m.alive(): continue
		var to := flat(m.global_position - here)
		var d := maxf(0.0, to.length() - m.hit_radius())
		if d > front or holed(m.global_position) or not _first(m) or Combat.wall_between(self, here + Vector3.UP * Balance.CHEST, m.chest()): continue
		var way := to.normalized() if to.length() > 0.05 else -m.facing()
		var h := Hit.make(Hit.Kind.PILLAR, lerpf(Balance.FIRERING_DAMAGE, Balance.FIRERING_EDGE, d / radius), source, m.chest() - way * m.hit_radius())
		h.push = way * Balance.FIRERING_PUSH
		h.stagger = Balance.FIRERING_STUN
		h.burns = true
		h.heavy = Balance.FIRERING_BREAKS
		h.skill = skill
		h.again = _scored
		if source.against(m): _scored = true
		caught.emit(m)
		m.take_hit(h)

func _first(q: Object) -> bool:
	if _met.has(q.get_instance_id()): return false
	_met[q.get_instance_id()] = true
	return true

# ------------------------------------------------------------ что с ним делают другие
func hot() -> bool: return running()
func might() -> float: return Balance.FIRERING_MIGHT * source.power(Spells.School.FIRE) if running() else 0.0
func torn(at: Vector3, force: float) -> void: if force > 0.35: pierce(at, 0.35 + force * 0.4)
## Лёд пробил в валу дыру: в эту сторону он дальше не бежит. half: половина дыры на том месте, м.
func pierce(at: Vector3, half: float) -> void:
	var to := flat(at - global_position)
	if to.length() < 0.3: return
	var a := atan2(to.z, to.x)
	var w := clampf(half / maxf(front, 0.6), 0.05, 0.9)
	for i in holes.size():
		if absf(angle_difference(holes[i].x, a)) < maxf(holes[i].y, w): holes[i].y = maxf(holes[i].y, w); return
	if holes.size() < 8: holes.append(Vector2(a, w)); pierced.emit(at)
func holed(at: Vector3) -> bool:
	var a := atan2(at.z - global_position.z, at.x - global_position.x)
	return holes.any(func(q: Vector2) -> bool: return absf(angle_difference(q.x, a)) < q.y)
## Мана-снаряды и лёд в валу сгорают, фаерболы он пропускает.
func eats(kind: Projectile.Kind, school: Spells.School) -> bool:
	return Balance.FIRERING_EATS and running() and Laws.burns(kind, school)
func covers(p: Vector3, q: Vector3, w: float) -> bool:
	return running() and not holed((p + q) * 0.5) and gap(global_position, p, q) - w < front and maxf(flat(p - global_position).length(), flat(q - global_position).length()) + w > front - THICK

# ------------------------------------------------------------ как его видят враги
## Через сколько он побежит.
func _left() -> float: return maxf(0.0, wait - age) if front < 0.0 else 0.0
## Уйти от него рывком можно, только если стоишь не вплотную: считаем до середины пути.
func strikes_in() -> float: return INF if front >= radius else _left() + maxf(0.0, radius * 0.5 - maxf(front, 0.0)) / Balance.FIRERING_SPEED
func danger(me: Vector3, vel: Vector3, size: float) -> float:
	var d := flat(me - global_position).length()
	if age < 0.15 or not is_in_group("fields") or d + size < front: return 0.0
	var then := flat(me + vel * (_left() + maxf(0.0, d - size - front) / Balance.FIRERING_SPEED) - global_position).length() - size
	return 5.0 * (1.0 - then / radius) + 2.0 if then < radius + 0.1 else 0.0
