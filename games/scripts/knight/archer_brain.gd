class_name ArcherBrain
extends KnightBrain
## Голова лучника. Держится на своём расстоянии, от близкого героя отбегает и стреляет, когда видит его, не заденет своих и сам виден игроку.

const FLEES := 2.2                    ## дольше подряд не бегает: встаёт и стреляет, даже если герой рядом
const BRAVES := 2.5                   ## и столько потом не убегает

var _flee := 0.0
var _calm := 0.0
var _spot := Vector3.ZERO             ## куда отбегает или откуда собрался стрелять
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
			if _flee <= 0.0: _calm = BRAVES; _spot_in = 0.0
		elif near < Balance.ARCHER_NEAR and _calm <= 0.0 and me.act == Knight.Act.NONE: _flee = FLEES; _spot_in = 0.0
	super(it, dt)

func _aim() -> Vector3:
	# бежит спиной к герою, а не пятится
	if _flee > 0.0 and me.act == Knight.Act.NONE and _move.length() > 0.1: return me.chest() + _move * 3.0
	# метит туда, где герой будет, когда стрела долетит: после того как линия побелеет, он уже не доворачивает
	var shot := me.blow(me.act if me.aiming() else _shot())
	var left: float = minf(shot.windup - me.act_time, shot.lock) if me.winding() else shot.lock
	var fog := Steam.on_way(me, me.global_position, foe.global_position)
	return foe.chest() + _off().normalized().cross(Vector3.UP) * fog * 1.4 * sin(me.clock * 2.3) + _flat(foe.velocity) * clampf(left + _off().length() / Arrow.speed_of(shot), 0.0, 0.8) * _lead

func _strike(it: Intent) -> void:
	if squad.opening(): _rest = minf(_rest, 0.15)
	if _rest > 0.0 or _flee > 0.0 or rad_to_deg(me.facing().angle_to(_off())) > 20.0: return
	var a := _shot()
	if _off().length() > Balance.ARROW_RANGE * 0.6 or _hidden() or not _sees() or not _clear(a) or not squad.may_strike(me, a): return
	_loose(it, a)
	squad.strikes(me, a)
	_lead = _rng.randf_range(0.70, 1.05)
	_rest = me.blow(a).time + _rng.randf_range(0.7, 1.5)

## Каким выстрелом ударит в следующий раз.
func _shot() -> Knight.Act: return Knight.Act.SHOT
func _loose(it: Intent, _a: Knight.Act) -> void: it.shot = true

## Его самого игрок не видит, он за краем экрана или под крышей: стрелять оттуда нечестно.
func _hidden() -> bool: return Place.now.hidden(me.global_position) or view.is_valid() and float(view.call(me.global_position)) > 0.0

## Долетит ли стрела: не заслоняет ли камень и не горит ли на пути земля.
func _sees() -> bool:
	return not Combat.wall_between(me, me.chest(), foe.chest()) and Combat.fire_on_way(me, me.global_position, foe.global_position) < Balance.ARROW_BURNS

func _clear(_a: Knight.Act) -> bool: return _free_line(_flat(me.global_position), _flat(me.global_position) + _off() * 1.15)

## Не стоит ли на пути стрелы кто-то из своих.
func _free_line(from: Vector3, to: Vector3) -> bool:
	return not Balance.KNIGHT_HITS_OWN or not Combat.fighters(me).any(func(q: Fighter) -> bool:
		var at := _flat(q.global_position)
		return q != me and q.alive() and not me.against(q) and Geometry3D.get_closest_point_to_segment(at, from, to).distance_to(at) < q.hit_radius() + 0.35)

