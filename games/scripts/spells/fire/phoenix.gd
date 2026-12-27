extends Spell
## Жар феникса: за спиной раскрываются огненные крылья, и маг проносится вперёд прямо сквозь врагов.
## Кого пронзил, тот горит, а за спиной остаётся горящий след. Заряды рывка целы, но и неуязвимости в полёте нет.
## Камень останавливает, ледяную стену он прожигает. С примёрзшими ногами не взлететь.

var _bird: FireFx.Bird
var _trail: Burning
var _way := Vector3.ZERO
var _from := Vector3.ZERO              ## откуда взлетел
var _was := Vector3.ZERO               ## где был тик назад
var _flying := false
var _landed := -1.0                    ## в какой миг каста приземлился
var _met := {}                         ## кого и что уже задел

func cost() -> float: return Balance.PHOENIX_COST
func ready() -> bool: return mage.bound_left <= 0.0 and (not Balance.PHOENIX_DASH or mage.dash_charges >= 1.0)
func walk() -> float: return 0.0 if _flying else 0.5
func turn() -> float: return 0.0 if _flying else 26.0
func carries() -> bool: return _flying
func carry() -> Vector3: return _way * mage.pace(Spells.School.FIRE) * Balance.PHOENIX_FAR / Balance.PHOENIX_TIME * lerpf(1.35, 0.65, clampf((t - Balance.PHOENIX_CAST) / Balance.PHOENIX_TIME, 0.0, 1.0))

func begin() -> void:
	_landed = -1.0
	_met.clear()
	_bird = FireFx.bird(mage)
	Sfx.play("phoenix_cast", mage.chest())

func run(_dt: float) -> bool:
	if t < Balance.PHOENIX_CAST: return false
	if _landed >= 0.0: return t >= _landed + Balance.PHOENIX_RECOVER
	if not _flying:
		if not ready(): return true                                     # ноги примёрзли уже во время замаха
		_launch()
		return false
	_pierce()
	var stone := _stone()
	if stone or t >= Balance.PHOENIX_CAST + Balance.PHOENIX_TIME: _land(stone)
	return false

func _launch() -> void:
	mage.spell_cast.emit(id)
	_flying = true
	_way = mage.facing()
	_from = Field.flat(mage.global_position)
	_was = _from
	if Balance.PHOENIX_DASH: mage.dash_charges -= 1.0
	mage._solid(false)                                                  # сквозь тела, но не сквозь камень. Попасть в него можно
	_trail = Burning.new()
	_trail.a = _from
	_trail.b = _from
	_trail.wide = Balance.PHOENIX_HALF * mage.size(Spells.School.FIRE)
	_trail.burn = Balance.PHOENIX_TIME + Balance.PHOENIX_TRAIL * mage.lasts(Spells.School.FIRE)
	_trail.dps = Balance.PHOENIX_DPS
	_trail.place(mage, id, _from)
	FireFx.trail(_trail, _way, Balance.PHOENIX_FAR, Balance.PHOENIX_TIME)
	FireFx.hear(_trail, "", "fire_wall_loop", -10.0)
	FireFx.soar(mage, _way)
	Sfx.play("phoenix", mage.chest(), 1.0)
	if _bird: _bird.fly()

## Задевает всех, мимо кого пролетел за этот тик, греет вихри и лёд, тянет за собой след.
func _pierce() -> void:
	var now := Field.flat(mage.global_position)
	var wide := Balance.PHOENIX_REACH * mage.size(Spells.School.FIRE)
	for m in Combat.fighters(mage):
		if m == mage or not m.alive() or Field.gap(m.global_position, _was, now) > wide + m.hit_radius() or not _first(m): continue
		if Combat.wall_between(mage, mage.chest(), m.chest()): continue
		var off := Field.flat(m.global_position - now)
		off -= _way * off.dot(_way)
		var h := hit(Hit.Kind.PILLAR, Balance.PHOENIX_DAMAGE, m, _was)
		h.push = (_way + (off.normalized() if off.length() > 0.05 else Vector3.ZERO)).normalized() * Balance.PHOENIX_PUSH
		h.stagger = Balance.PHOENIX_STUN
		h.burns = true
		h.heavy = Balance.PHOENIX_BREAKS
		h.again = _trail.scored
		if mage.against(m): _trail.scored = true
		FireFx.pierce(m, _way)
		Sfx.play("pillar_burst", m.chest(), -3.0, 1.3)
		m.take_hit(h)
	for v in Combat.vortexes(mage): if Field.gap(v.global_position, _was, now) < v.radius() * 0.7 and _first(v): v.feed(Balance.PHOENIX_HEAT)
	for q in Combat.fields(mage): if q != _trail and q.covers(_was, now, wide) and _first(q): q.warm(Balance.PHOENIX_HEAT, mage)
	if int(_from.distance_to(now) / 1.7) > int(_from.distance_to(_was) / 1.7): FireFx.ghost(mage); FireFx.plumes(_was - _way * 1.2, now, 9)
	_was = now
	_drag()

