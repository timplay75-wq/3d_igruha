extends Node3D
## Бои мага против мага без картинки, чтобы проверять баланс и ловить ошибки.
## godot --headless --fixed-fps 60 --path . res://tests/sim.tscn -- n=20 a=2 b=2 seed=1
var n := 10; var la := 2; var lb := 2; var seed_ := 1; var limit := 300.0; var ka := "BFLPMS"; var kb := "BFLPMS"
const AUTO := ["BFLPMS", "BWGVMS", "WFLVMS", "ICE"]; var sa := AILevel.School.FIRE; var sb := AILevel.School.FIRE
var a: Mage; var b: Mage; var t := 0.0; var round_ := 0
var res := []
var dealt := {}; var acts := {}; var broken := 0; var dashes := 0; var shield_breaks := 0; var fired := {bolt = 0, fireball = 0, pillar = 0}; var landed := {}; var potions := 0; var self_hit := 0.0; var charges := []; var raises := 0; var blocked := 0; var plans := {}; var dist_sum := 0.0; var dist_n := 0; var shield_t := 0.0; var man := 0.0
# точность и глупости: выстрелов, попаданий, в стену, в стену у себя под носом, сам себя задел; заходы в горящую землю
var tune := {}; var screen := true; var trace := false
var shots := {}; var by := {}; var zone := {in_own = 0, in_foe = 0, time = 0.0, dmg = 0.0, burst = 0}; var _was := {}
func _count(k: String, who: Mage) -> void:
	shots[k] = shots.get(k, 0.0) + 1.0
	k = ("A " if who == a else "B ") + k
	by[k] = by.get(k, 0.0) + 1.0
