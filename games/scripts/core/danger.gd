class_name Danger
## Насколько опасно идти отсюда (me) с такой скоростью (vel): 0 безопасно, около 1 неприятно, от 3 надо уходить.
## Общее для всех ИИ: и маг, и рыцарь считают опасность одинаково, а насколько её слушать, решают сами.

static func _flat(v: Vector3) -> Vector3: return Vector3(v.x, 0, v.z)

## Метка, которая сейчас рванёт, и горящая земля. Снаружи это стена, изнутри надо выйти кратчайшим путём.
static func fire(z: FirePillar, me: Vector3, vel: Vector3, care: float) -> float:
	if z.fired and not z.burning(): return 0.0
	var at := z.global_position
	var r := z.radius + 0.6
	if not z.fired:
		var dist := _flat(me + vel * clampf(z.time_to_burst(), 0.15, 0.7) - at).length()
		if dist < r: return 6.0 * (1.0 - dist / r) + 1.0
	if _flat(me - at).length() < r:
		var dist := _flat(me + vel * 0.25 - at).length()
		return care * (4.0 * (1.0 - dist / r) + 1.5) if dist < r and z.fired else 0.0
	for k: float in [0.15, 0.3, 0.45, 0.6]:
		if _flat(me + vel * k - at).length() < r: return care * (6.0 - 5.0 * k) if z.time_left() > k else 0.0
	return 0.0

## Линия рассечения: уйти с неё до удара.
static func rift(r: Rift, wide: float, me: Vector3, vel: Vector3) -> float:
	var dist := r.gap(me + vel * maxf(r.time_to_burst(), 0.05))
	return 5.0 * (1.0 - dist / wide) + 1.0 if not r.fired and dist < wide else 0.0

## Вихрь идёт сам: смотрим, где окажемся оба.
static func vortex(v: Vortex, me: Vector3, vel: Vector3, care: float) -> float:
	if v.over: return 0.0
	if v.fuse >= 0.0:
		var far := v.boom_radius() + 0.6
		var gap := _flat(me + vel * maxf(v.fuse, 0.2) - v.global_position).length()
		return 9.0 * (1.0 - gap / far) + 1.0 if gap < far else 0.0
	var r := v.radius() * 1.15 + 0.7
	var worst := 0.0
	for k: float in [0.15, 0.4, 0.7, 1.1]:
		if v.time_left() < k: break
		var dist := _flat(me + vel * k - v.global_position - v.vel * k).length()
		if dist < r: worst = maxf(worst, (3.0 + 3.0 * v.heat) * (1.3 - 0.6 * k) * (1.0 - dist / r) + 0.6)
	return worst * care

## Замах, который сейчас кончится ударом. Чем глубже в зоне и чем дальше до её края, тем хуже: выход ищет сам steer.
static func cast(m: Mage, size: float, me: Vector3, vel: Vector3) -> float:
	var z := m.zone()
	if z.is_empty() or z.left < 0.0: return 0.0
	var way := m.facing()
	var far := _flat(me - m.global_position).length()
	var to := _flat(me + vel * clampf(z.left + far / z.get("speed", 999.0), 0.1, 0.8) - m.global_position)
	var out: float = z.far + size + 0.2 - to.length()                 # столько до дальнего края
	if out <= 0.0: return 0.0
	var side := 0.0                                                   # а столько до бокового
	var deep := 1.0
	if z.has("angle"):
		var over := deg_to_rad(z.angle) - way.angle_to(to)
		side = to.length() * (sin(minf(over, PI * 0.5)) if over > 0.0 else over) + size + 0.2
		deep = 2.5
	else:
		var along := to.dot(way)
		if along < -size: return 0.0
		deep = lerpf(z.get("narrow", z.wide), z.wide, clampf(along / 2.5, 0.0, 1.0)) + size + 0.2
		side = deep - (to - way * along).length()
	if side <= 0.0: return 0.0
	return 3.0 * clampf(minf(side, out) / deep, 0.0, 1.0) + 0.6

## size: радиус тела. ends: помнить, что разрез гаснет в конце пути, и от него можно отступить за край. bends: насколько учитывать, что мана-снаряд ещё довернёт.
static func projectile(pr: Projectile, size: float, me: Vector3, vel: Vector3, bends: float, ends := false) -> float:
	var rel := _flat(me - pr.global_position)
	var w := vel - _flat(pr.vel)
	var t := clampf(-rel.dot(w) / maxf(w.length_squared(), 0.01), 0.0, 1.3)
	if rel.dot(_flat(pr.vel)) < -0.5: return 0.0                      # уже пролетел
	var dist := (rel + w * t).length()
	if pr.cuts():
		if rel.length() - size > pr.life * pr.vel.length() + pr.radius: return 0.0   # не долетит
		var wide := (maxf(pr.radius, Balance.WAVE_WIDTH) if pr.kind == Projectile.Kind.WAVE else pr.radius) + size + 0.25
		var bad := 2.8 * (1.0 - dist / wide) + 0.4 if dist < wide else 0.0
		if ends:
			var left := maxf(pr.life, 0.0)
			var out := left * _flat(pr.vel).length() + size + 0.2 - (rel + vel * left).dot(_flat(pr.vel).normalized())   # столько до дальнего края
			bad *= clampf(out, 0.0, 1.0)
		return bad
	if pr.kind == Projectile.Kind.SHARD:
		var wide := pr.radius + size + 0.35
		return (2.4 + minf(2.6, pr.damage / 20.0 + pr.bind + pr.freeze)) * (1.0 - dist / wide) + 0.4 if dist < wide else 0.0
	if pr.kind == Projectile.Kind.BOLT:
		if Combat.burns_bolt(pr, pr.global_position, me): return 0.0  # сгорит по дороге
		# снаряд ещё довернёт, поэтому отойти надо дальше
		var bend := 0.5 * Balance.BOLT_SPEED * deg_to_rad(Balance.BOLT_TURN) * t * t
		var r := pr.radius + size + 0.30 + minf(bend, 0.9) * bends
		return 2.6 * (1.0 - dist / r) + 0.4 if dist < r else 0.0
	var blast := pr.blast() * maxf(0.8, Balance.FIREBALL_NEAR + 0.1) + 0.5
	return (3.0 + 6.0 * pr.charge) * (1.0 - dist / blast) + 0.6 if dist < blast else 0.0
