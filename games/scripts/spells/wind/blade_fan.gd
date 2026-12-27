extends Spell
## Веер разрезов: пять разрезов разом расходятся веером. Уйти вбок нельзя, но враг получает только от двух, сколько бы их в него ни попало.

var _thrown := false

func cost() -> float: return Balance.BLADE_FAN_COST

func begin() -> void:
	_thrown = false
	WindFx.unfold(mage, mage.visual(), func() -> bool: return mage.casting == self and not _thrown)

func run(_dt: float) -> bool:
	if not _thrown and t >= Balance.BLADE_FAN_WINDUP: _throw()
	return t >= Balance.BLADE_FAN_WINDUP + Balance.BLADE_FAN_RECOVER

## Куда летит каждый: первым средний, чтобы стоящего прямо перед магом резал он, а не крайний.
static func ways(ahead: Vector3) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var step := deg_to_rad(Balance.BLADE_FAN_ANGLE) / (Balance.BLADE_FAN_COUNT - 1)
	for i in Balance.BLADE_FAN_COUNT: out.append(ahead.rotated(Vector3.UP, step * ceilf(i / 2.0) * (1.0 if i % 2 else -1.0)))
	return out

func _throw() -> void:
	_thrown = true
	mage.spell_cast.emit(id)
	var twins := {}
	var all: Array[Projectile] = []
	for dir in ways(mage.facing()):
		var p := Projectile.spawn(mage, Projectile.Kind.BLADE, 0.0, dir)
		p.skill = id
		p.twins = twins
		p.life = Balance.BLADE_FAN_RANGE / Balance.BLADE_SPEED
		all.append(p)
	for p in all:
		# весь веер в счёте одно попадание, сколько бы разрезов ни достало
		p.sliced.connect(func(m: Fighter) -> void: if mage.against(m): for q in all: if is_instance_valid(q): q.skill = "")
	WindFx.fan(mage, all)

## Крайние разрезы сами шириной в полтора метра, поэтому веер шире угла между ними.
func zone() -> Dictionary: return {} if _thrown else {far = Balance.BLADE_FAN_RANGE + Mage.MUZZLE, angle = Balance.BLADE_FAN_ANGLE * 0.5 + 12.0, speed = Balance.BLADE_SPEED, left = Balance.BLADE_FAN_WINDUP - t, cost = cost()}

func warm() -> void:
	var on := Node3D.new()
	Fx._add(on, mage.global_position)
	WindFx.unfold(mage, on, func() -> bool: return true)

# ------------------------------------------------------------ вид
## Руки скрещены на груди, потом распахиваются.
func pose(s: float, _mine: bool) -> Dictionary:
	if _thrown: return {pos = Vector3(s * 0.62, 1.20, 0.30), dir = Vector3(s * 0.9, 0.1, 0.5), palm = Vector3(s * 0.2, -0.5, 0.7), curl = 0.0, bend = 0.12, k = 48.0}
	return {pos = Vector3(-s * 0.17, 1.26 + s * 0.05, 0.30), dir = Vector3(-s * 0.75, 0.6, 0.25), palm = Vector3(0, 0.2, 1), curl = 0.05, bend = -0.08, nod = 0.06, k = 26.0}

func hands() -> Array: return [WindFx.hue(mage), 1.4 if _thrown else 1.0 + 1.8 * t / Balance.BLADE_FAN_WINDUP]
