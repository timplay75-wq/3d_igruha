extends Spell
## Стена огня: под прицелом поперёк пути ложится метка-полоса, вспыхивает от середины к краям и горит стеной.
## Мана-снаряды и сосульки в ней сгорают, фаерболы пролетают, ветер загорается. Холод её гасит, порыв гонит с неё волну.

var _laid := false

func cost() -> float: return Balance.FIREWALL_COST
func walk() -> float: return Balance.FIREWALL_MOVE
func begin() -> void:
	_laid = false
	Sfx.play("fire_wall_cast", mage.chest())

func run(_dt: float) -> bool:
	if t < Balance.FIREWALL_CAST: return false
	if not _laid:
		_laid = true
		mage.spell_cast.emit(id)
		_lay(ground(Balance.FIREWALL_REACH))
	return t >= Balance.FIREWALL_CAST + Balance.FIREWALL_RECOVER

func _lay(at: Vector3) -> void:
	var to := Field.flat(at - mage.global_position)
	var way := to.normalized() if to.length() > 0.1 else mage.facing()
	at = _before_stone(at, way)
	var across := way.cross(Vector3.UP)
	var far := Balance.FIREWALL_LONG * 0.5 * mage.size(Spells.School.FIRE)
	var z := Burning.new()
	z.a = _end(at, -across, far)
	z.b = _end(at, across, far)
	z.wide = Balance.FIREWALL_HALF * mage.size(Spells.School.FIRE)
	z.wait = Balance.FIREWALL_DELAY
	z.spread = Balance.FIREWALL_SPREAD
	z.flare = Balance.FIREWALL_DAMAGE
	z.burn = Balance.FIREWALL_BURN * mage.lasts(Spells.School.FIRE)
	z.dps = Balance.FIREWALL_DPS
	z.solid = true
	z.place(mage, id, at)
	FireFx.wall(z)
	FireFx.hear(z, "fire_wall", "fire_wall_loop")
	Sfx.play("pillar_warn", at, 0.0, 1.0, 0.0)

## Прицел попал внутрь колонны: стена встаёт перед ней.
func _before_stone(at: Vector3, way: Vector3) -> Vector3:
	var q := PhysicsPointQueryParameters3D.new()
	q.position = at + Vector3.UP * 0.5
	q.collision_mask = Combat.LAYER_WORLD
	if mage.get_world_3d().direct_space_state.intersect_point(q, 1).is_empty(): return at
	var free := Combat.free_distance(mage, mage.global_position + Vector3.UP * 0.5, way, Balance.FIREWALL_REACH)
	return Field.flat(mage.global_position) + way * maxf(0.0, free - Balance.FIREWALL_HALF - 0.05)

## Докуда полоса доходит в эту сторону: до колонны или до края арены.
func _end(at: Vector3, dir: Vector3, far: float) -> Vector3:
	var out := at.dot(dir)
	far = minf(far, -out + sqrt(maxf(0.0, out * out + Combat.ARENA_RADIUS * Combat.ARENA_RADIUS - at.length_squared())))
	return at + dir * Combat.free_distance(mage, at + Vector3.UP * 0.5, dir, far)

# ------------------------------------------------------------ вид
## Сгребает огонь к животу, потом разводит руки в стороны: туда же побежит и пламя.
func pose(s: float, _mine: bool) -> Dictionary:
	var f := clampf(t / Balance.FIREWALL_CAST, 0.0, 1.0)
	if _laid: return {pos = Vector3(s * 0.62, 1.16, 0.34), dir = Vector3(s * 0.75, 0.25, 0.6), palm = Vector3(-s * 0.2, 0.9, 0.3), curl = 0.0, bend = 0.10, k = 40.0}
	return {pos = Vector3(s * lerpf(0.30, 0.10, f), lerpf(0.92, 1.06, f), lerpf(0.26, 0.36, f)), dir = Vector3(-s * 0.55, 0.1, 0.8),
		palm = Vector3(-s * 0.3, 1, 0.1), curl = 0.3, bend = 0.26 * f, nod = -0.12, k = 20.0}
func hands() -> Array: return [Fx.FIRE, 1.4 if _laid else 0.6 + 1.8 * t / Balance.FIREWALL_CAST]
func frame(_dt: float, _mid: Vector3) -> void: FireFx.palms(mage, not _laid)

func warm() -> void:
	var z := Burning.new()
	z.a = mage.global_position - Vector3(2, 0, 0)
	z.b = mage.global_position + Vector3(2, 0, 0)
	z.age = 0.3
	z.burn = 9.0
	z.place(mage, id, mage.global_position)
	z.set_physics_process(false)
	FireFx.wall(z)
	z.flared.emit()
	z.fanned.emit(Vector3.FORWARD)
	z.scorched.emit(mage)
	z.hissed.emit(1.0)
