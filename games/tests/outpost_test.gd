extends "res://tests/bench.gd"
## Аванпост: где можно стоять, как дойти, как рыцари идут за героем через двери и углы, как ведёт себя магия у стен. Без картинки.
## godot --headless --fixed-fps 120 --path . res://tests/outpost_test.tscn
var o: Outpost; var men: Array[Knight] = []; var squad := Squad.new(); var way: Array[Vector3] = []; var trace := false
func at(x: float, z: float) -> Vector3: return Vector3(x, 0, z)
func body(m: Fighter, id: String) -> Fighter:
	var c := CollisionShape3D.new(); var s := CapsuleShape3D.new(); s.radius = Balance.BODY_RADIUS; s.height = 1.8; c.shape = s; c.position.y = 0.92; m.add_child(c); m.name = id; add_child(m); return m
func stand(m: Fighter, p: Vector3, look := Vector3.ZERO) -> void:
	m.reset(p, look if look != Vector3.ZERO else p + Vector3.FORWARD); m.control = true
func clean() -> void:
	for g: String in ["projectiles", "pillars", "vortexes", "rifts"]: for n in get_tree().get_nodes_in_group(g): n.remove_from_group(g); n.queue_free()
	await get_tree().physics_frame
	hits.clear(); own = 0.0
func _ready() -> void:
	trace = OS.get_cmdline_user_args().has("trace")
	Rules.use("new")
	var t0 := Time.get_ticks_msec(); o = Place.make("outpost") as Outpost; add_child(o); var took := Time.get_ticks_msec() - t0
	h = body(Mage.new(), "Герой") as Mage; h.is_player = true; f = body(Mage.new(), "Маг") as Mage
	for i in 4: men.append(body(Knight.new(), "Рыцарь%d" % (i + 1)) as Knight)
	add_child(squad); o.hero = h
	for i in 3: await get_tree().physics_frame
	check("карта собрана за %d мс, колонн %d" % [took, o.covers.size()], o.covers.size() == 4 and took < 3000)
	_shape()
	await _walls()
	await _roof()
	await _follow()
	finish()
# ---------------------------------------------------------------- форма карты
func _shape() -> void:
	var spots := {"костёр": o.hero_at, "ворота": at(0, 13.3), "двор": at(-6, 4), "дверь": at(0, -0.3), "коридор": at(0.5, -5), "зал": at(5, -15), "за столом": at(0, -21.9), "у знамени": at(0, -22.9)}
	for id: String in spots: check("%s: стоять можно" % id, o.hold(spots[id]) == spots[id] and o.over(spots[id]) == 0.0)
	for id: String in {"в стене двора": 0, "за оградой": 0, "за залом": 0, "сбоку от коридора": 0}:
		var p: Vector3 = {"в стене двора": at(10.4, 6), "за оградой": at(14, 6), "за залом": at(3, -26), "сбоку от коридора": at(5, -5)}[id]
		var q := o.hold(p)
		check("%s: место рядом %.1f %.1f, до него %.1f м, край %.1f" % [id, q.x, q.z, q.distance_to(p), o.over(p)], o.over(q) < 0.05 and o.over(p) > 0.3 and q.distance_to(p) < 6.0)
	check("на метр от стены: %.2f" % o.hold(at(9.8, 6), 1.0).x, absf(o.hold(at(9.8, 6), 1.0).x - 8.55) < 0.25)
	var p := o.hero_at; var len_ := 0.0; var turns := 0
	for i in 60:
		var q := o.toward(p, at(6.5, -21.5), Balance.BODY_RADIUS, 1.0)
		len_ += p.distance_to(q); turns += 1; p = q
		if q == at(6.5, -21.5): break
	check("от костра в дальний угол зала: %.0f м, поворотов %d" % [len_, turns], p == at(6.5, -21.5) and len_ < 48.0 and turns < 14)
	check("сквозь стену прямо нельзя, через ворота можно", not o.straight(at(6, 15), at(6, 11)) and o.straight(at(0, 16), at(0, -10)))
	check("вокруг героя в коридоре места внутри", range(8).all(func(i: int) -> bool: return o.over(o.around(at(0, -4), Vector3(sin(i * PI / 4), 0, cos(i * PI / 4)), 4.0)) == 0.0))
	check("бегущий в стену дальше стены не убежит: %.1f" % o.ahead(at(7, 5), Vector3(4, 0, 0), 2.0).x, o.ahead(at(7, 5), Vector3(4, 0, 0), 2.0).x < 10.0)
	o.inside = false
	check("над крышей не прицелиться: %.1f" % o.in_sight(at(0, 4), at(4, -14)).z, o.in_sight(at(0, 4), at(4, -14)).z > -0.1)
