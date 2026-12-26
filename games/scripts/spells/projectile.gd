class_name Projectile
extends Node3D
## Мана-снаряд или фаербол. Проверяет путь отрезком, поэтому не проскакивает сквозь врага.
## Снаряд слегка доворачивает к врагу перед собой, а над горящей землёй сгорает.
## Фаербол летит прямо, но рядом с врагом взрывается сам.

enum Kind { BOLT, FIREBALL }

signal burst(at: Vector3, normal: Vector3, target: Mage)

var kind := Kind.BOLT
var charge := 0.0
var vel := Vector3.ZERO
var radius := 0.2
var life := 1.0
var source: Mage
var born := 0.0
var dead := false
var burnt := false                     ## сгорел над горящей землёй
var _fire := 0.0                       ## сколько метров снаряд уже пролетел над ней

static func spawn(src: Mage, k: Kind, c: float) -> Projectile:
	var p := Projectile.new()
	p.kind = k; p.charge = c; p.source = src; p.born = src.clock
	if k == Kind.BOLT:
		p.vel = src.facing() * Balance.BOLT_SPEED
		p.radius = Balance.BOLT_RADIUS
		p.life = Balance.BOLT_LIFE
	else:
		p.vel = src.facing() * Balance.fireball_speed(c)
		p.radius = Balance.fireball_radius(c)
		p.life = 2.6
	# рука у стены: снаряд не должен родиться за ней
	var free := Combat.free_distance(src, src.chest(), src.facing(), 0.62)
	p.position = src.chest() + src.facing() * maxf(0.0, free - 0.05)
	src.get_parent().add_child(p)
	p.add_to_group("projectiles")
	p.reset_physics_interpolation()
	return p

func _physics_process(dt: float) -> void:
	if dead: return
	if kind == Kind.BOLT: _bend(dt)
	var from := global_position
	var step := vel * dt
	var best := 2.0
	var target: Mage = null
	var normal := -vel.normalized()
	var w := Combat.ray(self, from, from + step + vel.normalized() * radius * 0.6)
	if not w.is_empty():
		best = clampf((from.distance_to(w.position) - radius * 0.6) / step.length(), 0.0, 1.0)
		normal = w.normal
	for m in Combat.mages(self):
		if m == source or not m.alive(): continue
		var t := _sweep(from, step, m.global_position, radius + m.hit_radius())
		if t < best: best = t; target = m; normal = (from + step * t - m.chest()).normalized()
	if kind == Kind.FIREBALL and target == null:
		for m in Combat.mages(self):
			if m == source or not m.alive(): continue
			var t := _passes(from, step, m)
			if t < best: best = t; normal = (from + step * t - m.chest()).normalized()
	life -= dt
	if kind == Kind.BOLT and Balance.FIRE_STOPS_BOLTS and best > 1.0:
		_fire += Combat.fire_on_way(self, from, from + step)
		if _fire > Balance.PILLAR_RADIUS: best = 1.0; normal = Vector3.UP; burnt = true
	if best <= 1.0:
		global_position = from + step * best
		_burst(normal, target)
	elif life <= 0.0:
		_burst(Vector3.UP, null)
	else:
		global_position = from + step

## Доворот снаряда. Рывок, щит и колонна всё ещё спасают, а шаг в сторону уже не всегда.
func _bend(dt: float) -> void:
	var near := deg_to_rad(Balance.BOLT_TURN_CONE)
	var turn := 0.0
	for m in Combat.mages(self):
		if m == source or not m.alive(): continue
		var to := m.global_position - global_position
		to.y = 0
		var a := vel.angle_to(to)
		if a >= near or Combat.wall_between(self, global_position, m.chest()): continue
		near = a
		turn = vel.signed_angle_to(to, Vector3.UP)
	var most := deg_to_rad(Balance.BOLT_TURN) * dt
	turn = clampf(turn, -most, most)
	vel = vel.rotated(Vector3.UP, turn)
	rotate_y(turn)

## Фаербол поравнялся с врагом и дальше только удаляется: если до него близко, взрываемся здесь.
func _passes(from: Vector3, step: Vector3, m: Mage) -> float:
	var o := Vector2(m.global_position.x - from.x, m.global_position.z - from.z)
	var d := Vector2(step.x, step.z)
	var t := o.dot(d) / d.length_squared()
	if t <= 0.0 or t > 1.0: return 2.0
	var gap := (o - d * t).length() - m.hit_radius()
	if gap > Balance.fireball_blast(charge) * Balance.FIREBALL_NEAR: return 2.0
	return 2.0 if Combat.wall_between(self, from, m.chest()) else t

## Когда отрезок входит в круг (в долях шага). 2.0 = не входит.
static func _sweep(from: Vector3, step: Vector3, c: Vector3, r: float) -> float:
	var o := Vector2(from.x - c.x, from.z - c.z)
	var d := Vector2(step.x, step.z)
	var cc := o.dot(o) - r * r
	if cc <= 0.0: return 0.0
	var a := d.dot(d)
	var b := o.dot(d)
	if b >= 0.0: return 2.0
	var disc := b * b - a * cc
	if disc < 0.0: return 2.0
	var t := (-b - sqrt(disc)) / a
	return t if t <= 1.0 else 2.0

func _burst(normal: Vector3, target: Mage) -> void:
	dead = true
	remove_from_group("projectiles")
	burst.emit(global_position, normal, target)
	if kind == Kind.BOLT:
		if target:
			var h := Hit.make(Hit.Kind.BOLT, Balance.BOLT_DAMAGE, source, global_position)
			h.push = vel.normalized() * 1.6
			target.take_hit(h)
	else:
		Combat.explode(self, global_position, Balance.fireball_blast(charge), Balance.fireball_damage(charge), Hit.Kind.FIREBALL, source, target, lerpf(4.0, 10.0, charge), lerpf(0.18, 0.5, charge))
	queue_free()