func _ready() -> void:
	for s in OS.get_cmdline_user_args():
		var kv := s.split("=")
		match kv[0]:
			"n": n = int(kv[1])
			"a": la = int(kv[1])
			"b": lb = int(kv[1])
			"sa": sa = int(kv[1]) as AILevel.School; ka = AUTO[sa]   # стихия A: 0 огонь, 1 ветер, 2 обе
			"sb": sb = int(kv[1]) as AILevel.School; kb = AUTO[sb]
			"seed": seed_ = int(kv[1])
			"ka": ka = kv[1]   # что умеет A: B снаряд, F фаербол, L огнемёт, P столб, M кулаки, S щит, W лезвие, G порыв, V вихрь
			"kb": kb = kv[1]
			"screen": screen = kv[1] == "1"   # B знает, где край экрана у A
			"trace": trace = kv[1] == "1"     # первый бой по четверти секунды: где B и что делает
			"rules": Rules.use(kv[1])   # old, new
			"code":                     # набор из файла «Мои правила.txt»
				var rows := Rules.TABLE.filter(func(r: Array) -> bool: return kv[1].length() != 18 or not r[Rules.ID] in ["pl_wall", "dash_foe"])
				Rules.use("old")
				for i in kv[1].length(): Rules.pick(rows[i][Rules.ID], int(kv[1][i]) - 1)
				if kv[1].length() == 18: Rules.pick("dash_foe", Rules.chosen.dash_back)   # версия 0.2.0: рывок общий
			_:
				if Rules.chosen.has(kv[0]): Rules.pick(kv[0], int(kv[1]))   # отдельная строка меню: dash=2
				elif kv[0].begins_with("A.") or kv[0].begins_with("B."): tune[kv[0]] = float(kv[1])   # поправить голову: A.reaction=0.35
	Engine.physics_ticks_per_second = 60
	Fx.world = self
	seed(seed_)
	var arena := Maps.build("arena")
	add_child(arena)
	a = _mage(); b = _mage()
	for m: Mage in [a, b]:
		m.hurt.connect(func(h: Hit, d: float) -> void:
			var k: String = Hit.Kind.keys()[h.kind]
			dealt[k] = dealt.get(k, 0.0) + d
			landed[k] = landed.get(k, 0) + 1
			if h.source == m: self_hit += d)
		m.act_started.connect(func(x: int) -> void: var k: String = Mage.Act.keys()[x]; acts[k] = acts.get(k, 0) + 1)
		m.cast_broken.connect(func(_x: int) -> void: broken += 1)
		m.dashed.connect(func(_d: Vector3) -> void: dashes += 1)
		m.shield_broken.connect(func(_h: Hit) -> void: shield_breaks += 1)
		m.bolt_fired.connect(func(_p: Projectile) -> void: fired.bolt += 1)
		m.fireball_thrown.connect(func(p: Projectile) -> void: fired.fireball += 1; charges.append(p.charge))
		m.pillar_placed.connect(func(_p: FirePillar) -> void: fired.pillar += 1)
		m.shield_raised.connect(func() -> void: raises += 1)
		m.shield_hit.connect(func(_h: Hit) -> void: blocked += 1)
		m.healed.connect(func(_x: float) -> void: potions += 1)
		m.bolt_fired.connect(func(p: Projectile) -> void:
			_count("снаряд", m)
			p.burst.connect(func(_at: Vector3, _n: Vector3, x: Fighter) -> void: if x: _count("снаряд попал", m)))
		m.fireball_thrown.connect(func(p: Projectile) -> void:
			_count("фаербол", m)
			p.turned.connect(func() -> void: _count("порыв вернул", p.source))
			var from := m.global_position
			p.burst.connect(func(at: Vector3, _n: Vector3, x: Fighter) -> void:
				var other := b if m == a else a
				if x: _count("фаербол прямо", m)
				elif Vector2(at.x - other.global_position.x, at.z - other.global_position.z).length() < Balance.fireball_blast(p.charge) + 0.4: _count("фаербол взорвался рядом", m)
				elif p.life > 0.0:
					_count("фаербол в стену", m)
					if Vector2(at.x - from.x, at.z - from.z).length() < 4.0: _count("фаербол в стену рядом", m)))
		m.blade_fired.connect(func(p: Projectile) -> void:
			_count("лезвие", m)
			p.caught_fire.connect(func() -> void: _count("лезвие загорелось", m))
			p.sliced.connect(func(_x: Fighter) -> void: _count("лезвие попало", m)))
		m.spell_cast.connect(func(id: String) -> void: _count(id, m))
		m.hurt.connect(func(h: Hit, d: float) -> void:
			if Spells.has(h.skill) and h.source != m and not h.again: _count(h.skill + " попал", h.source))
		m.froze.connect(func(_s: float) -> void: _count("заморожен", m))
		m.vortex_placed.connect(func(v: Vortex) -> void:
			_count("вихрь", m)
			var got := {}
			v.cut.connect(func(x: Fighter) -> void: if not got.has(x): got[x] = true; _count("вихрь по себе" if x == m else "вихрь поймал", m))
			v.ended.connect(func() -> void:
				if v.heat > 0.3: _count("вихрь горел", m)
				if v.life > 0.0: _count("вихрь взорвали", m)))
		m.gusted.connect(func(w: Array[Vector3]) -> void: _count("порыв", m); if not w.is_empty(): _count("волна огня", m))
		m.pillar_placed.connect(func(_p: FirePillar) -> void: _count("столб", m))
		m.hurt.connect(func(h: Hit, d: float) -> void:
			if h.kind == Hit.Kind.FIREBALL: _count("фаербол по себе" if h.source == m else "фаербол задел", h.source)
			if h.kind == Hit.Kind.PILLAR: _count("столб по себе" if h.source == m else "столб попал", h.source)
			if h.ground: zone.dmg += d)
		m.shield_hit.connect(func(h: Hit) -> void:
			if h.kind == Hit.Kind.FIREBALL and h.source != m: _count("фаербол задел", h.source)
			if h.kind == Hit.Kind.PILLAR and h.source != m: _count("столб попал", h.source))
	var ba := AIBrain.new(); a.set_brain(ba); var bb := AIBrain.new(); b.set_brain(bb)
	var cov: Array[Vector3] = arena.covers
	ba.covers = cov; bb.covers = cov
	a.is_player = true
	if screen: bb.view = func(p: Vector3) -> float: return CameraRig.beyond(a.global_position, p)
	ba.fight(b, _level(la, "A.", sa)); bb.fight(a, _level(lb, "B.", sb))
	_teach(ba, ka); _teach(bb, kb)
	await get_tree().physics_frame
	b.pillar_placed.connect(func(_p: FirePillar) -> void: _hidden("off_pillar"))
	b.bolt_fired.connect(func(_p: Projectile) -> void: _hidden("off_bolt"))
	b.fireball_thrown.connect(func(_p: Projectile) -> void: _hidden("off_ball"))
	_start()