# ---------------------------------------------------------------- магия у стен
func _walls() -> void:
	for m in men: m.appear(false)
	var hh := Hands.new(); hh.does = func(it: Intent) -> void:
		it.aim = f.chest() + turn; it.ground = f.global_position + turn
		if act != "": it.set(act, true)
	h.set_brain(hh); f.set_brain(Brain.new())
	f.hurt.connect(func(x: Hit, d: float) -> void: hits[x.kind] = hits.get(x.kind, 0.0) + d)
	for a: Array in [["стена двора", at(8, 6), at(12, 6), false], ["стена коридора", at(0, -4), at(3.5, -4), false], ["низкая стена зала", at(5, -10.5), at(5, -7), false], ["стол мага", at(0, -18.8), at(0, -21.9), true], ["ящик", at(7.4, 2.6), at(7.4, -0.1) + Vector3(0, 0, 0.0), false], ["колонна", at(4.3, -11.5), at(4.3, -15.2), false]]:
		await clean(); stand(h, a[1], a[2]); f.control = false; f.appear(false); await wait(0.1)
		var clear := not Combat.wall_between(h, h.chest(), (a[2] as Vector3) + Vector3.UP * Balance.CHEST)
		check("%s: выстрел %s" % [a[0], "проходит" if clear else "не проходит"], clear == a[3])
	f.appear(true)
	# фаербол о стену взрывается у неё, а не за ней
	await clean(); stand(h, at(5, 6)); stand(f, at(9, 6)); f.global_position = at(9, 9.5); h.yaw = PI / 2; await wait(0.05)
	var ball := Projectile.spawn(h, Projectile.Kind.FIREBALL, 1.0); var boom := [Vector3.INF]; ball.burst.connect(func(p: Vector3, _a = null, _b = null, _c = null) -> void: boom[0] = p) if ball.has_signal("burst") else null
	await wait(1.2); check("фаербол о стену двора погас", not is_instance_valid(ball) or ball.dead)
	# вихрь в коридоре остаётся в коридоре
	await clean(); stand(h, at(0, -1.0), at(0, -8)); stand(f, at(-0.5, -7.5)); var v := Vortex.spawn(h, Vector3(-0.35, 0, -1).normalized()); var worst := 0.0
	for i in 300:
		await get_tree().physics_frame
		if is_instance_valid(v) and not v.over: worst = maxf(worst, o.over(v.global_position))
	check("вихрь в коридоре не уходит в стену: заступил на %.2f м, врага порезал на %.0f" % [worst, got(Hit.Kind.VORTEX)], worst < 0.45 and got(Hit.Kind.VORTEX) > 0.0)
	# сквозь стену вихрь не тянет
	await clean(); stand(h, at(0, 4)); stand(f, at(0.9, -4)); await wait(0.1); v = Vortex.spawn(h, Vector3.RIGHT); v.global_position = at(3.3, 1.0); v.vel = Vector3.ZERO; var x0 := f.global_position; await wait(1.0)
	check("сквозь стену вихрь не тянет: сдвинуло на %.2f м" % f.global_position.distance_to(x0), f.global_position.distance_to(x0) < 0.05)
	# порыв о стену бьёт
	await clean(); stand(f, at(9.0, 6)); stand(h, at(7.4, 6), at(9, 6)); await wait(0.05); h.yaw = PI / 2; h._blow(); await wait(0.6)
	check("порывом о стену двора: %.0f" % got(Hit.Kind.SLAM), got(Hit.Kind.SLAM) > 5.0)
	# столб: за край карты и под крышу не ставится
	await clean(); stand(h, at(8, 6)); stand(f, at(3, -13)); h.intent.ground = at(15, 6); h._aim_pillar(); var p1 := h.pillar_point
	stand(h, at(0, 3)); await wait(0.1); h.intent.ground = at(0, -4); h._aim_pillar(); var p2 := h.pillar_point
	stand(h, at(0, -4)); await wait(0.1); h.intent.ground = at(2, -11); h._aim_pillar(); var p3 := h.pillar_point
	check("столб снаружи: у стены %.1f, у порога %.1f, изнутри %.1f" % [p1.x, p2.z, p3.z], p1.x < 10.0 and p2.z > -0.1 and absf(p3.z + 11.0) < 0.1)
	f.appear(false)