func _goal() -> Array:
	var off := -_off()
	var at := _flat(foe.global_position)
	var way := off.normalized() if off.length() > 0.05 else Vector3.BACK
	if _flee > 0.0:
		if _spot_in <= 0.0: _spot_in = 0.5; _spot = _away()
		return [_spot, 0.3]
	# из-под крыши выходит за порог
	if Place.now.hidden(me.global_position):
		var edge := Place.now.in_sight(at, _flat(me.global_position))
		return [edge.move_toward(at, 0.8), 0.3]
	if mood == Mood.FIGHT and (_hidden() or not _sees() or not _clear(Knight.Act.SHOT)):
		if _spot_in <= 0.0: _spot_in = 0.7; _spot = _post()
		return [_spot, 0.25]
	# сообща: у каждого своя сторона, чтобы стрелы шли с разных
	if Balance.KNIGHT_TEAM and mood == Mood.FIGHT: return [Place.now.around(at, Vector3(sin(slot), 0, cos(slot)), _far()), 0.7]
	# и на хорошем месте не стоит столбом
	return [Place.now.around(at, way.rotated(Vector3.UP, 0.3 * _side), clampf(off.length(), Balance.ARCHER_FAR - 1.0, Balance.ARCHER_FAR + 1.0)), 0.6]

## Сколько держит до героя: не ближе, чем достают его удары по площади.
func _far() -> float: return clampf(ring, Balance.ARCHER_FAR, Balance.ARCHER_FAR + 2.5) if Balance.KNIGHT_TEAM else Balance.ARCHER_FAR

## Откуда стрелять: на своём расстоянии, героя видно, свои не заслоняют, а его самого видит игрок. Из таких мест ближнее.
func _post() -> Vector3:
	var from := _flat(me.global_position)
	var at := _flat(foe.global_position)
	var best := -INF
	var out := from
	for i in DIRS * 2:
		var dir := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / DIRS)
		var want := _far() * (1.0 if i < DIRS else 0.7)
		var p := Place.now.hold(at + dir * (Combat.free_distance(foe, foe.chest(), dir, want + 0.6) - 0.6), 0.6)
		var far := p.distance_to(at)
		var s := -p.distance_to(from) * 0.45 - absf(_far() - far) * 0.6 - Combat.fire_on_way(me, p, at) * 2.0
		if far < Balance.ARCHER_NEAR: s -= 3.0
		if Balance.KNIGHT_TEAM: s -= dir.angle_to(Vector3(sin(slot), 0, cos(slot))) * 1.6
		if Place.now.hidden(p) or view.is_valid() and float(view.call(p)) > 0.0: s -= 6.0
		if not _free_line(p, at): s -= 2.0
		if FieldSense.bad(me, p, 0.4): s -= 5.0
		if _friendly(p, Vector3.ZERO) > 0.0: s -= 2.0
		for m in squad.mages: if m.alive() and FieldSense.fiery(m): s -= maxf(0.0, 3.5 - p.distance_to(_flat(m.global_position))) * 0.8
		# щель между камнями не годится: на полшага мимо, и героя уже не видно
		var by := dir.cross(Vector3.UP) * 0.3 + Vector3.UP * me.chest().y
		if Combat.wall_between(me, p + by, foe.chest()) or Combat.wall_between(me, p + by - dir.cross(Vector3.UP) * 0.6, foe.chest()): s -= 9.0
		if s > best: best = s; out = p
	return out

## Куда отбежать: подальше от героя и не мимо него.
func _away() -> Vector3:
	var from := _flat(me.global_position)
	var foe_at := _flat(foe.global_position)
	var best := -INF
	var out := from
	for i in DIRS:
		var dir := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / DIRS)
		var p := Place.now.hold(from + dir * maxf(0.0, Place.now.room(me, dir, 7.5) - 0.5), 1.0)
		var pass_ := Geometry3D.get_closest_point_to_segment(foe_at, from, p).distance_to(foe_at)
		var s := p.distance_to(foe_at) + minf(pass_, 3.0) * 1.5 - Combat.fire_on_way(me, from, p) * 3.0 - (0.0 if FieldSense.clear(me, from, dir, minf(from.distance_to(p), 4.0), 0.3) else 3.0)
		if s > best: best = s; out = p
	return out
