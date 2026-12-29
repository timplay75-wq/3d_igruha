class_name ThiefBrain
extends KnightBrain
## Голова вора: заходит герою за спину, бьёт два-три раза подряд, отскакивает и ждёт следующего случая.

const KEEPS := 4.5                    ## столько держит до героя между налётами

var _cuts := 0                        ## сколько уже ударил за этот налёт
var _plan := 2
var _leaves := false                  ## налёт кончен, пора прочь
var _sneak := 2.0                     ## столько ещё готов обходить, потом нападёт как стоит

func _thief() -> Thief: return me as Thief

func join(s: Squad) -> void:
	super(s)
	_cuts = 0
	_leaves = false
	_sneak = 2.0

func take(who: Fighter) -> void:
	super(who)
	me.blow_broken.connect(func(_a: Knight.Act) -> void: _leaves = true)

func _nimble() -> bool: return true
func _pick_next() -> void: _next = Knight.Act.SWING
func _can_lunge() -> bool: return false

func think(it: Intent, dt: float) -> void:
	super(it, dt)
	if foe == null or squad == null or not foe.alive() or mood != Mood.FIGHT or errand != Vector3.INF or _now < _wake: return
	if _behind() < 0.0: _sneak -= dt
	if it.hop or me.act != Knight.Act.NONE: return
	var near := _off().length() < 3.5
	if _thief().can_smoke() and near and (_leaves or me.hp < me.hp_max * 0.6):
		it.swing = false
		it.smoke = true
		# в дыму не спешит: отходит, кружит и только потом заходит за спину
		_done(Balance.SMOKE_TIME * _rng.randf_range(0.22, 0.40), 4.0)
		return
	if not _leaves: return
	it.swing = false
	var out := _out()
	if near and me.can_hop() and out != Vector3.ZERO: it.move = Vector2(out.x, out.z); it.hop = true
	_done(_rng.randf_range(0.9, 1.7), 2.0)

## Налёт кончен: столько передохнёт, а потом столько готов обходить.
func _done(rest: float, sneak: float) -> void:
	_leaves = false
	_cuts = 0
	_plan = 2 if _rng.randf() < 0.5 else 3
	_rest = rest
	_sneak = sneak

func _go(it: Intent, a: Knight.Act) -> void:
	super(it, a)
	_rest = 0.0
	_cuts += 1
	if _cuts >= _plan: _leaves = true

## Больше нуля: он у героя за спиной или сбоку.
func _behind() -> float: return _off().normalized().dot(foe.facing()) + 0.35

func _out() -> Vector3:
	var away := -_off().normalized()
	for a: float in [0.5, -0.5, 0.0, 1.1, -1.1]:
		var dir := away.rotated(Vector3.UP, a * _side)
		if Place.now.room(me, dir, Balance.HOP_FAR + 0.4) >= Balance.HOP_FAR + 0.2 and Place.now.over(_flat(me.global_position) + dir * Balance.HOP_FAR, 0.4) <= 0.0 and not FieldSense.bad(me, _flat(me.global_position) + dir * Balance.HOP_FAR, 0.2): return dir
	return Vector3.ZERO

func _goal() -> Array:
	if role != Role.PRESS or mood != Mood.FIGHT or _aside > 0.0: return super()
	var off := -_off()
	var at := _flat(foe.global_position)
	var way := off.normalized() if off.length() > 0.05 else Vector3.BACK
	if _rest > 0.25: return [Place.now.around(at, way.rotated(Vector3.UP, 0.5 * _side), KEEPS), 0.4]
	if _behind() < 0.0 and _sneak > 0.0 and off.length() < 6.5:
		var turn := way.signed_angle_to(-foe.facing(), Vector3.UP)
		return [Place.now.around(at, way.rotated(Vector3.UP, clampf(turn, -1.0, 1.0)), 3.0), 0.15]
	return [squad.ahead(0.15), 0.35 + me.hit_radius() + foe.hit_radius()]
