extends Spell
## Ледяная стена: встаёт под прицелом поперёк взгляда. Сама стена это IceWall.

var _done := false
var _mark: Node3D                     ## где она сейчас вырастет

func cost() -> float: return Balance.WALL_COST
func walk() -> float: return Balance.WALL_MOVE
func hands() -> Array: return [IceFx.of(mage), 0.6 + 2.4 * minf(1.0, t / Balance.WALL_CAST)]

func begin() -> void:
	_done = false
	_mark = IceGroundFx.wall_mark(mage)
	Sfx.play("ice_wall_cast", mage.chest())

func run(_dt: float) -> bool:
	if not _done:
		if t < Balance.WALL_CAST:
			IceGroundFx.lay_mark(_mark, IceWall.fit(mage, mage.intent.ground), t / Balance.WALL_CAST)
			return false
		_done = true
		var w := IceWall.raise(mage, id, mage.intent.ground)
		IceGroundFx.wall(w)
		if mage.deep(): IceTrace.skirt(w)                    # двойной лёд: вокруг стены слабая наледь
		mage.spell_cast.emit(id)
		_wipe()
	return t >= Balance.WALL_CAST + Balance.WALL_RECOVER

func stop(_broken: bool) -> void: _wipe()
func reset() -> void: _wipe()

func _wipe() -> void:
	if is_instance_valid(_mark): _mark.queue_free()
	_mark = null

## Черпает снизу обеими руками, потом рывком разводит их вверх, как занавес.
func pose(s: float, _mine: bool) -> Dictionary:
	if _done: return {pos = Vector3(s * 0.50, 1.66, 0.30), dir = Vector3(s * 0.45, 1, 0.15), palm = Vector3(-s * 0.2, 0, 1), pole = Vector3(s, -0.4, -0.2), curl = 0.0, bend = -0.14, nod = -0.08, k = 34.0}
	var f := minf(1.0, t / Balance.WALL_CAST)
	return {pos = Vector3(s * lerpf(0.26, 0.13, f), lerpf(0.98, 0.76, f), 0.40), dir = Vector3(-s * 0.2, -0.7, 0.7), palm = Vector3(-s * 0.3, 0.6, 0.6), curl = 0.45, bend = 0.34 * f, nod = -0.18 * f, k = 20.0}

func warm() -> void: IceGroundFx.warm_wall(mage)
