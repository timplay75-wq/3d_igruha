class_name Rift
extends Node3D
## Рассечение: поперёк взгляда вспыхивает тонкая линия и через миг режет всё, что на ней. Своих тоже.

signal struck(got: Array[Fighter])

var source: Mage
var along := Vector3.RIGHT              ## вдоль линии
var long := Balance.RIFT_LONG           ## её длина, м
var age := 0.0
var fired := false
var lit := false                       ## линия легла на огонь: разрез горит
var iced := false                      ## или на лёд: морозит. Режим хозяина даёт то же самое

static func spawn(src: Mage, at: Vector3) -> Rift:
	var r := Rift.new()
	r.source = src
	var to := at - src.global_position
	to.y = 0
	r.along = (to.normalized() if to.length() > 0.1 else src.facing()).cross(Vector3.UP).normalized()
	r.position = at
	src.get_parent().add_child(r)
	r.add_to_group("rifts")
	r.reset_physics_interpolation()
	return r

func time_to_burst() -> float: return Balance.RIFT_DELAY - age

## Сколько метров от точки до линии.
func gap(p: Vector3) -> float:
	var to := p - global_position
	to.y = 0
	return (to - along * clampf(to.dot(along), -long * 0.5, long * 0.5)).length()

func _physics_process(dt: float) -> void:
	age += dt
	if not fired and age >= Balance.RIFT_DELAY: _strike()
	elif age > Balance.RIFT_DELAY + 1.0: queue_free()

func _strike() -> void:
	fired = true
	remove_from_group("rifts")
	var half := along * long * 0.5
	var with := Combat.tempered(self, global_position - half, global_position + half, source.gale())
	var power := 1.0
	for p in Combat.cut_air(self, source, func(q: Projectile) -> bool: return gap(q.global_position) < Balance.RIFT_THICK + q.radius + 0.2, with > 0):
		if p.kind == Projectile.Kind.FIREBALL: with = mini(1, with + 1)
		else: power = maxf(Balance.CUT_LEAST, power - Balance.CUT_WEAKENS)
	# луч, дыхание и струя огнемёта, через которые прошла линия, обрываются. Огнемёт ещё и хлопает
	for n in Combat.fighters(self):
		var m := n as Mage
		if m == null or m == source or not Balance.RIFT_STOPS: continue
		var hit := m.stream_across(global_position - half, global_position + half)
		if hit == Vector3.INF: continue
		if m.flaming:
			Combat.pop(self, hit, 0.3, m)
			with = mini(1, with + 1)
		m.cut_short(0.4)
	lit = with > 0; iced = with < 0
	Combat.smash(source, global_position - half, global_position + half, Balance.RIFT_THICK, Balance.GALE_RIFT, with, 0.5)
	for q in Combat.fields(self): if q is FrostStrip: (q as FrostStrip).slit(global_position - half, global_position + half, Balance.RIFT_THICK * (1.8 if lit else 1.0))
	if iced: Combat.frost_line(source, global_position - half * 0.8, global_position + half * 0.8, 4, 0.5)
	var got: Array[Fighter] = []
	for m in Combat.fighters(self):
		if m.alive() and gap(m.global_position) < Balance.RIFT_THICK + m.hit_radius(): got.append(m)
	struck.emit(got)
	for m in got:
		var h := Hit.make(Hit.Kind.BLADE, Balance.RIFT_DAMAGE * power * (Balance.BLADE_LIT if lit else 1.0), source, m.chest())
		h.push = along.cross(Vector3.UP) * (1.0 if along.cross(Vector3.UP).dot(m.global_position - global_position) > 0.0 else -1.0) * 4.0
		h.burns = lit
		h.heavy = Balance.CUTS_BREAK
		h.chill = Balance.RIFT_CHILL * source.frosty() if iced else 0.0
		m.take_hit(h)
