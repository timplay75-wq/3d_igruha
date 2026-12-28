class_name HammerKnight
extends HeavyKnight
## Рыцарь с молотом: самый медленный и живучий, бьёт редко, но широко. Слабые попадания его не сбивают.
## Размах отбрасывает, и о стену это больно. Удар в землю идёт волной (Quake): она ломает мана-щит, уходить от неё надо рывком.
## Молот гасит то, что летит на него: слабое целиком, сильное слабеет. Своих задевает вполсилы.

signal quaked(at: Vector3)
signal swatted(at: Vector3)            ## погасил снаряд

var _boomed := false
var _met: Array[Projectile] = []       ## по чему этот размах уже пришёлся

func sort() -> String: return "hammer"

func _measure() -> void:
	super()
	hp_max = Balance.HAMMER_HP
	swift = Balance.KNIGHT_SWIFT * Balance.HAMMER_SWIFT
	heft = Balance.HAMMER_HEFT
	hard_share = 0.5
	mercy = Balance.HAMMER_OWN

func _set_act(a: Act) -> void:
	_boomed = false
	_met.clear()
	super(a)

## Куда придётся удар в землю.
func quake_at() -> Vector3: return global_position + facing() * maxf(0.3, Combat.free_distance(self, chest(), facing(), Balance.QUAKE_AHEAD + 0.3) - 0.3)

func reaches(m: Fighter, a: Act, spare := 0.0) -> bool:
	if a != Act.CHOP: return super(m, a, spare)
	var at := quake_at()
	return Place.flat(m.global_position - at).length() - m.hit_radius() <= Balance.QUAKE_RADIUS - spare and not Combat.wall_between(self, at + Vector3.UP * Balance.CHEST, m.chest())

func _cut() -> void:
	if act != Act.CHOP: super(); _swat(); return
	if _boomed or act_time < _blow.windup + _blow.lasts * 0.5: return
	_boomed = true
	quaked.emit(Quake.strike(self, quake_at(), _blow).global_position)

func _swat() -> void:
	if Balance.HAMMER_MIGHT <= 0.0: return
	for n in get_tree().get_nodes_in_group("projectiles"):
		var p := n as Projectile
		if p.dead or _met.has(p) or not against(p.source): continue
		var to := Place.flat(p.global_position - global_position)
		if to.length() > _blow.reach + p.radius + 0.4 or rad_to_deg(facing().angle_to(to)) > _blow.angle: continue
		_met.append(p)
		var at := p.global_position
		if Laws.swat(p, Balance.HAMMER_MIGHT): swatted.emit(at)
