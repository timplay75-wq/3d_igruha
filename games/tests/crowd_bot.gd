class_name CrowdBot
extends Brain
## Бот за героя против группы рыцарей: отходит, стреляет, жжёт подошедших, отскакивает от замахов. Только для проверки силы рыцарей.
## area: чем бьёт по толпе: "wave" волна, "blade_fan" веер. Так с толпой дерётся живой игрок. Пусто: снаряды, фаербол и огнемёт.
var area := ""
var foes: Array[Fighter] = []; var react := 0.28; var alert := 0.65; var err := 4.5; var idle := 0.5; var sips := false; var covers: Array[Vector3] = []
var _t := 0.0; var _move := Vector3.ZERO; var _in := 0.0; var _seen := {}; var _side := 1.0; var _turn := 2.0; var _target: Fighter; var _ball := 0.0; var _rng := RandomNumberGenerator.new(); var _aim := Vector3.ZERO; var _burst := 0.0; var _wait := 0.0; var _noise := FastNoiseLite.new()
func _ready() -> void: _rng.seed = randi(); _noise.seed = randi(); _noise.frequency = 1.0
func _flat(v: Vector3) -> Vector3: return Vector3(v.x, 0, v.z)
func think(it: Intent, dt: float) -> void:
	_t += dt; _in -= dt; _turn -= dt; _burst -= dt
	var live: Array[Fighter] = foes.filter(func(f: Fighter) -> bool: return f.alive())
	if live.is_empty(): return
	var at := _flat(mage.global_position)
	live.sort_custom(func(a: Fighter, b: Fighter) -> bool: return _flat(a.global_position).distance_to(at) < _flat(b.global_position).distance_to(at))
	var near := live[0]
	var d := _flat(near.global_position).distance_to(at)
	if _turn <= 0.0: _turn = _rng.randf_range(2.0, 4.0); if _rng.randf() < 0.4: _side = -_side
	# в кого бить: в ближнего, иногда в мага
	if _target == null or not _target.alive() or _in <= 0.0:
		_target = near
		for f in live: if (f is Mage or f is Archer) and d > 4.5 and _rng.randf() < 0.5: _target = f
	if _in <= 0.0: _in = 0.1; _move = _steer(at, live)
	it.move = Vector2(_move.x, _move.z)
	var lead := _flat(_target.velocity) * _flat(_target.global_position).distance_to(at) / (Balance.BOLT_SPEED if mage.act != Mage.Act.CHARGE else Balance.fireball_speed(1.0)) * 0.8
	_aim = _aim.lerp(_target.chest() + lead, minf(1.0, dt * 14.0)) if _aim != Vector3.ZERO else _target.chest()
	it.aim = mage.global_position + (_aim - mage.global_position).rotated(Vector3.UP, deg_to_rad(err) * 2.2 * _noise.get_noise_1d(_t * 1.7)); it.ground = _flat(it.aim)
	# замах замечает не сразу и не каждый
	for f in live:
		var k := f as Knight
		if k == null or not k.winding(): _seen.erase(f); continue
		if not _seen.has(f): _seen[f] = [_t + react + _rng.randf_range(-0.05, 0.08), _rng.randf() < alert]
		var s: Array = _seen[f]
		if k.aiming():
			# от лучника уходит вбок, когда линия побелела, и только если она идёт в него
			if not s[1] or k.act_time < k.blow(k.act).windup - k.blow(k.act).lock + react * 0.5: continue
			s[1] = false
			var far := at - _flat(k.global_position)
			if absf(far.cross(k.facing()).y) > 0.9 or mage.dash_charges < 1.0: continue
			it.dash = true; var out := _open(k.facing().cross(Vector3.UP) * _side); it.move = Vector2(out.x, out.z); return
		if _t < s[0] or not s[1] or _flat(k.global_position).distance_to(at) > (Balance.QUAKE_AHEAD + Balance.QUAKE_RADIUS if k is HammerKnight and k.act == Knight.Act.CHOP else k.blow(k.act).reach) + 0.9 + (4.0 if k.act == Knight.Act.LUNGE else 0.0): continue
		s[1] = false
		if mage.dash_charges >= 1.0:
			var away := (at - _flat(k.global_position)).normalized()
			it.dash = true
			var go := _open(away if k.act != Knight.Act.LUNGE else away.cross(Vector3.UP) * _side)
			it.move = Vector2(go.x, go.z)
			return
	for p in get_tree().get_nodes_in_group("projectiles"):
		var pr := p as Projectile
		if pr.source == mage or pr.kind != Projectile.Kind.FIREBALL or pr.charge < 0.4: continue
		if Danger.projectile(pr, mage.hit_radius(), mage.global_position, _move * Balance.SPEED, 0.0) > 0.0 and mage.dash_charges >= 1.0 and _rng.randf() < dt * 6.0:
			it.dash = true; var go := _open(pr.vel.normalized().cross(Vector3.UP) * _side); it.move = Vector2(go.x, go.z); return
	if area != "" and _cut_crowd(it, live, at): return
	if mage.act == Mage.Act.CHARGE:
		_ball += dt; _wait = idle * _rng.randf_range(0.6, 1.4)
		it.fireball = _ball < Balance.FIREBALL_CHARGE * 0.95 and d > 2.4 or _ball < 0.3
		return
	_ball = 0.0
	# человек между скиллами думает
	_wait -= dt
	if _wait > 0.0: return
	var close := live.filter(func(f: Fighter) -> bool: return _flat(f.global_position).distance_to(at) < Balance.FLAME_RANGE - 0.4 and rad_to_deg(mage.facing().angle_to(_flat(f.global_position) - at)) < 26.0).size()
	if sips and mage.hp < 45.0 and mage.potions > 0 and d > 3.2: it.potion = true; return
	if mage.flaming: it.flame = close > 0 and mage.mana > 4.0; _wait = 0.0 if it.flame else idle; return
	if close >= 2 and mage.mana > 30.0 or close >= 1 and d < 2.6 and mage.mana > 45.0: it.flame = true; return
	if d > 4.6 and mage.mana > 42.0 and _clear(_target) and _rng.randf() < dt * 2.5: it.fireball = true; return
	if _clear(_target) and mage.mana > 9.0:
		if _burst <= -0.9: _burst = _rng.randf_range(0.6, 1.6)
		it.bolt = _burst > 0.0
