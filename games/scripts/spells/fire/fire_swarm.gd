extends Spell
## Рой искр: над ладонями закручиваются пять искр и одна за другой летят, сами доворачивая к врагу. Любую сбивает мана-снаряд.

const TURNS: Array[float] = [0.7, -0.7, 0.35, -1.0, 1.0]   ## в какую сторону вылетает каждая, доля от SWARM_FAN

var _sent := 0
var _got := false                     ## одна уже попала: в счёте один бросок и одно попадание
var _halo: SwarmFx.Halo

func cost() -> float: return Balance.SWARM_COST
func walk() -> float: return Balance.SWARM_MOVE
func hands() -> Array: return [Fx.FIRE, 0.6 + 1.6 * minf(1.0, t / Balance.SWARM_WINDUP)]

func begin() -> void:
	_sent = 0
	_got = false
	_halo = SwarmFx.Halo.start(mage)
	Sfx.play("fire_swarm", mage.muzzle())

func run(_dt: float) -> bool:
	while _sent < Balance.SWARM_COUNT and t >= Balance.SWARM_WINDUP + Balance.SWARM_EVERY * _sent:
		if _sent == 0: mage.spell_cast.emit(id)
		_throw(_sent)
		_sent += 1
	return t >= Balance.SWARM_WINDUP + Balance.SWARM_EVERY * (Balance.SWARM_COUNT - 1) + Balance.SWARM_RECOVER

## Вблизи расходятся уже: иначе не успели бы довернуть.
func _throw(i: int) -> Projectile:
	var wide := clampf(Field.flat(mage.intent.aim - mage.global_position).length() / 9.0, 0.25, 1.0)
	var dir := mage.facing().rotated(Vector3.UP, deg_to_rad(Balance.SWARM_FAN * TURNS[i % TURNS.size()] * wide))
	var from := mage.chest() + Vector3.UP * 0.45
	if _halo: from.y = _halo.take(i).y
	var p := Projectile.shard(mage, id, {vel = dir * Balance.SWARM_SPEED, radius = Balance.SWARM_RADIUS * mage.size(Spells.School.FIRE), life = Balance.SWARM_RANGE / Balance.SWARM_SPEED,
		damage = Balance.SWARM_DAMAGE, burns = true, push = 0.8, school = Spells.School.FIRE, force = Balance.SWARM_MIGHT}, from)
	p.add_child(Seeker.new())
	p.burst.connect(func(_at: Vector3, _n: Vector3, m: Fighter) -> void:
		if m == null or p.eaten or p.burnt or not mage.against(m): return
		if _got: p.skill = ""
		_got = true)
	SwarmFx.spark(p, i)
	Sfx.play("spark_fly", from, -3.0, 0.92 + 0.05 * i)
	return p

func stop(_broken: bool) -> void:
	if _halo: _halo.scatter()
	_halo = null
func reset() -> void: stop(false)

## Сидит на искре и крутит её к ближайшему врагу перед ней. Пролетела мимо и забыла.
class Seeker extends Node:
	var _age := 0.0
	func _physics_process(dt: float) -> void:
		var p := get_parent() as Projectile
		if p.dead: return
		_age += dt
		p.position.y = move_toward(p.position.y, Balance.CHEST, 2.2 * dt)
		var near := INF
		var turn := 0.0
		for m in Combat.fighters(p):
			if not p.source.against(m) or not m.alive(): continue
			var to := Field.flat(m.global_position - p.global_position)
			if to.length() >= near or p.vel.angle_to(to) > deg_to_rad(Balance.SWARM_SEES) or Combat.wall_between(p, p.global_position, m.chest()): continue
			near = to.length()
			turn = p.vel.signed_angle_to(to, Vector3.UP)
		var most := deg_to_rad(Balance.SWARM_TURN) * dt * smoothstep(0.0, 0.18, _age)
		turn = clampf(turn, -most, most)
		p.vel = p.vel.rotated(Vector3.UP, turn)
		p.rotate_y(turn)

func warm() -> void:
	var h := SwarmFx.Halo.start(mage)
	if h: h.scatter()
	_halo = null
	var p := _throw(0)
	p.set_physics_process(false)
	SwarmFx.pop(p.global_position, Vector3.UP, true)

# ---------- вид
## Ладони подняты перед лицом чашей, над ними кружат искры. Каждая уходит с коротким толчком то одной, то другой руки.
func pose(s: float, _mine: bool) -> Dictionary:
	var f := smoothstep(0.0, 0.7, t / Balance.SWARM_WINDUP)
	var a := t * 11.0 + (0.0 if s > 0.0 else PI)
	if _sent > 0:
		var beat := fposmod((t - Balance.SWARM_WINDUP) / Balance.SWARM_EVERY, 1.0) if _sent < Balance.SWARM_COUNT else 1.0
		var go := 1.0 - beat if (_sent % 2 == 0) == (s > 0.0) else 0.0
		return {pos = Vector3(s * 0.24, 1.34, lerpf(0.36, 0.56, go)), dir = Vector3(-s * 0.1, 0.8, 0.6), palm = Vector3(-s * 0.2, 0.0, 1), pole = Vector3(s, -0.7, -0.3), curl = 0.1, bend = 0.08, twist = s * 0.12 * go, k = 40.0}
	return {pos = Vector3(s * 0.22 + cos(a) * 0.04 * f, lerpf(1.10, 1.30, f), 0.36 + sin(a) * 0.04 * f), dir = Vector3(-s * 0.2, 0.45, 0.85), palm = Vector3(-s * 0.45, 0.85, 0.1), pole = Vector3(s, -0.7, -0.3), curl = 0.25, bend = -0.06 * f, k = 22.0}
