extends Spell
## Мороз по земле: ладонь бьёт в камень, и вперёд бежит наледь. Сама наледь это FrostStrip.

var _done := false

func cost() -> float: return Balance.FROST_COST
func walk() -> float: return Balance.FROST_MOVE
func hands() -> Array: return [IceFx.of(mage), 0.5 + 2.8 * minf(1.0, t / Balance.FROST_CAST)]

func begin() -> void:
	_done = false
	Sfx.play("frost_cast", mage.chest())

func run(_dt: float) -> bool:
	if not _done and t >= Balance.FROST_CAST:
		_done = true
		IceGroundFx.frost(FrostStrip.run(mage, id))
		mage.spell_cast.emit(id)
	return t >= Balance.FROST_CAST + Balance.FROST_RECOVER

## Рука взлетает и с размаху бьёт ладонью в землю, вторая отведена назад для равновесия.
func pose(s: float, mine: bool) -> Dictionary:
	var down := t >= Balance.FROST_CAST - 0.10
	if not mine: return {pos = Vector3(s * 0.42, 1.10, -0.10 if down else 0.18), dir = Vector3(s * 0.4, 0.1, -0.6 if down else 0.6), curl = 0.3, k = 26.0}
	if down: return {pos = Vector3(s * 0.05, 0.36, 0.62), dir = Vector3(0, -0.55, 0.8), palm = Vector3(0, -1, -0.3), pole = Vector3(s, 0.2, -0.3), curl = 0.0, bend = 0.85, nod = -0.40, twist = -s * 0.15, k = 46.0}
	return {pos = Vector3(s * 0.20, 1.82, 0.10), dir = Vector3(0, 1, -0.2), palm = Vector3(0, 0, 1), curl = 0.05, bend = -0.14, k = 26.0}

func zone() -> Dictionary: return {} if _done else {far = Balance.FROST_LONG, wide = Balance.FROST_WIDE * 0.5, narrow = Balance.FROST_NARROW * 0.5, speed = Balance.FROST_SPEED, left = Balance.FROST_CAST - t, cost = cost()}

func warm() -> void: IceGroundFx.warm_frost(mage); IceGroundFx.warm_wind(mage)      # наледь морозит и ветер
