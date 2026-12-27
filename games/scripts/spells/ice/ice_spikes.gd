extends Spell
## Ледяные клыки: под прицелом расползается иней, и через миг оттуда вырастают шипы. Сами шипы это IceSpikes.

var _done := false

func cost() -> float: return Balance.SPIKES_COST
func walk() -> float: return Balance.SPIKES_MOVE
func turn() -> float: return 14.0
func hands() -> Array: return [IceFx.of(mage), 0.5 + 2.4 * minf(1.0, t / Balance.SPIKES_CAST)]

func begin() -> void: _done = false

func run(_dt: float) -> bool:
	if not _done and t >= Balance.SPIKES_CAST:
		_done = true
		SpikesFx.show(IceSpikes.grow(mage, id, ground(Balance.SPIKES_REACH)))
		mage.spell_cast.emit(id)
	return t >= Balance.SPIKES_CAST + Balance.SPIKES_RECOVER

## Присел, ладони над самой землёй, потом рывком тянет шипы вверх, пальцы как когти.
func pose(s: float, _mine: bool) -> Dictionary:
	if _done: return {pos = Vector3(s * 0.30, 1.52, 0.42), dir = Vector3(-s * 0.1, 1, 0.35), palm = Vector3(-s * 0.4, 0.2, -0.8), pole = Vector3(s, -0.5, 0.0), curl = 0.55, bend = -0.10, nod = -0.05, k = 40.0}
	var f := smoothstep(0.0, 0.8, t / Balance.SPIKES_CAST)
	return {pos = Vector3(s * 0.30, lerpf(1.0, 0.62, f), 0.46), dir = Vector3(-s * 0.1, -0.35, 1), palm = Vector3(0, 1, 0.1), pole = Vector3(s, 0.1, -0.4), curl = 0.45, bend = 0.42 * f, nod = -0.20 * f, sink = 0.16 * f, k = 24.0}

func warm() -> void:
	for i in 2:
		var s := IceSpikes.grow(mage, id, mage.global_position + Vector3(2.0, 0, 0))
		s.set_physics_process(false)
		SpikesFx.show(s)
		s.erupted.emit()
		if i == 0: s.ended.emit(true)