func _hidden(k: String) -> void:
	if CameraRig.beyond(a.global_position, b.global_position) > 0.0: zone[k] = zone.get(k, 0.0) + 1.0
func _level(i: int, who: String, of: AILevel.School) -> AILevel:
	var l := AILevel.get_level(i, of)
	for k: String in tune: if k.begins_with(who): l.set(k.trim_prefix(who), int(tune[k]) if k.ends_with("potions") or k.ends_with("vortexes") else tune[k])
	return l
func _teach(x: AIBrain, k: String) -> void:
	var all := {B = AIBrain.Plan.BOLTS, F = AIBrain.Plan.FIREBALL, L = AIBrain.Plan.FLAME, P = AIBrain.Plan.PILLAR, M = AIBrain.Plan.MELEE, W = AIBrain.Plan.BLADE, G = AIBrain.Plan.GUST, V = AIBrain.Plan.VORTEX}
	if k == "ICE": return                  # лёд: у каждого уровня свои скиллы, их знает IceWits
	x.knows.clear()
	for c: String in all: if k.contains(c): x.knows.append(all[c])
	x.knows_shield = k.contains("S")
func _mage() -> Mage:
	var m := Mage.new(); var c := CollisionShape3D.new(); var s := CapsuleShape3D.new(); s.radius = Balance.BODY_RADIUS; s.height = 1.8; c.shape = s; c.position.y = 0.92; m.add_child(c); add_child(m); return m
func _in_fire(m: Mage) -> FirePillar:
	for p in get_tree().get_nodes_in_group("pillars"):
		var z := p as FirePillar
		if z.burning() and Vector2(m.global_position.x - z.global_position.x, m.global_position.z - z.global_position.z).length() <= Balance.PILLAR_RADIUS + Balance.BODY_RADIUS * 0.5: return z
	return null
func _start() -> void:
	t = 0.0
	_was.clear()
	for p in get_tree().get_nodes_in_group("projectiles") + get_tree().get_nodes_in_group("pillars") + get_tree().get_nodes_in_group("vortexes") + get_tree().get_nodes_in_group("rifts") + get_tree().get_nodes_in_group("fields"): p.remove_from_group("fields"); p.queue_free()
	a.reset(Vector3(0, 0, 6.2), Vector3(0, 0, -6)); b.reset(Vector3(0, 0, -6.2), Vector3(0, 0, 6))
	a.control = true; b.control = true
	(a.brain as AIBrain).restart(); (b.brain as AIBrain).restart()
func _physics_process(dt: float) -> void:
	if a == null or not a.control: return
	t += dt
	if trace and round_ == 0 and int(t * 4.0) != int((t - dt) * 4.0):
		var d := a.global_position.distance_to(b.global_position)
		print("%5.2f с  %4.1f м %s%s  %s %s  рывков %.1f мана %.0f  hp %.0f : %.0f" % [t, d, " ".repeat(int(d * 2.0)), "*", AIBrain.Plan.keys()[(b.brain as AIBrain).plan], Mage.Act.keys()[b.act], b.dash_charges, b.mana, a.hp, b.hp])
	for m: Mage in [a, b]:
		var k: String = AIBrain.Plan.keys()[(m.brain as AIBrain).plan]
		plans[k] = plans.get(k, 0.0) + dt
		if m.shield: shield_t += dt
		var z := _in_fire(m)
		if z:
			zone.time += dt
			# в огне с самого взрыва не считаем: туда маг не заходил сам
			if _was.get(m) == null and z.age > Balance.PILLAR_DELAY + 0.1: zone["in_own" if z.source == m else "in_foe"] += 1
		_was[m] = z
		man += m.mana * dt
	if CameraRig.beyond(a.global_position, b.global_position) > 0.0: zone.off_time = zone.get("off_time", 0.0) + dt
	dist_sum += a.global_position.distance_to(b.global_position) * dt
	if a.alive() and b.alive() and t < limit: return
	res.append([a.alive(), b.alive(), t, a.hp, b.hp])
	round_ += 1
	if round_ >= n: _report(); return
	_start()
