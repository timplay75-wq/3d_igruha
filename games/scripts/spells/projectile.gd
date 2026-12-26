class_name Projectile
extends Node3D
## Мана-снаряд, фаербол или разрез. Проверяет путь отрезком, поэтому не проскакивает сквозь врага.
## Снаряд слегка доворачивает к врагу перед собой, а над горящей землёй сгорает.
## Фаербол летит прямо, но рядом с врагом взрывается сам. Вихрь он поджигает, а полный заряд его взрывает.
## Разрез это широкая дуга: режет всех на пути и летит дальше. Гаснет о чужой снаряд, от фаербола взрывается, сквозь огонь загорается.
## Вихрь загибает к себе путь всего, что летит рядом, а разрез ещё и сбивает с пути. Порыв ветра разворачивает снаряд и фаербол.

enum Kind { BOLT, FIREBALL, BLADE }

signal burst(at: Vector3, normal: Vector3, target: Mage)
signal sliced(m: Mage)                 ## разрез прошёл по магу и летит дальше
signal caught_fire                     ## разрез загорелся
signal turned                          ## ветер сбил с пути

var kind := Kind.BOLT
var charge := 0.0
var vel := Vector3.ZERO
var radius := 0.2
var life := 1.0
var source: Mage
var born := 0.0
var dead := false
var burnt := false                     ## сгорел над горящей землёй
var eaten := false                     ## пропал в вихре
var lit := false                       ## разрез горит
var boom := 1.0                        ## во сколько раз шире взрыв: ветер раздул
var _fire := 0.0                       ## сколько метров снаряд уже пролетел над ней
var _gone := 0.0                       ## сколько метров прошёл разрез: на первых он раскрывается
var _met: Array[Node] = []             ## кого разрез уже рассёк и какой вихрь его уже отклонил

static func spawn(src: Mage, k: Kind, c: float) -> Projectile:
	var p := Projectile.new()
	p.kind = k; p.charge = c; p.source = src; p.born = src.clock
	if k == Kind.BOLT:
		p.vel = src.facing() * Balance.BOLT_SPEED
		p.radius = Balance.BOLT_RADIUS
		p.life = Balance.BOLT_LIFE
	elif k == Kind.BLADE:
		p.vel = src.facing() * Balance.BLADE_SPEED
		p.radius = Balance.BLADE_BIRTH
		p.life = Balance.BLADE_RANGE / Balance.BLADE_SPEED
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
	if Balance.VORTEX_BEND > 0.0: _draw_in(dt)
	var from := global_position
	var step := vel * dt
	if kind == Kind.BLADE: _slash(from, vel.normalized(), step.length(), dt); return
	var best := 2.0
	var target: Mage = null
	var normal := -vel.normalized()
	var nose := radius * 0.6
	var w := Combat.ray(self, from, from + step + vel.normalized() * nose)
	if not w.is_empty():
		best = clampf((from.distance_to(w.position) - nose) / step.length(), 0.0, 1.0)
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
	var v := Combat.vortex_on_way(self, from, from + step) if best > 1.0 else null
	if v:
		if kind == Kind.BOLT:
			if Balance.VORTEX_EATS_BOLTS: best = 0.5; normal = Vector3.UP; eaten = true; v.life -= Balance.BOLT_EATS_VORTEX
		elif Balance.WIND_FEEDS_FIRE:
			best = 0.5
			normal = Vector3.UP
			eaten = true
			if charge >= Balance.VORTEX_BOOM_AT: v.arm(source)
			else: v.feed(lerpf(0.35, 0.8, charge))
	if best <= 1.0:
		global_position = from + step * best
		_burst(normal, target)
	elif life <= 0.0:
		_burst(Vector3.UP, null)
	else:
		global_position = from + step