# ---------------------------------------------------------------- крыша
func _roof() -> void:
	var seen := []
	for z: float in [17.0, 12.0, 0.6, -0.4, 0.6, 2.0, -12.0]:
		stand(h, at(0, z)); await get_tree().process_frame; await get_tree().process_frame
		seen.append([o.in_yard, o.inside])
	check("крыша: %s" % [seen], seen == [[false, false], [true, false], [true, false], [true, true], [true, true], [true, false], [true, true]])
	stand(h, at(0, 6)); await get_tree().process_frame; await get_tree().process_frame
	check("пока герой во дворе, зал скрыт", o.hidden(at(0, -5)) and o.hidden(at(6, -20)) and not o.hidden(at(5, 3)))
# ---------------------------------------------------------------- рыцари идут за героем
func _print(t: float) -> void:
	print("%.1f герой %.1f %.1f | " % [t, h.global_position.x, h.global_position.z], " | ".join(men.map(func(m: Knight) -> String: return "%.1f %.1f %s v%.1f -> %.1f %.1f" % [m.global_position.x, m.global_position.z, KnightBrain.Role.keys()[Squad.head(m).role], m.velocity.length(), Squad.head(m)._goal()[0].x, Squad.head(m)._goal()[0].z])))
func _follow() -> void:
	var legs := Hands.new(); legs.does = func(it: Intent) -> void:
		if way.is_empty(): return
		var p := Place.flat(h.global_position); var to := o.toward(p, way[0], Balance.BODY_RADIUS, 1.0) - p
		if p.distance_to(way[0]) < 0.4: way.pop_front()
		it.move = Vector2(to.x, to.z).normalized() * (1.0 if to.length() > 0.05 else 0.0); it.aim = h.chest() + to
	h.set_brain(legs); h.endless_hp = true
	for m in men:
		var b := KnightBrain.new(); m.set_brain(b); b.covers = o.covers; b.view = func(p: Vector3) -> float: return CameraRig.beyond(h.global_position, p)
		m.appear(true); m.endless_hp = true
	for run_: Array in [
		["из двора к костру и обратно", at(-6, 4), [at(0, 12), at(5, 17), at(-6, 21.5), at(0, 9)], [at(-8, 2), at(8, 3), at(6, 6), at(-3, 1)]],
		["из двора через коридор по залу", at(0, 6), [at(0, -5), at(-6.5, -12), at(-6.5, -21), at(5, -22.5), at(6.5, -12)], [at(-4.4, 4.6), at(4.6, 3.6), at(-2, 9), at(2, 9)]],
		["из зала назад к костру", at(6.5, -20), [at(0, -10), at(0, 5), at(-8, 10), at(0, 18)], [at(-2.7, -17.4), at(2.7, -17.4), at(-2.5, -11.7), at(6, -12)]]]:
		await clean(); stand(h, run_[1]); way.assign(run_[2])
		for i in 4: stand(men[i], run_[3][i], run_[1])
		squad.gather(men, h, null)
		var still := [0.0, 0.0, 0.0, 0.0]; var longest := 0.0; var t := 0.0; var far := 0.0
		while (not way.is_empty() or t < 1.0) and t < 40.0:
			await get_tree().physics_frame; t += 1.0 / 120.0
			for i in 4:
				var m := men[i]; var d := m.global_position.distance_to(h.global_position)
				still[i] = still[i] + 1.0 / 120.0 if m.act == Knight.Act.NONE and m.velocity.length() < 0.6 and d > 5.5 else 0.0
				longest = maxf(longest, still[i])
			if trace and int(t * 120.0) % 60 == 0: _print(t)
		for i in 8: await wait(0.5); if trace: _print(t + i * 0.5)
		for m in men: far = maxf(far, m.global_position.distance_to(h.global_position))
		check("%s: герой дошёл за %.0f с, рыцари простояли не дольше %.1f с, через 4 с самый дальний в %.1f м" % [run_[0], t, longest, far], way.is_empty() and longest < 0.7 and far < 7.0)
