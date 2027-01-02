class_name OrcBrain
extends KnightBrain
## Голова орка: издалека прыгает или режет воздух, вблизи машет и рубит с шагом, прилипшего к нему отпихивает.

var _cuts_in := 0.0                   ## когда снова сможет резать воздух
var _shove_in := 0.0                  ## и отпихнуть

func join(s: Squad) -> void:
	super(s)
	_cuts_in = _rng.randf_range(1.0, 3.0)
	_shove_in = _rng.randf_range(0.0, 2.0)

func think(it: Intent, dt: float) -> void:
	_cuts_in -= dt
	_shove_in -= dt
	super(it, dt)

func _pick_next() -> void:
	super()
	if _rng.randf() < Balance.ORC_FLURRIES: _next = Knight.Act.FLURRY

func _strike(it: Intent) -> void:
	if not is_instance_valid(_hack):
		# отпихивает и тогда, когда переводит дух: стоять к нему вплотную нельзя
		if _shove_in <= 0.0 and _gap() < 0.55 + me.hit_radius() and me.reaches(foe, Knight.Act.BASH, 0.1) and _clear(Knight.Act.BASH) and squad.may_strike(me, Knight.Act.BASH):
			_shove_in = Balance.ORC_SHOVE_EVERY * _rng.randf_range(0.8, 1.5)
			_go(it, Knight.Act.BASH)
			return
		if _can_carve(): _go(it, Knight.Act.CUTS); return
	super(it)

func _can_carve() -> bool:
	if Balance.ORC_CUTS_EVERY <= 0.0 or _cuts_in > 0.0 or _rest > 0.0 or role == Role.GUARD: return false
	var gap := _gap()
	if gap < Balance.ORC_CUTS_FROM.x or gap > Balance.ORC_CUTS_FROM.y or view.is_valid() and float(view.call(me.global_position)) > 0.0: return false
	if rad_to_deg(me.facing().angle_to(_off())) > 25.0 or Combat.wall_between(me, me.chest(), foe.chest()): return false
	for q in Combat.fighters(me):
		if q == me or not q.alive() or me.against(q): continue
		if Geometry3D.get_closest_point_to_segment(q.global_position, me.global_position, foe.global_position).distance_to(q.global_position) < 1.2: return false
	return squad.may_strike(me, Knight.Act.CUTS)

func _go(it: Intent, a: Knight.Act) -> void:
	super(it, a)
	it.cuts = a == Knight.Act.CUTS
	if a == Knight.Act.CUTS: _cuts_in = Balance.ORC_CUTS_EVERY * _rng.randf_range(0.8, 1.4) + me.blow(a).time
	elif a == Knight.Act.FLURRY: _rest += (me.blow(a).cuts - 1) * (me.blow(a).gap + me.blow(a).lasts)

## На своих не прыгает: удар при приземлении задел бы всех вокруг героя.
func _can_lunge() -> bool:
	var at := _flat(foe.global_position)
	for q in Combat.fighters(me):
		if q != me and q.alive() and not me.against(q) and _flat(q.global_position).distance_to(at) < float(me.blow(Knight.Act.LUNGE).reach): return false
	return super()