## След кончается чуть позади: в собственном огне он не стоит.
func _drag() -> void:
	if _trail: _trail.b = _from + _way * clampf((_was - _from).dot(_way) - Balance.PHOENIX_BEHIND, 0.0, Balance.PHOENIX_FAR)

func _first(q: Object) -> bool:
	if _met.has(q.get_instance_id()): return false
	_met[q.get_instance_id()] = true
	return true

## Упёрся ли в камень. Вскользь не считается.
func _stone() -> bool:
	for i in mage.get_slide_collision_count(): if mage.get_slide_collision(i).get_normal().dot(_way) < -0.35: return true
	return false

func _land(stone: bool) -> void:
	_landed = t
	_down()
	var at := Field.flat(mage.global_position)
	if stone:
		Combat.heat(mage, at, at + _way * 0.8, 0.4, 1.0, mage)
		Fx.dust(mage.chest() + _way * 0.4, -_way, 14, 4.5, 1.2, 0.7)
		Fx.add_shake(0.35)
	FireFx.plumes(at - _way * 0.8, at, 10)
	Fx.fire_burst(at + Vector3.UP * 0.8, 0.9, 9, 3.6, 0.45, 2.4)
	if _bird: _bird.land()
	_bird = null

## Полёт кончился: сам, о камень или его сбили.
func _down() -> void:
	_flying = false
	if mage.alive(): mage._solid(true)
	if is_instance_valid(_trail) and _trail.a.distance_to(_trail.b) < 0.4: _trail.gone(0.1)
	_trail = null

func stop(broken: bool) -> void:
	if _flying: _down()
	if is_instance_valid(_bird):
		if broken: _bird.scatter()
		else: _bird.land()
	_bird = null
func reset() -> void: stop(false)

# ------------------------------------------------------------ вид
## Руки отведены назад, как крылья, корпус вперёд. Приземлился: присел и распахнул руки.
func pose(s: float, _mine: bool) -> Dictionary:
	if _landed >= 0.0: return {pos = Vector3(s * 0.60, 1.02, 0.16), dir = Vector3(s * 0.85, 0.25, 0.35), palm = Vector3(0, -0.6, 0.8), curl = 0.05, bend = 0.10, sink = 0.24, k = 34.0}
	if _flying: return {pos = Vector3(s * 0.46, 1.02, -0.34), dir = Vector3(s * 0.45, -0.15, -0.9), palm = Vector3(-s * 0.2, -1, 0), pole = Vector3(s, 0.3, -0.2), curl = 0.05, bend = 0.55, nod = -0.45, k = 50.0}
	var f := smoothstep(0.0, 0.8, t / Balance.PHOENIX_CAST)
	return {pos = Vector3(s * lerpf(0.30, 0.60, f), lerpf(1.10, 1.30, f), lerpf(0.20, -0.16, f)), dir = Vector3(s * 0.8, 0.35, -0.4), palm = Vector3(0, -0.5, 1), pole = Vector3(s * 0.4, -0.6, -0.6),
		curl = 0.05, bend = 0.24 * f, nod = -0.20 * f, sink = 0.20 * f, k = 44.0}
func hands() -> Array: return [Fx.FIRE, 2.0]
func frame(_dt: float, _mid: Vector3) -> void: FireFx.palms(mage, _landed < 0.0)

func warm() -> void:
	var z := Burning.new()
	z.a = mage.global_position
	z.b = z.a + Vector3(0, 0, 3)
	z.burn = 9.0
	z.place(mage, id, z.a)
	z.set_physics_process(false)
	FireFx.trail(z, Vector3.BACK, 3.0, 0.3)
	z.flared.emit()
	var b := FireFx.bird(mage)
	b.fly()
	b.get_tree().create_timer(0.3).timeout.connect(b.land)
	FireFx.soar(mage, Vector3.BACK)
	FireFx.ghost(mage)
	FireFx.plumes(z.a, z.b, 6)
	FireFx.pierce(mage, Vector3.BACK)