func _report() -> void:
	set_physics_process(false)
	var wa := 0; var wb := 0; var dr := 0; var ts := []
	for r: Array in res:
		if r[0] and not r[1]: wa += 1
		elif r[1] and not r[0]: wb += 1
		else: dr += 1
		ts.append(r[2])
	ts.sort()
	var sum := 0.0; for x: float in ts: sum += x
	print("бои %d | уровень %d [%s] против %d [%s] | победы %d:%d ничьи %d | время среднее %.0f с, от %.0f до %.0f, медиана %.0f" % [n, la, ka, lb, kb, wa, wb, dr, sum / n, ts[0], ts[-1], ts[ts.size() / 2]])
	var tot := 0.0; for k: String in dealt: tot += dealt[k]
	var line := ""
	for k: String in dealt: line += "%s %.0f%% (%d) | " % [k, 100.0 * dealt[k] / tot, landed[k]]
	print("правила ", Rules.current(), " ", Rules.code())
	print("урон: ", line, "по себе %.0f%%" % (100.0 * self_hit / tot))
	print("выпущено на бой: снаряды %.1f фаерболы %.1f столбы %.1f | действия: %s" % [fired.bolt / float(n), fired.fireball / float(n), fired.pillar / float(n), acts])
	var cs := 0.0; for c: float in charges: cs += c
	print("средний заряд %.2f | сбитых кастов %.1f рывков %.1f проломов щита %.1f зелий %.1f (всё на бой)" % [cs / maxf(1, charges.size()), broken / float(n), dashes / float(n), shield_breaks / float(n), potions / float(n)])
	var tt := 0.0; for x: float in ts: tt += x
	var pl := ""
	for k: String in plans: pl += "%s %.0f%% " % [k, 50.0 * plans[k] / tt]
	print("планы: ", pl, "| щит поднят %.1f раз, %.0f%% времени, принял %.1f | дистанция %.1f | средняя мана %.0f" % [raises / float(n), 50.0 * shield_t / tt, blocked / float(n), dist_sum / tt, man / tt / 2.0])
	var g := func(k: String) -> float: return shots.get(k, 0.0)
	var pc := func(k: String, of: String) -> String: return "%.0f%%" % (100.0 * g.call(k) / maxf(1.0, g.call(of)))
	print("точность: снаряд %s | фаербол прямо %s, задел %s, в стену %s, в стену рядом %s, по себе %s | столб попал %s, по себе %s" % [pc.call("снаряд попал", "снаряд"), pc.call("фаербол прямо", "фаербол"), pc.call("фаербол задел", "фаербол"), pc.call("фаербол в стену", "фаербол"), pc.call("фаербол в стену рядом", "фаербол"), pc.call("фаербол по себе", "фаербол"), pc.call("столб попал", "столб"), pc.call("столб по себе", "столб")])
	print("ветер на бой: ", " | ".join(["лезвие", "лезвие попало", "лезвие загорелось", "вихрь", "вихрь поймал", "вихрь по себе", "вихрь горел", "вихрь взорвали", "порыв", "порыв вернул", "волна огня"].map(func(k: String) -> String: return "%s %.1f" % [k, g.call(k) / n])))
	print("огонь на земле: зашёл в чужой %.1f, в свой %.1f раз за бой, стоял %.1f с, урон %.0f" % [zone.in_foe / float(n), zone.in_own / float(n), zone.time / float(n), zone.dmg / float(n)])
	print("JSON ", JSON.stringify({n = n, wa = wa, wb = wb, dr = dr, time = sum, times = ts, shots = shots, by = by, zone = zone, dealt = dealt, landed = landed, self_hit = self_hit, shield = shield_t, dash = dashes, potions = potions, broken = broken, charge = cs}))
	get_tree().quit()
