extends Spell
## Огненное кольцо: маг приседает, огонь со всех сторон стягивается к нему, и во все стороны бежит вал пламени.
## Ответ тем, кто обступил: сбивает их удары, поджигает и отталкивает. Щит его держит, камень прикрывает.

var _wave: RingWave

func cost() -> float: return Balance.FIRERING_COST
func walk() -> float: return 0.0 if _wave else 0.6

func begin() -> void:
	_wave = RingWave.new()
	_wave.radius = Balance.FIRERING_RADIUS * mage.size(Spells.School.FIRE)
	_wave.wait = Balance.FIRERING_CAST / mage.pace(Spells.School.FIRE)
	_wave.place(mage, id, Field.flat(mage.global_position))
	FireFx.fire_ring(_wave)
	FireFx.voice(_wave, "fire_ring_cast")

func run(_dt: float) -> bool:
	if t < Balance.FIRERING_CAST:
		_wave.global_position = Field.flat(mage.global_position)
		return false
	if _wave:
		mage.spell_cast.emit(id)
		_wave.go()
		_wave = null
		Sfx.play("fire_ring", mage.global_position, 1.0)
	return t >= Balance.FIRERING_CAST + Balance.FIRERING_RECOVER

func stop(_broken: bool) -> void:
	if is_instance_valid(_wave): _wave.drop()
	_wave = null
func reset() -> void: stop(false)

# ------------------------------------------------------------ вид
## Приседает и сгребает огонь к коленям, потом распрямляется и распахивает руки.
func pose(s: float, _mine: bool) -> Dictionary:
	if t >= Balance.FIRERING_CAST: return {pos = Vector3(s * 0.62, 1.34, 0.04), dir = Vector3(s * 0.9, 0.45, 0.05), palm = Vector3(s * 0.15, -0.2, 1), pole = Vector3(s * 0.2, -1, -0.3), curl = 0.0, bend = -0.16, nod = -0.14, k = 46.0}
	var f := smoothstep(0.0, 0.7, t / Balance.FIRERING_CAST)
	return {pos = Vector3(s * lerpf(0.40, 0.13, f), lerpf(0.95, 0.58, f), lerpf(0.34, 0.42, f)), dir = Vector3(-s * 0.35, -0.35, 0.8), palm = Vector3(-s * 0.6, 0.75, 0.1),
		pole = Vector3(s, -0.2, -0.2), curl = 0.30, bend = 0.50 * f, nod = -0.10 * f, sink = 0.36 * f, k = 26.0}
func hands() -> Array: return [Fx.FIRE, 0.5 + 2.4 * minf(1.0, t / Balance.FIRERING_CAST)]
func frame(_dt: float, _mid: Vector3) -> void: FireFx.palms(mage, _wave != null)

func warm() -> void:
	var z := RingWave.new()
	z.radius = Balance.FIRERING_RADIUS
	z.place(mage, id, mage.global_position)
	z.set_physics_process(false)
	FireFx.fire_ring(z)
	z.go()
	z.front = 2.0
	z.caught.emit(mage)
