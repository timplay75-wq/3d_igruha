class_name Vortex
extends Node3D
## Вихрь: идёт вперёд, слегка заворачивая за врагом, тянет к себе и режет, от стен отскакивает.
## Встретил другой вихрь, и они сливаются в один: шире, тянет сильнее, живёт чуть дольше. Хозяин тот, чей был сильнее.
## Огонь его раздувает: чем больше огня влито, тем он шире и больнее, но тем быстрее кончается.

signal ended
signal armed                          ## в нём полный фаербол: втягивает и сейчас рванёт
signal boomed(at: Vector3, radius: float)
signal cut(m: Fighter)
signal merged(at: Vector3)            ## вобрал в себя другой вихрь
signal swallowed(by: Vortex)          ## или его вобрали

var source: Mage
var vel := Vector3.ZERO
var heat := 0.0                       ## 0 просто ветер, 1 полностью огненный
var frost := 0.0                      ## 0 просто ветер, 1 полностью ледяной. Льда и жара разом не бывает
var life := 0.0                       ## сколько ещё жить, если не подливать огня
var age := 0.0
var over := false
var fuse := -1.0                      ## сколько до взрыва; меньше нуля = не заряжен
var mass := 1.0                       ## сколько вихрей в нём слилось
var bomb := 1.0                       ## какой заряд был у фаербола внутри
var bomber: Mage                      ## чей фаербол внутри
var _tick := 0.3

static func spawn(src: Mage, dir: Vector3) -> Vortex:
	var v := Vortex.new()
	v.source = src
	if not Balance.MODE_WIND: pass
	elif src.mode == Mage.Mode.FIRE and Balance.WIND_FEEDS_FIRE: v.heat = Balance.MODE_VORTEX
	elif src.mode == Mage.Mode.ICE and Balance.WIND_TAKES_ICE: v.frost = Balance.MODE_VORTEX
	v.vel = dir * Balance.VORTEX_SPEED
	v.life = Balance.VORTEX_LIFE
	var out := Balance.VORTEX_RADIUS + 0.9
	v.position = Combat.clamp_to_arena(src.global_position + dir * maxf(0.3, Combat.free_distance(src, src.chest(), dir, out + 0.5) - 0.5))
	src.get_parent().add_child(v)
	v.add_to_group("vortexes")
	v.reset_physics_interpolation()
	return v

func radius() -> float: return lerpf(Balance.VORTEX_RADIUS, Balance.VORTEX_RADIUS_HOT, heat) * pow(mass, 0.45)
func damage() -> float: return lerpf(Balance.VORTEX_DPS, Balance.VORTEX_DPS_HOT, heat) * pow(mass, 0.35)
## С скольких метров тянет.
func reach() -> float: return Balance.VORTEX_REACH * pow(mass, 0.35)
## Как тянет на таком расстоянии: у самой воронки сильнее всего, к краю вдвое слабее.
func pull(d: float) -> float:
	return Balance.VORTEX_PULL * pow(mass, 0.55) * clampf(age / Balance.VORTEX_SPIN_UP, 0.0, 1.0) * lerpf(1.0, 0.5, clampf((d - radius()) / maxf(reach() - radius(), 0.1), 0.0, 1.0))

## Сколько секунд осталось на самом деле, с учётом огня.
func time_left() -> float: return life / (1.0 + Balance.VORTEX_HUNGER * heat)

## Чего он стоит против другого вихря: слилось больше, осталось дольше, раскалился сильнее.
func worth() -> float: return mass * (time_left() + 1.0) * (1.0 + 0.3 * maxf(heat, frost))

## Сошлись два вихря: сильный вбирает слабого. Стихии складываются, лёд с огнём гасят друг друга.
func _merge() -> void:
	if not Balance.VORTEX_MERGE or age < 0.3 or fuse >= 0.0: return
	for v in Combat.vortexes(self):
		if v == self or v.over or v.fuse >= 0.0 or v.age < 0.3: continue
		var off := _flat(v.global_position)
		var near := off.length() / (radius() + v.radius())
		if near > 1.6: continue
		# рядом их тянет друг к другу, а как сойдутся, сливаются
		if near > 0.75: global_position += off.normalized() * Balance.VORTEX_DRAWN * get_physics_process_delta_time(); continue
		if v.worth() > worth(): continue                         # он сам меня вберёт на своём шаге
		var part := v.mass / (mass + v.mass)
		global_position = global_position.lerp(v.global_position, part * 0.6)
		vel = (vel * (1.0 - part) + v.vel * part).normalized() * Balance.VORTEX_SPEED if (vel * (1.0 - part) + v.vel * part).length() > 0.3 else vel
		life = minf(life + v.life * Balance.VORTEX_MERGE_LIFE, Balance.VORTEX_LIFE * 1.6)
		mass = minf(Balance.VORTEX_MOST, mass + v.mass)
		var both := clampf(heat - frost + (v.heat - v.frost) * part * 1.5, -1.0, 1.0)
		heat = maxf(0.0, both); frost = maxf(0.0, -both)
		v.swallowed.emit(self)
		v.spend()
		merged.emit(global_position)
		return

