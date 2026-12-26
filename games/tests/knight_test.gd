extends "res://tests/bench.gd"
## Рыцари: чем бьют, чем их сбить, как ходят группой и чем кончается бой с ними. Без картинки.
## godot --headless --fixed-fps 120 --path . res://tests/knight_test.tscn
const A := Knight.Act
const S := Duel.State
var k: Knight; var q: Knight; var blow := ""; var broken := []; var landed := []; var pain := 0.0; var side := 0.0; var lands := []
func near(a: float, b: float) -> bool: return absf(a - b) < 0.6
func on_field(m: Fighter) -> bool: return m.visible and m.is_in_group("fighters")
## Герой и рыцарь один на один, между ними dist метров. Второй рыцарь q ждёт в стороне.
func place(dist: float, at := Vector3(0, 0, -2)) -> void:
	for g: String in ["projectiles", "pillars", "vortexes", "rifts"]: for n in get_tree().get_nodes_in_group(g): n.remove_from_group(g); n.queue_free()
	blow = ""; act = ""; side = 0.0; turn = Vector3.ZERO
	k.reset(at, at + Vector3(0, 0, 9)); q.reset(Vector3(7, 0, 2), Vector3.ZERO); h.reset(at + Vector3(0, 0, dist), at)
	h.control = true; k.control = true; q.control = true
	await get_tree().physics_frame
	pain = 0.0; own = 0.0; broken.clear(); landed.clear()
## Замахнуться и через s секунд сделать does. Возвращает, сбился ли удар.
func swing_and(a: String, s: float, does: Callable, dist := 1.7) -> bool:
	await place(dist); blow = a; await wait(0.03); blow = ""; await wait(s - 0.03); does.call(); await wait(1.6 - s)
	return broken.size() > 0
