class_name MeteorFall
extends Field
## Падающий метеор: на земле метка размером со взрыв, сверху наискосок летит глыба. Упала, взорвалась, и земля ещё горит.

signal landed

var radius := 1.0
var fall := 1.0                        ## сколько всего летит
var from := Vector3.ZERO               ## откуда: сбоку и из-за спины того, кто колдовал. Нужно только картинке
var down := false
var _burn := 0.0
var _burn_radius := 0.0

static func call_down(src: Mage, id: String, at: Vector3) -> MeteorFall:
	var z := MeteorFall.new()
	var k := src.size(Spells.School.FIRE)
	z.radius = Balance.METEOR_RADIUS * src.blast()
	z.fall = Balance.METEOR_FALL
	z._burn = Balance.METEOR_BURN * src.lasts(Spells.School.FIRE)
	z._burn_radius = Balance.METEOR_BURN_RADIUS * k
	var way := flat(at - src.global_position)
	way = way.normalized() if way.length() > 0.3 else src.facing()
	z.from = at - way * 5.5 - way.cross(Vector3.UP) * 8.0 + Vector3.UP * 11.0
	z.place(src, id, at)
	return z

func left() -> float: return fall - age

func _physics_process(dt: float) -> void:
	age += dt
	if not down and age >= fall: _land()

func _land() -> void:
	down = true
	landed.emit()
	var here := global_position
	var at := here + Vector3.UP * Balance.CHEST
	if Balance.WIND_FEEDS_FIRE: for v in Combat.vortexes(self): if gap(v.global_position, here, here) < radius: v.arm(source)
	var caught := Combat.fighters(self).any(func(m: Fighter) -> bool:
		return source.against(m) and m.alive() and gap(m.global_position, here, here) - m.hit_radius() <= radius and not Combat.wall_between(self, at, m.chest()))
	Combat.heat(self, here, here, radius, Balance.METEOR_MELTS, source)
	Combat.explode(self, at, radius, Balance.METEOR_DAMAGE, Hit.Kind.FIREBALL, source, null, Balance.METEOR_PUSH, Balance.METEOR_STUN, 1.0, Balance.METEOR_EDGE, true, skill)
	var z := Burning.new()
	z.a = here
	z.b = here
	z.wide = _burn_radius
	z.burn = _burn
	z.dps = Balance.METEOR_DPS
	z.scored = caught
	z.solid = true
	z.force = Balance.METEOR_MIGHT
	z.place(source, skill, here)
	FireFx.ground(z)
	FireFx.hear(z, "", "ground_fire_loop", 0.0)
	gone(3.0)

# ------------------------------------------------------------ как его видят враги
func strikes_in() -> float: return INF if down else left()
func danger(me: Vector3, vel: Vector3, size: float) -> float:
	if down: return 0.0
	var r := radius + size + 0.3
	var d := flat(me + vel * clampf(left(), 0.15, 0.8) - global_position).length()
	return 8.0 * (1.0 - d / r) + 1.5 if d < r else 0.0
