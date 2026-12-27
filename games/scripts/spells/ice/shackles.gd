extends Spell
## Оковы: копишь ледяное кольцо в руках, отпускаешь, и оно летит. Попало, сомкнулось на ногах:
## враг колдует, но не идёт и не рвётся. Чем дольше копил, тем крепче и дольше держат. Щит их не пускает.

var _charge := 0.0
var _ring: IceShotsFx.Ring
var _said := 0                        ## сколько звеньев уже щёлкнуло

func cost() -> float: return Balance.SHACKLES_COST_START
func price() -> String: return "до %d маны за полные" % roundi(Balance.SHACKLES_COST_FULL)
func grows() -> bool: return true
func walk() -> float: return Balance.SHACKLES_MOVE
func charging() -> float: return _charge

func begin() -> void:
	_charge = 0.0
	_said = 0
	_ring = IceShotsFx.Ring.in_hands(mage)
	Sfx.play("shackles_link", mage.muzzle(), -4.0, 0.7)

func run(dt: float) -> bool:
	if _charge < 1.0:
		var step := minf(dt / Balance.SHACKLES_CHARGE, 1.0 - _charge)
		var need := step * (Balance.SHACKLES_COST_FULL - Balance.SHACKLES_COST_START)
		if mage.mana >= need: mage.mana -= need; _charge += step
		if _charge > 0.999: _charge = 1.0
		_click()
	else: mage.mana = maxf(0.0, mage.mana - Balance.FIREBALL_HOLD * dt)
	if t < Balance.SHACKLES_MIN or held() and (_charge < 1.0 or mage.mana > 0.0): return false
	throw(_charge)
	mage.rest(Balance.FIREBALL_RECOVER)
	return true

## Звенья встают на место одно за другим, каждое щёлкает выше прежнего.
func _click() -> void:
	var now := int(_charge * IceShotsFx.Ring.LINKS)
	if now <= _said: return
	_said = now
	if now < IceShotsFx.Ring.LINKS: Sfx.play("shackles_link", mage.muzzle(), -2.0, 0.8 + 0.09 * now, 0.02)
	else: Sfx.play("shackles_ready", mage.muzzle()); if _ring: _ring.ping()

func throw(c: float) -> void:
	var p := _make(c)
	IceShotsFx.fling(mage, true)
	Sfx.play("shackles", p.global_position, lerpf(-4.0, 0.0, c), lerpf(1.18, 0.95, c))
	mage.spell_cast.emit(id)

func _make(c: float) -> Projectile:
	var speed := lerpf(Balance.SHACKLES_SPEED.x, Balance.SHACKLES_SPEED.y, c)
	var p := Projectile.shard(mage, id, {charge = c, vel = mage.facing() * speed, life = Balance.SHACKLES_RANGE / speed, school = Spells.School.ICE, push = 0.0,
		radius = lerpf(Balance.SHACKLES_RADIUS.x, Balance.SHACKLES_RADIUS.y, c) * mage.size(Spells.School.ICE),
		damage = lerpf(Balance.SHACKLES_DAMAGE.x, Balance.SHACKLES_DAMAGE.y, c),
		chill = lerpf(Balance.SHACKLES_CHILL.x, Balance.SHACKLES_CHILL.y, c),
		bind = lerpf(Balance.SHACKLES_BIND.x, Balance.SHACKLES_BIND.y, c)})
	IceShotsFx.shackles(p)
	return p

func stop(broken: bool) -> void:
	_charge = -1.0
	if _ring == null: return
	if broken: _ring.smash()
	_ring.queue_free()
	_ring = null

func reset() -> void: _charge = -1.0

func warm() -> void:
	var p := _make(1.0)
	p.set_physics_process(false)
	var r := IceShotsFx.Ring.in_hands(mage)
	if r == null: return
	r.build(0.6)
	for i in 12: await mage.get_tree().process_frame
	r.queue_free()

# ---------- вид
func hands() -> Array: return [IceFx.of(mage), 0.5 + 0.7 * maxf(0.0, _charge)]
## Держит кольцо перед собой, как руль: чем оно больше, тем шире руки.
func pose(s: float, _mine: bool) -> Dictionary:
	var c := maxf(0.0, _charge)
	var shake := Vector3(sin(t * 61.0), sin(t * 53.0 + 1.0), sin(t * 47.0 + 2.0)) * 0.010 * c * c
	return {pos = Vector3(s * lerpf(0.20, 0.38, c), lerpf(1.10, 1.20, c), 0.42) + shake, dir = Vector3(-s * 0.35, 0.25, 0.9), palm = Vector3(-s, 0.25, 0.1), pole = Vector3(s, -0.45, -0.3),
		bend = -0.10 * c, nod = 0.10 * c, curl = 0.35, k = 18.0}
func frame(dt: float, mid: Vector3) -> void: if _ring: _ring.hold(mid, maxf(0.0, _charge), dt)