func shoot(kind: Projectile.Kind, charge := 0.0) -> Projectile: return Projectile.spawn(h, kind, charge)
func kill(m: Fighter) -> void: m.take_hit(Hit.make(Hit.Kind.PILLAR, 500.0, h, m.chest())); await wait(0.05)
func names(l: Array) -> String: return ", ".join(l.map(func(m: Fighter) -> String: return m.name))
func _ready() -> void:
	await open(Kit.FIRE)
	f.set_brain(AIBrain.new()); duel.pack = 2; duel.start(0); await wait(1.7)
	k = duel.knights[0]; q = duel.knights[1]; f = duel.foe; duel.squad.set_physics_process(false)
	check("вышли только двое рыцарей: %s, бой с «%s»" % [names(duel.enemies()), duel.against()], duel.enemies().size() == 2 and on_field(k) and on_field(q) and not on_field(f) and not on_field(duel.knights[2]) and duel.against() == "2 рыцаря" and k.control)
	var hh := Hands.new(); hh.does = func(it: Intent) -> void:
		it.aim = k.chest() + turn; it.ground = k.global_position + turn; it.move = Vector2(side, 0)
		if act != "": it.set(act, true)
	h.set_brain(hh)
	var kh := Hands.new(); kh.does = func(it: Intent) -> void:
		it.aim = h.chest()
		if blow != "": it.set(blow, true)
	k.set_brain(kh); q.set_brain(Brain.new())
	h.hurt.connect(func(_x: Hit, d: float) -> void: own += d)
	k.hurt.connect(func(_x: Hit, d: float) -> void: pain += d)
	k.blow_broken.connect(func(a: Knight.Act) -> void: broken.append(a))
	k.blow_landed.connect(func(m: Fighter, a: Knight.Act) -> void: landed.append([m, a]))
	# ---------------------------------------------------------------- сколько держат удар
	await place(4.0); var n := 0
	while k.alive() and n < 20: shoot(Projectile.Kind.BOLT); n += 1; await wait(0.35)
	check("мана-снарядов на рыцаря: %d" % n, n == 6)
	await place(5.0); shoot(Projectile.Kind.FIREBALL, 1.0); await wait(0.8)
	check("полный фаербол убивает: урон %.0f" % pain, not k.alive())
	for a: Array in [["swing", 7, 15.0], ["chop", 3, 34.0], ["lunge", 7, 15.0]]:
		await place(1.5); var c := 0
		while h.alive() and c < 12:
			h.global_position = k.global_position + Vector3(0, 0, 1.5); blow = a[0]; await wait(0.03); blow = ""; await wait(2.0); c += 1
		check("%s: %d ударов до смерти" % [a[0], c], c == a[1] and own >= 100.0)
	# ---------------------------------------------------------------- чем сбить
	var bolt := func() -> void: shoot(Projectile.Kind.BOLT)
	var ball := func() -> void: shoot(Projectile.Kind.FIREBALL, 0.25)
	var gust := func() -> void: h._blow()
	var fist := func() -> void: act = "punch"; await wait(0.04); act = ""
	for a: Array in [["swing", 0.12, "снаряд", bolt, true], ["lunge", 0.12, "снаряд", bolt, true], ["swing", 0.06, "кулак", fist, true], ["chop", 0.3, "снаряд", bolt, false], ["chop", 0.3, "кулак", fist, false], ["chop", 0.3, "слабый фаербол", ball, true], ["chop", 0.3, "порыв", gust, true]]:
		var gone: bool = await swing_and(a[0], a[1], a[3])
		check("%s, %s: %s, мне %.0f, ему %.0f" % [a[0], a[2], "сбит" if gone else "не сбит", own, pain], gone == a[4] and (own < 14.0 if gone else near(own, 34.0)) and (a[2] == "порыв" or pain > 1.0))
	Balance.KNIGHT_STEADY = 0; check("правило «любое»: снаряд сбивает тяжёлый", await swing_and("chop", 0.3, bolt))
	Balance.KNIGHT_STEADY = 2; check("правило «ничего»: фаербол не сбивает", not await swing_and("chop", 0.3, ball))
	Balance.KNIGHT_STEADY = 1
	await place(4.5); var pil := FirePillar.spawn(h, Vector3(0, 0, -2)); pil.age = Balance.PILLAR_DELAY - 0.4; blow = "chop"; await wait(0.03); blow = ""; await wait(1.2)
	check("столб сбивает тяжёлый: урон %.0f, жив %s" % [pain, k.alive()], broken.size() == 1 and k.alive())
	# ---------------------------------------------------------------- как уйти
	await place(1.7); blow = "chop"; await wait(0.03); blow = ""; await wait(0.68); side = 1.0; await wait(0.5); side = 0.0
	check("шаг вбок после блеска уводит от тяжёлого: %.0f" % own, own == 0.0 and landed.is_empty())
	await place(1.7); blow = "swing"; await wait(0.03); blow = ""; await wait(0.12); h.global_position.z += 1.6; await wait(0.7)
	check("рывок назад уводит от взмаха: %.0f" % own, own == 0.0)
	await place(5.5); blow = "lunge"; await wait(0.03); blow = ""; await wait(1.1)
	check("рывок достаёт с 5,5 м: %.0f, встал в %.1f м" % [own, k.global_position.distance_to(h.global_position)], near(own, 15.0))
	await place(5.5); blow = "lunge"; await wait(0.03); blow = ""; await wait(0.30); h.global_position.x += 1.7; await wait(0.9)
	check("ушёл вбок, рывок мимо: %.0f" % own, own == 0.0)
	# ---------------------------------------------------------------- щит, камень, ветер
	await place(1.6); h.shield = true; h.mana = 100.0; blow = "swing"; await wait(0.03); blow = ""; await wait(0.6)
	check("щит держит взмах: здоровье цело, маны ушло %.0f" % (100.0 - h.mana), own == 0.0 and h.mana < 97.0 and h.shield)
	await place(1.7); h.shield = true; h.mana = 100.0; blow = "chop"; await wait(0.03); blow = ""; await wait(1.3)
	check("тяжёлый ломает щит: %.0f" % own, not h.shield)
	await place(3.0); var z0 := k.global_position.z; h._blow(); await wait(0.9)
	check("порыв отбрасывает рыцаря на %.1f м" % (z0 - k.global_position.z), z0 - k.global_position.z > 2.0)
	var cv: Vector3 = duel.arena.covers[0]; var post := Vector3(cv.x, 0, cv.z); var way := -post.normalized()
	await place(2.0, post + way * (cv.y + 1.0)); h.global_position = k.global_position + way * 1.8; h.yaw = atan2(-way.x, -way.z); await wait(0.1); pain = 0.0; h._blow(); await wait(0.8)
	check("о камень рыцарю больно: %.0f" % pain, pain > 5.0)
	await place(8.0); var v := Vortex.spawn(h, Vector3.RIGHT); v.global_position = Vector3(1.8, 0, -2); v.vel = Vector3.ZERO; await wait(1.5)
	check("вихрь подтягивает рыцаря: сдвинуло на %.1f м" % k.global_position.x, k.global_position.x > 0.3)
	await place(4.0); h.global_position = post - way * (cv.y + 0.6); k.reset(post + way * (cv.y + 0.6), post); blow = "chop"; await wait(0.03); blow = ""; await wait(1.2)
	check("сквозь колонну не бьёт: %.0f" % own, own == 0.0)
	# ---------------------------------------------------------------- свои и упавшие
	for on: bool in [true, false]:
		Balance.KNIGHT_HITS_OWN = on; await place(5.0); q.reset(k.global_position + Vector3(0.3, 0, 1.4), Vector3.ZERO); blow = "swing"; await wait(0.03); blow = ""; await wait(0.7)
		check("меч по своему, правило %s: %.0f" % [on, q.hp_max - q.hp], near(q.hp_max - q.hp, 15.0 if on else 0.0))
	Balance.KNIGHT_HITS_OWN = true
	await place(4.0); q.reset(k.global_position + Vector3(0, 0, -2.5), Vector3.ZERO); await kill(k); shoot(Projectile.Kind.BOLT); await wait(0.6)
	check("упавший не заслоняет: снаряд попал в заднего, %.0f" % (q.hp_max - q.hp), q.hp < q.hp_max)
	# ---------------------------------------------------------------- бой целиком
	await _duels()
	finish()
