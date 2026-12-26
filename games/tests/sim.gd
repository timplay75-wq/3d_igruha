extends Node3D
## Бои мага против мага без картинки, чтобы проверять баланс и ловить ошибки.
## godot --headless --fixed-fps 60 --path . res://tests/sim.tscn -- n=20 a=2 b=2 seed=1
var n := 10; var la := 2; var lb := 2; var seed_ := 1; var limit := 300.0
var a: Mage; var b: Mage; var t := 0.0; var round_ := 0
var res := []
var dealt := {}; var acts := {}; var broken := 0; var dashes := 0; var shield_breaks := 0; var fired := {bolt = 0, fireball = 0, pillar = 0}; var landed := {}; var potions := 0; var self_hit := 0.0; var charges := []; var raises := 0; var blocked := 0; var plans := {}; var dist_sum := 0.0; var dist_n := 0; var shield_t := 0.0; var man := 0.0
func _ready() -> void:
	for s in OS.get_cmdline_user_args():
		var kv := s.split("=")
		match kv[0]:
			"n": n = int(kv[1])
			"a": la = int(kv[1])
			"b": lb = int(kv[1])
			"seed": seed_ = int(kv[1])
	Engine.physics_ticks_per_second = 60
	seed(seed_)
	var arena: Node3D = (load("res://assets/models/arena.glb") as PackedScene).instantiate()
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
	var ba := AIBrain.new(); a.set_brain(ba); var bb := AIBrain.new(); b.set_brain(bb)
	var cov: Array[Vector3] = Arena.covers_of(arena)
	ba.covers = cov; bb.covers = cov
	ba.fight(b, AILevel.get_level(la)); bb.fight(a, AILevel.get_level(lb))
	await get_tree().physics_frame
	_start()
func _mage() -> Mage:
	var m := Mage.new(); var c := CollisionShape3D.new(); var s := CapsuleShape3D.new(); s.radius = Balance.BODY_RADIUS; s.height = 1.8; c.shape = s; c.position.y = 0.92; m.add_child(c); add_child(m); return m
func _start() -> void:
	t = 0.0
	for p in get_tree().get_nodes_in_group("projectiles") + get_tree().get_nodes_in_group("pillars"): p.queue_free()
	a.reset(Vector3(0, 0, 6.2), Vector3(0, 0, -6)); b.reset(Vector3(0, 0, -6.2), Vector3(0, 0, 6))
	a.control = true; b.control = true
	(a.brain as AIBrain).restart(); (b.brain as AIBrain).restart()
func _physics_process(dt: float) -> void:
	if a == null or not a.control: return
	t += dt
	for m: Mage in [a, b]:
		var k: String = AIBrain.Plan.keys()[(m.brain as AIBrain).plan]
		plans[k] = plans.get(k, 0.0) + dt
		if m.shield: shield_t += dt
		man += m.mana * dt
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
	print("бои %d | уровень %d против %d | победы %d:%d ничьи %d | время среднее %.0f с, от %.0f до %.0f, медиана %.0f" % [n, la, lb, wa, wb, dr, sum / n, ts[0], ts[-1], ts[ts.size() / 2]])
	var tot := 0.0; for k: String in dealt: tot += dealt[k]
	var line := ""
	for k: String in dealt: line += "%s %.0f%% (%d) | " % [k, 100.0 * dealt[k] / tot, landed[k]]
	print("урон: ", line, "по себе %.0f%%" % (100.0 * self_hit / tot))
	print("выпущено на бой: снаряды %.1f фаерболы %.1f столбы %.1f | действия: %s" % [fired.bolt / float(n), fired.fireball / float(n), fired.pillar / float(n), acts])
	var cs := 0.0; for c: float in charges: cs += c
	print("средний заряд %.2f | сбитых кастов %.1f рывков %.1f проломов щита %.1f зелий %.1f (всё на бой)" % [cs / maxf(1, charges.size()), broken / float(n), dashes / float(n), shield_breaks / float(n), potions / float(n)])
	var tt := 0.0; for x: float in ts: tt += x
	var pl := ""
	for k: String in plans: pl += "%s %.0f%% " % [k, 50.0 * plans[k] / tt]
	print("планы: ", pl, "| щит поднят %.1f раз, %.0f%% времени, принял %.1f | дистанция %.1f | средняя мана %.0f" % [raises / float(n), 50.0 * shield_t / tt, blocked / float(n), dist_sum / tt, man / tt / 2.0])
	get_tree().quit()
