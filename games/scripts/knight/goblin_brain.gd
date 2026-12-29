class_name GoblinBrain
extends KnightBrain
## Голова гоблина: подбегает зигзагом, бьёт, почти сразу лезет снова. Уворачивается и от слабых снарядов.

const ZIG := 0.7                      ## насколько вбок уводит зигзаг, радианы
const CLOSE := 0.40                  ## столько оставляет между собой и героем

var _zig := 1.0
var _zig_in := 0.0

func _nimble() -> bool: return true
func _pick_next() -> void: _next = Knight.Act.SWING
## Чаще добегает сам, чем прыгает.
func _can_lunge() -> bool: return _rng.randf() < 0.5 and super()
## Дух переводит быстрее рыцаря.
func _after(from: float, to: float) -> void: super(from * 0.6, to * 0.6)

func think(it: Intent, dt: float) -> void:
	_zig_in -= dt
	if _zig_in <= 0.0:
		_zig = -_zig
		_zig_in = _rng.randf_range(0.35, 0.75)
	super(it, dt)

func _goal() -> Array:
	var g := super()
	if role != Role.PRESS or mood != Mood.FIGHT or _aside > 0.0 or _rest > 0.25: return g
	var off := -_off()
	# вблизи уже не петляет и подходит вплотную: дубинка короче меча
	if off.length() < 2.6: return [squad.ahead(0.15), CLOSE + me.hit_radius() + foe.hit_radius()]
	if off.length() > 9.0: return g
	return [Place.now.around(_flat(foe.global_position), off.normalized().rotated(Vector3.UP, ZIG * _zig), off.length() * 0.6), 0.2]