## Шаг разреза. О стену он ударяется серединой, а не краем.
func _slash(from: Vector3, dir: Vector3, far: float, dt: float) -> void:
	_gone += far
	radius = lerpf(Balance.BLADE_BIRTH, Balance.BLADE_WIDTH, minf(1.0, _gone / Balance.BLADE_OPEN))
	var w := Combat.ray(self, from, from + dir * (far + 0.15))
	if not w.is_empty(): far = maxf(0.0, from.distance_to(w.position) - 0.15)
	if not lit and Balance.WIND_FEEDS_FIRE and _through_fire(from, from + dir * far): lit = true; caught_fire.emit()
	for m in Combat.mages(self):
		if m == source or not m.alive() or _met.has(m) or not _reaches(from, dir, far, m.global_position, m.hit_radius()): continue
		if Combat.wall_between(self, from, m.chest()): continue
		_met.append(m)
		var h := Hit.make(Hit.Kind.BLADE, Balance.BLADE_DAMAGE * (Balance.BLADE_LIT if lit else 1.0), source, m.chest() - dir * m.hit_radius())
		h.push = dir * 3.0
		h.burns = lit
		sliced.emit(m)
		m.take_hit(h)
	life -= dt
	global_position = from + dir * far
	if not w.is_empty(): _burst(w.normal, null)
	elif life <= 0.0: _burst(Vector3.UP, null)
	elif not (Balance.WIND_CLASH and _clash(from, dir, far)): _through_vortex()

## Задела ли дуга круг r вокруг точки, пройдя far метров.
func _reaches(from: Vector3, dir: Vector3, far: float, at: Vector3, r: float) -> bool:
	var to := at - from
	var along := to.x * dir.x + to.z * dir.z
	return along > -r and along < far + r and absf(to.x * dir.z - to.z * dir.x) < radius + r

## Разрез встретил в воздухе чужой снаряд или любой фаербол.
func _clash(from: Vector3, dir: Vector3, far: float) -> bool:
	for q in get_tree().get_nodes_in_group("projectiles"):
		var p := q as Projectile
		var fire := p.kind == Kind.FIREBALL and Balance.WIND_FEEDS_FIRE
		if p.dead or not fire and (p.kind != Kind.BOLT or p.source == source) or not _reaches(from, dir, far, p.global_position, p.radius + 0.25): continue
		if fire: p.boom = Balance.CLASH_SIZE
		else: p.eaten = true
		p._burst(Vector3.UP, null)
		_burst(Vector3.UP, null)
		return true
	return false

## Вихрь закручивает разрез и выбрасывает в случайную сторону, но не прямо назад.
func _through_vortex() -> void:
	for v in Combat.vortexes(self):
		if _met.has(v) or v.fuse >= 0.0 or Vector2(v.global_position.x - global_position.x, v.global_position.z - global_position.z).length() > v.radius(): continue
		_met.append(v)
		veer(randf_range(0.6, 2.4) * (1.0 if randf() < 0.5 else -1.0))

## Разрез сбили с пути. Хозяин у него прежний.
func veer(angle: float) -> void:
	vel = vel.rotated(Vector3.UP, angle)
	rotate_y(angle)
	life = maxf(life, 3.5 / vel.length())
	turned.emit()

## Вихрь притягивает всё, что летит рядом: путь загибается к нему, скорость та же.
func _draw_in(dt: float) -> void:
	for v in Combat.vortexes(self):
		var to := Vector3(v.global_position.x - global_position.x, 0, v.global_position.z - global_position.z)
		var a := vel.signed_angle_to(to, Vector3.UP)
		if to.length() > Balance.VORTEX_CATCH or _met.has(v) or absf(a) > 2.0: continue
		var most := vel.length() / Balance.VORTEX_BEND * lerpf(1.0, 0.35, to.length() / Balance.VORTEX_CATCH) * dt
		a = clampf(a, -most, most)
		vel = vel.rotated(Vector3.UP, a)
		rotate_y(a)

func _through_fire(a: Vector3, b: Vector3) -> bool:
	if Combat.fire_on_way(self, a, b) > 0.0: return true
	var v := Combat.vortex_on_way(self, a, b)
	if v != null and v.heat > 0.3: return true
	for m in Combat.mages(self):
		if m.in_flame(b, radius): return true
	return false

## Порыв ветра: летит туда, куда дует, и теперь принадлежит тому, кто дунул.
func turn_back(who: Mage, dir: Vector3) -> void:
	var was := vel
	vel = dir * vel.length() * Balance.GUST_BALL_SPEED
	rotate_y(was.signed_angle_to(vel, Vector3.UP))
	source = who
	life = maxf(life, 1.2)
	turned.emit()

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
	elif kind == Kind.FIREBALL and not eaten:
		Combat.explode(self, global_position, Balance.fireball_blast(charge) * boom, Balance.fireball_damage(charge), Hit.Kind.FIREBALL, source, target, lerpf(4.0, 10.0, charge), lerpf(0.18, 0.5, charge))
	queue_free()
