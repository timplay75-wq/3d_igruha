class_name SpearBrain
extends KnightBrain
## Голова копейщика: держит героя на длине копья, от подошедшего пятится и бьёт щитом. Сильный вместо этого колет серией.

func _spear() -> SpearKnight: return me as SpearKnight

func _pick_next() -> void: _next = Knight.Act.SWING
func _quick() -> Knight.Act: return _next

func _aim() -> Vector3:
	if me.act != Knight.Act.THROW: return super()
	var b := me.blow(me.act)
	return foe.chest() + _flat(foe.velocity) * clampf(minf(b.windup - me.act_time, b.lock) + _off().length() / Arrow.speed_of(b), 0.0, 0.8) * 0.85

func _strike(it: Intent) -> void:
	if _spear().can_throw() and not Combat.wall_between(me, me.chest(), foe.chest()):
		it.throw = true
		squad.strikes(me, Knight.Act.THROW)
		return
	if me.hard_blow() == Knight.Act.FLURRY:
		_next = Knight.Act.FLURRY
		super(it)
		return
	var close: bool = _gap() < float(me.blow(Knight.Act.SWING).get("near", 0.75)) + 0.15
	_next = Knight.Act.BASH if close or not _spear().armed else Knight.Act.SWING
	# вплотную отдыхать некогда
	if close: _rest = minf(_rest, 0.25)
	super(it)

func _can_lunge() -> bool: return _spear().armed and super()

func _goal() -> Array:
	if role != Role.PRESS or mood != Mood.FIGHT or _aside > 0.0 or not _spear().armed: return super()
	var off := -_off()
	var way := off.normalized() if off.length() > 0.05 else Vector3.BACK
	return [Place.now.around(_flat(foe.global_position), way.rotated(Vector3.UP, 0.25 * _side if _rest > 0.25 else 0.0), Balance.SPEAR_STANDS), 0.2]
