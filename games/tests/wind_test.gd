extends Node
## Правила ветра и выбор скиллов, без картинки.
## godot --headless --fixed-fps 120 --path . res://tests/wind_test.tscn
var duel: Duel; var h: Mage; var f: Mage; var ok := 0; var bad := 0; var hits := {}; var own := 0.0; var act := ""
class Hands extends Brain:
	var it_: Callable
	func think(it: Intent, _dt: float) -> void: it_.call(it)
func check(what: String, yes: bool) -> void:
	if yes: ok += 1
	else: bad += 1
	print(("  да   " if yes else "  НЕТ  "), what)
func wait(s: float) -> void: for i in int(s * 120.0): await get_tree().physics_frame
func key(k: int, down: bool) -> void:
	var e := InputEventKey.new(); e.physical_keycode = k as Key; e.keycode = k as Key; e.pressed = down; Input.parse_input_event(e)
func got(k: Hit.Kind) -> float: return hits.get(k, 0.0)
## Чистая сцена: герой смотрит на врага, между ними dist метров.
func fresh(dist: float) -> void:
	for g: String in ["projectiles", "pillars", "vortexes"]: for n in get_tree().get_nodes_in_group(g): n.remove_from_group(g); n.queue_free()
	f.reset(Vector3(0, 0, -2), Vector3(0, 0, 9)); h.reset(Vector3(0, 0, -2 + dist), f.position)
	h.control = true; f.control = true; act = ""
	await get_tree().physics_frame
	hits.clear(); own = 0.0
func cast(k: String, s := 0.06) -> void: act = k; await wait(s); act = ""
func fire_at(z: float) -> FirePillar:
	var p := FirePillar.spawn(h, Vector3(0, 0, z)); p.age = Balance.PILLAR_DELAY; return p
## Вихрь стоит в near метрах перед врагом, и в него летит фаербол с таким зарядом.
func storm(dist: float, near: float, c: float) -> Vortex:
	await fresh(dist)
	var v := Vortex.spawn(h, Vector3(0, 0, -1)); v.global_position = Vector3(0, 0, -2 + near); v.vel = Vector3.ZERO
	Projectile.spawn(h, Projectile.Kind.FIREBALL, c)
	return v