## Поворачивается туда, где одним ударом заденет больше всего врагов, и бьёт, когда хватает маны. true: занят этим.
func _cut_crowd(it: Intent, live: Array[Fighter], at: Vector3) -> bool:
	var wave := area == "wave"
	if mage.act != Mage.Act.NONE and mage.act != Mage.Act.WAVE and mage.act != Mage.Act.SPELL: return false
	if mage.act == Mage.Act.NONE and mage.mana < (Balance.WAVE_COST if wave else Balance.BLADE_FAN_COST) + 1.0: return false
	var most := 0; var way := Vector3.ZERO
	for f in live:
		var dir := (_flat(f.global_position) - at).normalized()
		var n := live.filter(func(q: Fighter) -> bool:
			var to := _flat(q.global_position + q.velocity * 0.4) - at
			if to.length() > (Balance.WAVE_RANGE if wave else Balance.BLADE_FAN_RANGE) - 0.3 or to.dot(dir) <= 0.0: return false
			return to.cross(dir).length() < 1.7 if wave else rad_to_deg(dir.angle_to(to)) < 34.0).size()
		if n > most: most = n; way = dir
	if most == 0: return false
	it.aim = mage.chest() + way * 5.0; it.ground = _flat(it.aim)
	# один враг такой цены не стоит, если только он не вплотную
	if mage.act == Mage.Act.NONE and (most >= mini(2, live.size()) or mage.mana > 90.0) and _wait <= 0.0: it.set(area, true)
	return true

func _clear(f: Fighter) -> bool: return not Combat.wall_between(mage, mage.chest(), f.chest())
func _open(dir: Vector3) -> Vector3:
	for a: float in [0.0, 0.6, -0.6, 1.2, -1.2, 1.8, -1.8]:
		var q := dir.rotated(Vector3.UP, a)
		if Combat.free_distance(mage, mage.chest(), q, 2.6) >= 2.6 and Place.now.over(mage.global_position + q * 2.4, 0.55) <= 0.0 and Place.now.room(mage, q, 2.4) >= 2.4 and Place.now.danger(mage.global_position, q * 6.0) < 2.0: return q
	return dir
func _steer(at: Vector3, live: Array[Fighter]) -> Vector3:
	var best := -1e9; var out := Vector3.ZERO
	for i in 16:
		var dir := Vector3(sin(TAU * i / 16), 0, cos(TAU * i / 16)); var p := at + dir * 1.8; var s := dir.dot(_move) * 0.5
		for f in live:
			var far := _flat(f.global_position).distance_to(p)
			s -= 5.0 / maxf(0.6, far) if f is Knight else maxf(0.0, 5.0 - far) * 0.3
		if Place.now is Arena: s += dir.dot(at.normalized().cross(Vector3.UP)) * _side * 0.6
		s -= Place.now.over(p, 3.85 if Place.now is Arena else 1.2) * 0.9
		s -= (1.8 - Place.now.room(mage, dir, 1.8)) * 1.6 + Place.now.danger(at, dir * Balance.SPEED)
		for z in get_tree().get_nodes_in_group("pillars"): s -= Danger.fire(z as FirePillar, at, dir * Balance.SPEED, 1.0)
		if s > best: best = s; out = dir
	return out
