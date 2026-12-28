extends Spell
## Сосулька: быстрый прямой снаряд изо льда. Держишь клавишу, и летят одна за другой.
## К врагу не доворачивает, зато холодит: четыре подряд замораживают. При двойном льде она крупная и ломает щит.

var _grown: Node3D                    ## растёт между пальцами

func cost() -> float: return Balance.ICICLE_COST
func ready() -> bool: return mage.clock >= mage._bolt_ready    # все быстрые броски идут в одном темпе
func walk() -> float: return Balance.BOLT_MOVE

func begin() -> void: _grown = IceShotsFx.held_spike(mage)

func run(_dt: float) -> bool:
	if t < Balance.ICICLE_WINDUP: return false
	mage._bolt_ready = mage.clock + Balance.ICICLE_TIME - Balance.ICICLE_WINDUP
	throw()
	return true

func throw() -> void:
	var p := _make()
	IceShotsFx.fling(mage)
	Sfx.play("icicle", p.global_position)
	mage.spell_cast.emit(id)

func _make() -> Projectile:
	var deep := Balance.ICICLE_DEEP if mage.deep() else 1.0
	var p := Projectile.shard(mage, id, {heavy = mage.deep(), vel = mage.facing() * Balance.ICICLE_SPEED, radius = Balance.ICICLE_RADIUS * mage.size(Spells.School.ICE) * deep,
		life = Balance.ICICLE_RANGE / Balance.ICICLE_SPEED, force = Balance.ICICLE_MIGHT * deep, damage = Balance.ICICLE_DAMAGE, chill = Balance.ICICLE_CHILL, school = Spells.School.ICE, push = 1.6, trace = Balance.ICICLE_TRACE * deep, trace_slows = mage.deep()})
	IceShotsFx.icicle(p)
	return p

func stop(broken: bool) -> void:
	if _grown == null: return
	if broken: IceFx.shards(_grown.global_position, mage.facing(), IceFx.of(mage), 6, 3.0, 70.0, 0.2, 0.4)
	_grown.queue_free()
	_grown = null

func warm() -> void:
	var p := _make()
	p.set_physics_process(false)
	IceShotsFx.icicle_broke(p, p.global_position, Vector3.UP, false)
	FrostBody.warm_up(mage)

# ---------- вид
func hands() -> Array: return [IceFx.of(mage), 1.3]
## Заносит сосульку за плечо, как дротик. Бросок рукой показывает сам маг.
func pose(s: float, mine: bool) -> Dictionary:
	if not mine: return {}
	return {pos = Vector3(s * 0.30, 1.42, -0.02), dir = Vector3(-s * 0.1, 0.35, 0.9), palm = Vector3(-s * 0.8, 0.0, 0.5), curl = 0.45, twist = -s * 0.42, k = 42.0}
func frame(_dt: float, _mid: Vector3) -> void: IceShotsFx.hold_spike(_grown, mage, t / Balance.ICICLE_WINDUP)