## Сильный фаербол внутри: вихрь встаёт, втягивает всех вокруг и взрывается. Чем сильнее шар и больше сам вихрь, тем больше взрыв.
func arm(who: Mage, c := 1.0) -> void:
	if over or fuse >= 0.0: return
	bomb = c
	fuse = Balance.VORTEX_FUSE
	bomber = who
	heat = 1.0
	armed.emit()

func boom_radius() -> float: return Balance.fireball_blast(1.0) * Balance.VORTEX_BOOM_SIZE * lerpf(0.55, 1.0, bomb) * pow(mass, 0.3)
func boom_damage() -> float: return Balance.VORTEX_BOOM_DAMAGE * lerpf(0.35, 1.0, bomb * bomb) * pow(mass, 0.25)

func feed(k: float) -> void:
	if not Balance.WIND_FEEDS_FIRE or over: return
	# сначала огонь растапливает лёд
	var melt := minf(frost, k)
	frost -= melt
	heat = minf(1.0, heat + k - melt)

## Холод попал в вихрь: сначала гасит жар, потом студит. Вихрь леденеет и слабеет, но не взрывается.
func freeze(k: float) -> void:
	if not Balance.WIND_TAKES_ICE or over or fuse >= 0.0: return
	var out := minf(heat, k)
	heat -= out
	frost = minf(1.0, frost + k - out)
	life -= k * Balance.ICE_EATS_VORTEX

## Кончился: сам или весь ушёл во взрыв.
func spend() -> void:
	if over: return
	over = true
	remove_from_group("vortexes")
	ended.emit()
	get_tree().create_timer(1.2, false).timeout.connect(queue_free)

func _physics_process(dt: float) -> void:
	if over: return
	age += dt
	if fuse >= 0.0: _burn_down(dt); return
	life -= dt * (1.0 + Balance.VORTEX_HUNGER * heat)
	if life <= 0.0: spend(); return
	_go(dt)
	_merge()
	for p in get_tree().get_nodes_in_group("pillars"):
		var z := p as FirePillar
		if z.burning() and _flat(z.global_position).length() < z.radius + radius() * 0.5: feed(Balance.VORTEX_HEAT_GROUND * dt)
	for q in Combat.fields(self):
		if not (q.hot() or q.cold()) or not q.covers(global_position, global_position, radius() * 0.5): continue
		if q.hot(): feed(Balance.VORTEX_HEAT_GROUND * dt)
		else: freeze(Balance.VORTEX_HEAT_GROUND * dt)
	var r := radius()
	_tick -= dt
	var bite := _tick <= 0.0
	if bite: _tick += 0.25
	for m in Combat.fighters(self):
		if not m.alive(): continue
		var to := _flat(m.global_position)
		var d := to.length()
		if d > maxf(reach(), r) or Combat.wall_between(self, global_position + Vector3.UP, m.chest()): continue
		if d > 0.15: m.shove(-to / d * pull(d) * (0.35 if m.shielded() else 1.0) * m.drawn * dt)
		if not bite or d > r + Balance.BODY_RADIUS * 0.5: continue
		var h := Hit.make(Hit.Kind.VORTEX, damage() * 0.25, source, m.chest() + (-to / maxf(d, 0.01)) * m.hit_radius())
		h.breaks_cast = false
		h.burns = heat > 0.3
		h.chill = Balance.VORTEX_CHILL * frost
		m.take_hit(h)
		cut.emit(m)

func _burn_down(dt: float) -> void:
	fuse -= dt
	var far := boom_radius()
	if fuse > 0.0:
		for m in Combat.fighters(self):
			var to := _flat(m.global_position)
			var d := to.length()
			if m.alive() and d > 0.3 and d < far and not Combat.wall_between(self, global_position + Vector3.UP, m.chest()): m.shove(-to / d * Balance.VORTEX_FUSE_PULL * dt)
		return
	fuse = 0.0
	var at := global_position + Vector3.UP * Balance.CHEST
	Combat.explode(self, at, far, boom_damage(), Hit.Kind.FIREBALL, bomber, null, 15.0, 0.6, 1.0, Balance.VORTEX_BOOM_EDGE, true)
	boomed.emit(at, far)
	spend()

func _go(dt: float) -> void:
	var near: Fighter = null
	for m in Combat.fighters(self):
		if source.against(m) and m.alive() and (near == null or _flat(m.global_position).length() < _flat(near.global_position).length()): near = m
	if near and _flat(near.global_position).length() > 0.4:
		var most := deg_to_rad(Balance.VORTEX_TURN) * dt
		vel = vel.rotated(Vector3.UP, clampf(vel.signed_angle_to(_flat(near.global_position), Vector3.UP), -most, most))
	var dir := vel.normalized()
	var hit := Combat.ray(self, global_position + Vector3.UP, global_position + Vector3.UP + dir * 0.9)
	var n := Vector3.ZERO
	if not hit.is_empty() and hit.collider.get_parent() is Field and (hit.collider.get_parent() as Field).cold(): freeze(1.0)
	if not hit.is_empty(): n = Vector3(hit.normal.x, 0, hit.normal.z).normalized()
	elif Place.now: n = Place.now.edge(global_position, dir)
	if n != Vector3.ZERO and dir.dot(n) < 0.0: vel = vel.bounce(n)
	global_position += vel * dt

func _flat(p: Vector3) -> Vector3: return Vector3(p.x - global_position.x, 0, p.z - global_position.z)
