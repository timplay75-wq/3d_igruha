extends Spell
## Метеор: маг поднимает руки, над ладонями разгорается точка и уходит в небо, а на землю под прицелом ложится метка.
## Сбить его можно, только пока он колдует. Потом остаётся уходить с метки: щит не спасёт, а вот камень прикроет.

var _star: FireFx.Star
var _sent := false

func cost() -> float: return Balance.METEOR_COST
func walk() -> float: return Balance.METEOR_MOVE
func charging() -> float: return -1.0 if _sent else clampf(t / Balance.METEOR_CAST, 0.0, 1.0)

func begin() -> void:
	_sent = false
	_star = FireFx.star(mage)
	FireFx.voice(_star, "meteor_cast")

func run(_dt: float) -> bool:
	if t < Balance.METEOR_CAST: return false
	if not _sent:
		_sent = true
		mage.spell_cast.emit(id)
		var z := MeteorFall.call_down(mage, id, ground(Balance.METEOR_REACH))
		_star.leave(z.from)
		_star = null
		FireFx.meteor(z)
		FireFx.voice(z, "meteor_fall", 0.0, 0.85 / z.fall)
		z.landed.connect(func() -> void: Sfx.play("meteor_boom", z.global_position, 2.0))
	return t >= Balance.METEOR_CAST + Balance.METEOR_RECOVER

func stop(_broken: bool) -> void:
	if is_instance_valid(_star): _star.scatter()
	_star = null
func reset() -> void: stop(false)

# ------------------------------------------------------------ вид
## Руки поднимаются над головой, запрокинув ладони, и в конце тянут глыбу на себя.
func pose(s: float, _mine: bool) -> Dictionary:
	if _sent: return {pos = Vector3(s * 0.24, 1.12, 0.52), dir = Vector3(s * 0.1, 0.0, 1), palm = Vector3(0, -1, 0.2), curl = 0.1, bend = 0.30, nod = 0.10, k = 40.0}
	var f := smoothstep(0.0, 0.45, t / Balance.METEOR_CAST)
	var shake := Vector3(sin(t * 57.0 + s), sin(t * 49.0), sin(t * 63.0 + s * 2.0)) * 0.010 * t / Balance.METEOR_CAST
	return {pos = Vector3(s * lerpf(0.34, 0.22, f), lerpf(1.10, 1.88, f), lerpf(0.30, 0.14, f)) + shake, dir = Vector3(-s * 0.15, 1, -0.10), palm = Vector3(-s * 0.55, 0.75, 0.2),
		pole = Vector3(s, -0.2, 0.1), curl = 0.12, bend = -0.18 * f, nod = -0.30 * f, k = 15.0}
func hands() -> Array: return [Fx.FIRE, 1.0 if _sent else 0.5 + 2.2 * t / Balance.METEOR_CAST]
func frame(_dt: float, mid: Vector3) -> void:
	FireFx.palms(mage, not _sent)
	if is_instance_valid(_star): _star.grow(mid + Vector3.UP * 0.42, clampf(t / Balance.METEOR_CAST, 0.0, 1.0))

func warm() -> void:
	var z := MeteorFall.call_down(mage, id, mage.global_position)
	FireFx.star(mage).leave(z.from)
	z.set_physics_process(false)
	z.age = 0.6
	FireFx.meteor(z)
	z.landed.emit()
