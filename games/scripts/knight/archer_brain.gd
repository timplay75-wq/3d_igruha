class_name ArcherBrain
extends KnightBrain
## Голова лучника. Держится на своём расстоянии, от близкого героя отбегает и стреляет, когда видит его, не заденет своих и сам виден игроку.

const FLEES := 2.2                    ## дольше подряд не бегает: встаёт и стреляет, даже если герой рядом
const BRAVES := 2.5                   ## и столько потом не убегает

var _flee := 0.0
var _calm := 0.0
var _spot := Vector3.ZERO             ## куда отбегает
var _spot_in := 0.0
var _lead := 0.8                      ## насколько верно угадал, куда бежит герой

func join(s: Squad) -> void:
	super(s)
	_flee = 0.0
	_calm = 0.0
	_rest = _rng.randf_range(0.5, 1.8)

func think(it: Intent, dt: float) -> void:
	_calm -= dt
	_spot_in -= dt
	if foe and squad and mood == Mood.FIGHT:
		var near := _off().length()
		if _flee > 0.0:
			_flee = 0.0 if near > Balance.ARCHER_FAR - 0.5 else _flee - dt
			if _flee <= 0.0: _calm = BRAVES
		elif near < Balance.ARCHER_NEAR and _calm <= 0.0 and me.act == Knight.Act.NONE: _flee = FLEES; _spot_in = 0.0
	super(it, dt)

func _aim() -> Vector3:
	# бежит спиной к герою, а не пятится
	if _flee > 0.0 and me.act == Knight.Act.NONE and _move.length() > 0.1: return me.chest() + _move * 3.0
	# метит туда, где герой будет, когда стрела долетит: после того как линия побелеет, он уже не доворачивает
	var shot := me.blow(Knight.Act.SHOT)
	var left: float = minf(shot.windup - me.act_time, shot.lock) if me.winding() else shot.lock
	return foe.chest() + _flat(foe.velocity) * clampf(left + _off().length() / Balance.ARROW_SPEED, 0.0, 0.8) * _lead

func _strike(it: Intent) -> void:
	if _rest > 0.0 or _flee > 0.0 or rad_to_deg(me.facing().angle_to(_off())) > 20.0: return
	if _off().length() > Balance.ARROW_RANGE * 0.6 or _hidden() or not _sees() or not _clear(Knight.Act.SHOT) or not squad.may_strike(me, Knight.Act.SHOT): return
	it.shot = true
	squad.strikes(me, Knight.Act.SHOT)
	_lead = _rng.randf_range(0.70, 1.05)
	_rest = me.blow(Knight.Act.SHOT).time + _rng.randf_range(0.7, 1.5)

## Его самого не видно на экране игрока: стрелять оттуда нечестно.
func _hidden() -> bool: return view.is_valid() and float(view.call(me.global_position)) > 0.0

## Долетит ли стрела: не заслоняет ли камень и не горит ли на пути земля.
func _sees() -> bool:
	return not Combat.wall_between(me, me.chest(), foe.chest()) and Combat.fire_on_way(me, me.global_position, foe.global_position) < Balance.ARROW_BURNS

func _clear(_a: Knight.Act) -> bool:
	if not Balance.KNIGHT_HITS_OWN: return true
	var from := _flat(me.global_position)
	var to := from + _off() * 1.15
	return not Combat.fighters(me).any(func(q: Fighter) -> bool:
		var at := _flat(q.global_position)
		return q != me and q.alive() and not me.against(q) and Geometry3D.get_closest_point_to_segment(at, from, to).distance_to(at) < q.hit_radius() + 0.35)

func _goal() -> Array:
	var off := -_off()
	var at := _flat(foe.global_position)
	var way := off.normalized() if off.length() > 0.05 else Vector3.BACK
	if _flee > 0.0:
		if _spot_in <= 0.0: _spot_in = 0.5; _spot = _away()
		return [_spot, 0.3]
	var far := clampf(off.length(), Balance.ARCHER_FAR - 1.0, Balance.ARCHER_FAR + 1.0)
	# сверху экрана видно дальше, чем снизу: оттуда и стреляет
	if _hidden(): return [_inside(at + (way + Vector3.FORWARD * 0.7).normalized() * (Balance.ARCHER_FAR - 1.5)), 0.4]
	if mood == Mood.FIGHT and (not _sees() or not _clear(Knight.Act.SHOT)): return [_inside(at + way.rotated(Vector3.UP, 0.7 * _side) * far), 0.3]
	# и на хорошем месте не стоит столбом
	return [_inside(at + way.rotated(Vector3.UP, 0.3 * _side) * far), 0.6]

## Куда отбежать: подальше от героя и не мимо него.
func _away() -> Vector3:
	var from := _flat(me.global_position)
	var foe_at := _flat(foe.global_position)
	var best := -INF
	var out := from
	for i in DIRS:
		var p := _inside(from + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / DIRS) * 7.0)
		var pass_ := Geometry3D.get_closest_point_to_segment(foe_at, from, p).distance_to(foe_at)
		var s := p.distance_to(foe_at) + minf(pass_, 3.0) * 1.5 - Combat.fire_on_way(me, from, p) * 3.0
		if s > best: best = s; out = p
	return out