func _go(mage: int, men: int) -> void:
	duel.pack = men; duel.start(mage); await wait(1.7)
## Мозги вместо рук по сценарию.
func _think() -> void:
	for x in duel.knights:
		var b := KnightBrain.new(); x.set_brain(b); b.covers = duel.arena.covers; b.view = duel.camera.outside
	var a := AIBrain.new(); f.set_brain(a); a.covers = duel.arena.covers; a.view = duel.camera.outside; duel.squad.set_physics_process(true)
func _duels() -> void:
	_think()
	await _go(0, 2); await kill(k); var mid := duel.state; await kill(q)
	check("победа только когда упали оба, дальше %s" % duel._after(S.WON), mid == S.FIGHT and duel.state == S.WON and duel._after(S.WON) == Vector2i(0, 3))
	duel.next(); await wait(1.7)
	check("следующий бой: %s" % duel.against(), duel.band == 3 and duel.enemies().size() == 3 and duel.state == S.FIGHT)
	await kill(h); check("после смерти те же: %s" % duel._after(S.LOST), duel.state == S.LOST and duel._after(S.LOST) == Vector2i(0, 3))
	await _go(0, 4); for i in 4: await kill(duel.knights[i])
	check("после четверых они же: %s" % duel._after(S.WON), duel.state == S.WON and duel._after(S.WON) == Vector2i(0, 4))
	await _go(1, 2); check("маг и двое: %s" % duel.against(), duel.enemies().size() == 3 and on_field(f) and duel.against() == "Ученик и 2 рыцаря" or duel.against().begins_with("Ученик"))
	await kill(f); mid = duel.state; await kill(k); await kill(q)
	check("пал маг, рыцари дерутся; потом победа, дальше %s" % duel._after(S.WON), mid == S.FIGHT and duel.state == S.WON and duel._after(S.WON) == Vector2i(2, 2))
	await _go(0, 0); check("совсем без врагов не бывает: %s" % duel.against(), duel.enemies().size() == 1)
	await _go(3, 0); check("маг один: %s" % duel.against(), duel.enemies().size() == 1 and on_field(f) and not on_field(k))
	# четверо против стоящего героя: разом замахиваются не больше двоих, удары не приходят вместе
	h.set_brain(Brain.new()); await _go(0, 4); h.endless_hp = true; lands.clear()
	for x in duel.knights: x.blow_fell.connect(func(_a: Knight.Act) -> void: lands.append([duel.time, x.name]))
	var most := 0
	for i in 200: await wait(0.1); most = maxi(most, duel.knights.filter(func(x: Knight) -> bool: return x.winding()).size())
	var gap := 9.0; var who := {}
	for i in lands.size(): who[lands[i][1]] = who.get(lands[i][1], 0) + 1; if i > 0 and lands[i][1] != lands[i - 1][1]: gap = minf(gap, lands[i][0] - lands[i - 1][0])
	check("за 20 с ударов %d (%s), разом замахивались %d, самый частый промежуток %.2f с" % [lands.size(), who, most, gap], most <= 2 and gap > 0.3 and who.size() == 4 and lands.size() > 12)
	var said := duel.summary("поражение"); check("итоги боя словами: %s" % said, said.contains("4 рыцаря") and said.contains("рыцари: взмах") and said.ends_with("рыцарей 4") and not said.contains("маг"))
	h.endless_hp = false
	# тренировка
	for d: Array in [[AIBrain.Drill.STAND, "стоят"], [AIBrain.Drill.DODGE, "ходят"]]:
		duel.pick = 0; duel.pack = 3; duel.drill = d[0]; duel.train(); await wait(0.6); lands.clear(); var from := duel.knights.slice(0, 3).map(func(x: Knight) -> Vector3: return x.global_position); await wait(3.0)
		var went := 0.0
		for i in 3: went = maxf(went, duel.knights[i].global_position.distance_to(from[i]))
		check("на тренировке %s: прошли до %.1f м, ударов %d" % [d[1], went, lands.size()], lands.is_empty() and (went < 0.3 if d[1] == "стоят" else went > 1.0))
	# мага прикрывает один, пока он заряжает
	duel.drill = AIBrain.Drill.FIGHT; await _go(3, 3); h.endless_hp = true
	var fb := Hands.new()
	fb.does = func(it: Intent) -> void:
		it.aim = h.chest(); it.fireball = true; f.mana = 100.0
	f.set_brain(fb); await wait(1.0); var guards := duel.knights.slice(0, 3).filter(func(x: Knight) -> bool: return Squad.head(x).role == KnightBrain.Role.GUARD)
	check("мага, пока он заряжает, прикрывает %d" % guards.size(), guards.size() == 1)
