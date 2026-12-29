class_name HobgoblinBrain
extends KnightBrain
## Голова хобгоблина: вблизи то машет, то бьёт сверху, то раскручивается. Крутясь, идёт за героем.

var _spin_in := 0.0                   ## когда снова пойдёт на героя, раскрутившись заранее

func join(s: Squad) -> void:
	super(s)
	_spin_in = _rng.randf_range(0.5, Balance.HOB_SPIN_EVERY)

func think(it: Intent, dt: float) -> void:
	_spin_in -= dt
	super(it, dt)

func _pick_next() -> void:
	super()
	if _rng.randf() < Balance.HOB_SPINS: _next = Knight.Act.SPIN

func _strike(it: Intent) -> void:
	# раскрутка заденет всех вокруг: рядом со своими бьёт обычным взмахом
	if _next == Knight.Act.SPIN and not _clear(Knight.Act.SPIN): _next = Knight.Act.SWING
	if _spin_in <= 0.0 and Balance.HOB_SPINS > 0.0 and role == Role.PRESS and _rest <= 0.0 and not is_instance_valid(_hack) and _gap() > 1.4 and _gap() < Balance.HOB_SPIN_FROM and _clear(Knight.Act.SPIN) and not Combat.wall_between(me, me.chest(), foe.chest()) and squad.may_strike(me, Knight.Act.SPIN):
		_go(it, Knight.Act.SPIN)
		return
	super(it)

func _go(it: Intent, a: Knight.Act) -> void:
	super(it, a)
	if a == Knight.Act.SPIN:
		_spin_in = Balance.HOB_SPIN_EVERY * _rng.randf_range(0.7, 1.3) * 0.28 / maxf(Balance.HOB_SPINS, 0.01)
		_rest = me.blow(a).time + _rng.randf_range(0.3, 0.7)

func _goal() -> Array:
	if me.sweeping(): return [squad.ahead(0.2), 0.5 + me.hit_radius() + foe.hit_radius()]
	return super()
