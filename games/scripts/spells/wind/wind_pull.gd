extends Spell
## Рывок на себя: порыв наоборот. Всех впереди рвёт к магу почти вплотную, слабый каст при этом сбит, а летящее навстречу вязнет и уходит вбок.
## Ветер берёт стихию из режима. Нужен, чтобы затащить врага в огонь, на наледь или под огненное кольцо.

var _done := false
var _caught: Array[Node] = []         ## что уже подхватил

func cost() -> float: return Balance.PULL_COST
func walk() -> float: return Balance.PULL_MOVE
func zone() -> Dictionary: return {far = Balance.PULL_RANGE, angle = Balance.PULL_ANGLE, left = Balance.PULL_WINDUP - t, cost = Balance.PULL_COST} if not _done else {}
func hands() -> Array: return [WindFx.hue(mage), 2.6 if _done else 1.0 + 1.6 * t / Balance.PULL_WINDUP]

func begin() -> void:
	_done = false
	_caught.clear()

func run(_dt: float) -> bool:
	if not _done and t >= Balance.PULL_WINDUP: _done = true; _yank()
	elif _done and t < Balance.PULL_WINDUP + Balance.PULL_LASTS: _catch()
	return t >= Balance.PULL_TIME

func _yank() -> void:
	var with := mage.gale(true)
	var here := mage.global_position
	var far := here + mage.facing() * Balance.PULL_RANGE
	mage.spell_cast.emit(id)
	PullFx.yank(mage)
	Sfx.play("wind_pull", mage.muzzle())
	_catch()
	for q in Combat.fields(mage): if q.covers(here, far, 0.8): q.blow(-mage.facing(), mage)
	if with > 0: Combat.heat(mage, here + mage.facing(), far, 0.8, Balance.GUST_GIVES, mage)
	elif with < 0: Combat.cool(mage, here + mage.facing(), far, 0.8, Balance.GUST_GIVES, mage)
	var counted := false
	for m in Combat.fighters(mage):
		if m == mage or not m.alive() or not mage._in_cone(m.global_position, m.hit_radius(), Balance.PULL_RANGE, Balance.PULL_ANGLE): continue
		var to := Field.flat(here - m.global_position)
		var h := hit(Hit.Kind.GUST, Balance.PULL_DAMAGE + (Balance.PULL_FIRE if with > 0 else 0.0), m, here)
		# толчок гаснет в e раз за седьмую долю секунды: с такой скоростью он как раз доедет до мага и встанет перед ним
		h.push = to.normalized() * maxf(0.0, to.length() - Balance.PULL_STOPS) * 7.0 * Balance.PULL_FORCE
		h.stagger = Balance.PULL_STUN
		h.burns = with > 0
		h.chill = Balance.PULL_CHILL if with < 0 else 0.0
		h.again = counted
		if mage.against(m): counted = true
		PullFx.grab(mage, m)
		m.take_hit(h)

## Чужие снаряды вязнут и уходят в сторону, вихрь ползёт к магу.
func _catch() -> void:
	for q in mage.get_tree().get_nodes_in_group("projectiles"):
		var p := q as Projectile
		if p.dead or p.source == mage or _caught.has(p) or not mage._in_cone(p.global_position, p.radius + 0.3, Balance.PULL_RANGE, Balance.PULL_ANGLE): continue
		_caught.append(p)
		var side := 1.0 if Field.flat(p.global_position - mage.global_position).cross(p.vel).y >= 0.0 else -1.0
		p.vel *= Balance.PULL_SLOWS
		p.veer(side * randf_range(Balance.PULL_VEERS.x, Balance.PULL_VEERS.y))
	for v in Combat.vortexes(mage):
		if _caught.has(v) or not mage._in_cone(v.global_position, v.radius(), Balance.PULL_RANGE, Balance.PULL_ANGLE): continue
		_caught.append(v)
		v.vel = -mage.facing() * maxf(v.vel.length(), Balance.VORTEX_SPEED * 1.5)

func warm() -> void:
	PullFx.yank(mage)
	PullFx.grab(mage, mage)

# ---------- вид
## Обе руки выброшены вперёд, пальцы хватают воздух, потом рывком к бёдрам, а корпус откидывается.
func pose(s: float, _mine: bool) -> Dictionary:
	if not _done: return {pos = Vector3(s * 0.20, 1.24, 0.58), dir = Vector3(s * 0.15, 0.25, 1), palm = Vector3(-s * 0.3, -0.8, 0.4), pole = Vector3(s, -0.5, -0.3), curl = 0.0, bend = 0.26, k = 44.0}
	var back := 1.0 - smoothstep(0.6, 1.0, t / Balance.PULL_TIME)
	return {pos = Vector3(s * 0.34, 1.06, lerpf(0.20, -0.12, back)), dir = Vector3(-s * 0.1, 0.35, 0.9), palm = Vector3(-s * 0.6, 0.7, 0.0), pole = Vector3(s * 0.7, -0.3, -1.0), curl = 0.85, bend = -0.24 * back, sink = 0.08 * back, k = 46.0}