func _ready() -> void:
	Rules.use("new"); Kit.slots.assign(Kit.BOTH); Settings.reset_keys(false)
	duel = (load("res://scenes/duel.tscn") as PackedScene).instantiate(); add_child(duel)
	while not duel.menu.visible: await get_tree().process_frame
	h = duel.hero; f = duel.foe
	duel.menu.close(); duel.start(1); await wait(1.7)
	# клавиши ведут к тому, что стоит в наборе
	var acts := []; h.act_started.connect(func(a: int) -> void: acts.append(Mage.Act.keys()[a]))
	f.set_brain(Brain.new())
	for q: Array in [[KEY_E, "BLADE"], [KEY_Z, "VORTEX"]]:
		acts.clear(); h.mana = 100.0; key(q[0], true); await wait(0.05); key(q[0], false); await wait(0.7)
		check("набор «%s»: клавиша даёт %s" % [Kit.title(), acts], acts == [q[1]])
	Kit.put(4, "gust"); Kit.put(0, "shield"); h.mana = 100.0; key(KEY_E, true); await wait(0.05); key(KEY_E, false); await wait(0.1)
	check("щит переехал на E и ставится", h.shield)
	Kit.put(0, "vortex")
	check("скиллы поменялись местами: %s" % [Kit.slots], Kit.slots[0] == "vortex" and Kit.slots[3] == "shield")
	Settings.save_kit(); Settings.save(); Kit.slots.assign(Kit.FIRE); Settings._load_kit()
	check("набор помнится после перезапуска", Kit.slots[0] == "vortex")
	Kit.slots.assign(Kit.BOTH); Settings.save_kit()
	# дальше руки героя водит сценарий
	var b := Hands.new(); b.it_ = func(it: Intent) -> void:
		it.aim = f.chest(); it.ground = f.global_position
		if act != "": it.set(act, true)
	h.set_brain(b)
	for m: Mage in [h, f]: m.hurt.connect(func(x: Hit, d: float) -> void: if m == f: hits[x.kind] = hits.get(x.kind, 0.0) + d
	else: own += d)
	await fresh(5.0); await cast("blade"); await wait(0.5)
	check("разрез с 5 м: урон %.0f" % got(Hit.Kind.BLADE), got(Hit.Kind.BLADE) == Balance.BLADE_DAMAGE)
	await fresh(9.0); await cast("blade"); await wait(0.6)
	check("разрез с 9 м не долетает", got(Hit.Kind.BLADE) == 0.0)
	await fresh(6.0); fire_at(1.0); await cast("blade"); await wait(0.5)
	check("разрез сквозь огонь: урон %.1f, враг горит" % got(Hit.Kind.BLADE), is_equal_approx(got(Hit.Kind.BLADE), Balance.BLADE_DAMAGE * Balance.BLADE_LIT) and got(Hit.Kind.BURN) > 0.0)
	Rules.pick("wind_fire", 1); await fresh(6.0); fire_at(1.0); await cast("blade"); await wait(0.5)
	check("правило выключено: разрез не загорается", got(Hit.Kind.BLADE) == Balance.BLADE_DAMAGE); Rules.use("new")
	await fresh(5.0); f.burn_left = 2.0; await cast("blade"); await wait(0.4)
	check("разрез по горящему раздувает огонь: %.0f" % got(Hit.Kind.BLADE), got(Hit.Kind.BLADE) == Balance.BLADE_DAMAGE + Balance.FAN_DAMAGE)
	await fresh(3.0); var z0 := f.global_position.z; await cast("gust"); await wait(0.8)
	check("порыв отбросил на %.1f м" % (z0 - f.global_position.z), z0 - f.global_position.z > 1.2)
	await fresh(5.0); z0 = h.global_position.z; h.shove(Vector3.ZERO); await cast("gust"); await wait(0.8)
	check("порыв сдул и меня на %.1f м" % (h.global_position.z - z0), h.global_position.z - z0 > 0.7 and h.global_position.z - z0 < 1.6)
	await fresh(12.0); var n0 := duel.score.used.blade as float; act = "blade"; await wait(3.0); act = ""
	check("разрезов за 3 с: %.0f" % (duel.score.used.blade - n0), duel.score.used.blade - n0 == 4.0)
	# отбросило в камень
	var c0: Vector3 = duel.arena.covers[0]; var out := Vector3(c0.x, 0, c0.z).normalized()
	for q: Array in [["колонну", Vector3(c0.x, 0, c0.z) - out * (c0.y + 1.2)], ["стену", Vector3(0.0, 0.0, -12.0)]]:
		var way := out if q[0] == "колонну" else Vector3(0, 0, -1)
		await fresh(3.0); f.global_position = q[1]; h.global_position = q[1] - way * 1.8; h.yaw = atan2(way.x, way.z); await cast("gust"); await wait(0.45)
		check("порыв в %s: удар %.0f, оглушён %s" % [q[0], got(Hit.Kind.SLAM), f.act == Mage.Act.STAGGER], got(Hit.Kind.SLAM) >= 10.0 and f.act == Mage.Act.STAGGER)
	await fresh(3.0); h.global_position = Vector3(0, 0, -12.0); f.global_position = Vector3(0, 0, -10.2); f.yaw = PI; f._blow(); await wait(0.4)
	check("и меня порыв бьёт о стену: %.0f" % own, own >= 14.0)
	await fresh(3.0); await cast("gust"); await wait(0.8)
	check("посреди арены никто не ушибся", got(Hit.Kind.SLAM) == 0.0)
	Rules.pick("slam", 1); await fresh(3.0); f.global_position = Vector3(0, 0, -12.0); h.global_position = Vector3(0, 0, -10.2); await cast("gust"); await wait(0.5)
	check("правило выключено: о стену не больно", got(Hit.Kind.SLAM) == 0.0); Rules.use("new")
	# вихрь и порыв сбивают с пути
	var angles := []
	for i in 8:
		await fresh(12.0); f.global_position = Vector3(9, 0, 9); var w0 := Vortex.spawn(h, Vector3(0, 0, -1)); w0.vel = Vector3.ZERO; w0.global_position = h.global_position + Vector3(0.3, 0, -3.5)
		var cut := Projectile.spawn(h, Projectile.Kind.BLADE, 0.0); var was := cut.vel; var now := [was]; cut.turned.connect(func() -> void: now[0] = cut.vel); await wait(0.4)
		angles.append(int(rad_to_deg(was.angle_to(now[0]))))
	check("вихрь отклонил разрез на %s градусов" % [angles], angles.min() > 15 and angles.max() < 160 and angles.max() - angles.min() > 25)
	await fresh(6.0); f.yaw = 0.0; h.yaw = PI; var cut2 := Projectile.spawn(f, Projectile.Kind.BLADE, 0.0); await wait(0.02); h._blow(); await wait(0.3)
	check("порыв отклонил чужой разрез, меня не задело: %.0f" % own, own == 0.0)
	await fresh(6.0); var w1 := Vortex.spawn(f, Vector3(0, 0, 1)); w1.global_position = h.global_position + Vector3(0, 0, -3); var had := w1.life; h.yaw = PI; h._blow(); await wait(0.2)
	check("порыв продлил вихрь: %.1f с вместо %.1f, хозяин прежний" % [w1.life, had - 0.2], absf(w1.life - had - 1.3) < 0.1 and w1.source == f)
	# и притягивает всё, что летит мимо
	for k: Projectile.Kind in [Projectile.Kind.BOLT, Projectile.Kind.FIREBALL]:
		var line := ""; var caught := []
		for side: float in [1.5, 2.0, 2.5, 3.0, 3.4]:
			await fresh(12.0); f.global_position = Vector3(-9, 0, -9); h.global_position = Vector3(0, 0, 7); h.yaw = PI
			var w2 := Vortex.spawn(f, Vector3(0, 0, 1)); w2.vel = Vector3.ZERO; w2.global_position = Vector3(side, 0, 0)
			var shot := Projectile.spawn(h, k, 0.5); var in_it := [false]; shot.burst.connect(func(_a: Vector3, _n: Vector3, _m: Mage) -> void: in_it[0] = shot.eaten); await wait(1.0)
			line += "%.1f м %s, " % [side, "да" if in_it[0] else "нет"]; caught.append(in_it[0])
		check("%s мимо вихря затянуло: %s" % ["снаряд" if k == Projectile.Kind.BOLT else "фаербол", line], caught[0] and caught[1] and not caught[4])
	# вихрь тянет
	for q: Array in [[4.0, 0.0], [4.0, 1.0]]:
		await fresh(12.0); var pit := Vortex.spawn(h, Vector3(0, 0, 1)); pit.global_position = f.global_position + Vector3(0, 0, q[0]); pit.vel = Vector3.ZERO
		var legs := Hands.new(); legs.it_ = func(it: Intent) -> void: it.move = Vector2(0, -q[1])
		f.set_brain(legs); z0 = f.global_position.z; await wait(1.5)
		var went := f.global_position.z - z0
		if q[1] == 0.0: check("стоящего в 4 м вихрь подтянул на %.1f м за 1,5 с" % went, went > 0.8 and went < 3.0)
		else: check("пешком от вихря уйти можно: %.1f м за 1,5 с" % -went, went < -3.0)
		f.set_brain(Brain.new())
	await fresh(8.0); f.yaw = 0.0
	var ball := Projectile.spawn(f, Projectile.Kind.FIREBALL, 0.6)
	while ball.global_position.distance_to(h.global_position) > 4.6: await get_tree().physics_frame
	await cast("gust"); await wait(1.0)
	check("порыв вернул фаербол: врагу %.0f, себе %.0f" % [got(Hit.Kind.FIREBALL), own], got(Hit.Kind.FIREBALL) > 10.0 and own == 0.0)
	await fresh(6.5); fire_at(0.6); await cast("gust"); await wait(0.5)
	check("порыв погнал волну огня с земли: %.0f" % got(Hit.Kind.GUST), got(Hit.Kind.GUST) >= Balance.FAN_WAVE)
	# вихрь
	await fresh(5.0); await cast("vortex"); await wait(2.6)
	var cold := got(Hit.Kind.VORTEX); var v: Vortex = Combat.vortexes(self)[0]
	check("вихрь дошёл и режет: %.0f, огня в нём нет" % cold, cold > 3.0 and v.heat == 0.0)
	await wait(5.0)
	check("вихрь кончился сам", Combat.vortexes(self).is_empty())
	await fresh(5.0); await cast("vortex"); await wait(0.5); v = Combat.vortexes(self)[0]; var left := v.time_left(); act = "flame"; await wait(1.0); act = ""
	check("огнемёт влился: жар %.2f, жить %.1f с вместо %.1f" % [v.heat, v.time_left(), left - 1.0], v.heat > 0.6 and v.time_left() < (left - 1.0) * 0.6)
	await wait(0.8); check("огненный вихрь жжёт сильнее: %.0f" % got(Hit.Kind.VORTEX), got(Hit.Kind.VORTEX) > 8.0)
	await fresh(7.0); await cast("vortex"); await wait(0.4); v = Combat.vortexes(self)[0]; left = v.life; await cast("bolt"); await wait(0.6)
	check("мана-снаряд пропал в вихре и укоротил ему жизнь: %.1f с вместо %.1f" % [v.life, left - 0.66], got(Hit.Kind.BOLT) == 0.0 and absf(left - 0.66 - v.life - 1.0) < 0.1)
	v = await storm(9.0, 5.0, 0.6); await wait(0.6)
	check("слабый фаербол только поджёг вихрь: жар %.2f, урона %.0f" % [v.heat, got(Hit.Kind.FIREBALL)], not v.over and v.heat > 0.4 and got(Hit.Kind.FIREBALL) == 0.0)
	v = await storm(12.0, 5.0, 1.0); z0 = f.global_position.z; var boomed := [0.0]; v.boomed.connect(func(_a: Vector3, r: float) -> void: boomed[0] = r)
	while v.fuse < 0.0 and not v.over: await get_tree().physics_frame
	await wait(0.33); var pulled := f.global_position.z - z0; await wait(0.3)
	check("полный взорвал: радиус %.1f м, врага с 5 м втянуло на %.1f м, урон %.0f, себе %.0f" % [boomed[0], pulled, got(Hit.Kind.FIREBALL), own], v.over and boomed[0] == 6.0 and pulled > 0.4 and got(Hit.Kind.FIREBALL) > 30.0 and own == 0.0)
	v = await storm(12.0, 1.0, 1.0); f.shield = true; await wait(1.2)
	check("взрыв вихря ломает щит, врагу в середине %.0f" % got(Hit.Kind.FIREBALL), not f.shield and v.over)
	v = await storm(5.0, 1.5, 1.0); await wait(1.2)
	check("хозяина вблизи ранит тоже: %.0f" % own, own > 20.0)
	Rules.pick("vx_boom", 1); v = await storm(12.0, 3.0, 1.0); await wait(1.2)
	check("правило «поджигает»: полный не взрывает", not v.over and got(Hit.Kind.FIREBALL) == 0.0); Rules.use("new")
	# ветер и чужое в воздухе
	await fresh(8.0); f.yaw = 0.0; Projectile.spawn(f, Projectile.Kind.BOLT, 0.0); Projectile.spawn(h, Projectile.Kind.BLADE, 0.0); await wait(0.8)
	check("разрез и снаряд погасили друг друга", got(Hit.Kind.BLADE) == 0.0 and own == 0.0)
	await fresh(8.0); f.yaw = 0.0; var ball2 := Projectile.spawn(f, Projectile.Kind.FIREBALL, 0.7); var where := [Vector3.ZERO]
	ball2.burst.connect(func(p: Vector3, _n: Vector3, _m: Mage) -> void: where[0] = p); await wait(0.15); Projectile.spawn(h, Projectile.Kind.BLADE, 0.0); await wait(0.7)
	check("разрез взорвал чужой фаербол в %.1f м от меня, в %.1f от него" % [where[0].distance_to(h.chest()), where[0].distance_to(f.chest())], where[0].distance_to(h.chest()) > 2.0 and where[0].distance_to(f.chest()) > 1.0)
	Rules.pick("clash", 1); await fresh(8.0); f.yaw = 0.0; Projectile.spawn(f, Projectile.Kind.BOLT, 0.0); Projectile.spawn(h, Projectile.Kind.BLADE, 0.0); await wait(0.8)
	check("правило выключено: снаряд пролетел сквозь разрез", own > 0.0); Rules.use("new")
	await fresh(9.0); f.global_position = Vector3(9, 0, 9); var w := Vortex.spawn(h, Vector3(0, 0, 1)); w.life = 30.0
	var far := 0.0
	for i in 1200: await get_tree().physics_frame; far = maxf(far, w.global_position.length())
	check("вихрь не уходит за стены: дальше всего %.1f м" % far, far < Combat.ARENA_RADIUS + 0.2)
	await fresh(4.0); f.brain.queue_free(); duel.training = false
	print("итог: да %d, нет %d" % [ok, bad])
	get_tree().quit(1 if bad else 0)
