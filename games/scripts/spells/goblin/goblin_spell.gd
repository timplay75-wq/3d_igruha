class_name GoblinSpell
extends Spell
## Заклинание гоблина-шамана на своих: поднимает палку, по земле вокруг него собирается круг, потом круг вспыхивает и достаёт каждого гоблина внутри.
## Любое попадание по шаману без щита срывает его, как и прочие касты. Что именно получают гоблины, решает наследник.

var _circle: ShamanCircle
var _done := false

func colour() -> Color: return Fx.HEAL
func lifts() -> float: return 1.0     ## сколько поднимает палку до вспышки, без поправки на медлительность
func voice() -> void: pass
func touch(_f: Fighter) -> void: pass

func done() -> bool: return _done   ## вспышка уже была: собираться поздно
func walk() -> float: return 0.25

func begin() -> void:
	_done = false
	_circle = ShamanCircle.make(mage, Balance.SHAMAN_CIRCLE, colour(), lifts() / mage.pace(Spells.School.MANA))
	Sfx.play("vortex_cast", mage.global_position, -3.0, 0.8)

func run(_dt: float) -> bool:
	if t >= lifts() and not _done:
		_done = true
		if is_instance_valid(_circle): _circle.go()
		_circle = null
		voice()
		for f in (mage as GoblinShaman).kin(): touch(f)
		mage.spell_cast.emit(id)
	return t >= lifts() + Balance.SHAMAN_AFTER

func stop(_broken: bool) -> void:
	if is_instance_valid(_circle): _circle.drop()
	_circle = null
func reset() -> void: stop(false)

# ------------------------------------------------------------ вид
## Палка идёт вверх и трясётся, свободная рука ладонью к небу. На вспышке бьёт палкой оземь.
func pose(s: float, _mine: bool) -> Dictionary:
	var f := smoothstep(0.0, 0.5, t / lifts())
	var shake := Vector3(sin(t * 31.0), cos(t * 27.0), 0) * 0.014 * f
	if _done: return {pos = Vector3(s * 0.34, 1.02 if s < 0.0 else 1.30, 0.46), dir = Vector3(0, -0.1, 1), palm = Vector3(-s, 0, 0.1), curl = 0.9 if s < 0.0 else 0.1, bend = 0.22, k = 40.0}
	if s < 0.0: return {pos = Vector3(-0.30, lerpf(1.10, 1.78, f), 0.26) + shake, dir = Vector3(0, 0.5, 0.86), palm = Vector3(1, 0, 0.1), curl = 0.9, bend = -0.14 * f, nod = -0.12 * f, k = 18.0}
	return {pos = Vector3(0.52, lerpf(1.0, 1.50, f), 0.20) + shake, dir = Vector3(0.5, 0.8, 0.2), palm = Vector3(-0.2, 0.6, 0.6), pole = Vector3(1, -0.6, -0.2), curl = 0.15, bend = -0.14 * f, nod = -0.12 * f, k = 18.0}
func hands() -> Array: return [colour(), 0.6 + 2.6 * minf(1.0, t / lifts())]
