class_name AirCut
extends Arrow
## Воздушный разрез от тесака орка. Летит медленнее стрелы, зато широкий: уходить надо вбок или рывком.
## Мана-щит его держит. Мана-снаряд рассекает и летит дальше, а фаербол, ветер и лёд его гасят. Огонь ему нипочём, порыв разворачивает.

const TILT := [0.85, -0.85, 0.0]       ## наклон каждого следа: два накрест, третий плашмя
const SEES := 40.0                     ## дальше этого угла от взгляда орка следы не доворачивают

var turn := 0                          ## который по счёту

static func send(who: Orc, numbers: Dictionary, i: int) -> AirCut:
	var p := AirCut.new()
	p.kind = Kind.BOLT
	p.source = who
	p.born = who.clock
	p.blow = numbers
	p.damage = numbers.damage
	p.act = Knight.Act.CUTS
	p.stone = true                     # в огне не горит
	p.turn = i
	var to := Place.flat(who.intent.aim - who.global_position)
	var off := who.facing().signed_angle_to(to, Vector3.UP) if to.length() > 0.5 else 0.0
	p.vel = who.facing().rotated(Vector3.UP, clampf(off, -deg_to_rad(SEES), deg_to_rad(SEES))) * numbers.flies
	p.radius = numbers.wides[i]
	p.life = numbers.far / numbers.flies
	p.position = who.chest() + p.vel.normalized() * maxf(0.0, Combat.free_distance(who, who.chest(), p.vel.normalized(), 0.9) - 0.05)
	who.get_parent().add_child(p)
	p.add_to_group("projectiles")
	p.reset_physics_interpolation()
	return p

func breaks(p: Projectile) -> bool:
	if p.form() != Laws.Form.DART or p.might() > Balance.ARROW_PIERCES: return false
	if not is_instance_valid(p.source) or source.against(p.source): p.shatter()
	return true
