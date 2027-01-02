extends "res://tests/bench.gd"
## Щит и рывок точно вовремя: когда засчитаны, что дают, и что время потом идёт как обычно. Без картинки.
## godot --headless --fixed-fps 120 --path . res://tests/perfect_test.tscn
const K := Projectile.Kind
const P := Perfect.Kind
var seen: Array[int] = []; var way := Vector2.ZERO
func _ready() -> void:
	await open(Kit.FIRE)
	take_hands()
	var hands := h.brain as Hands; var base := hands.does
	hands.does = func(it: Intent) -> void: base.call(it); it.move = way
	h.perfected.connect(func(k: P, _at: Vector3) -> void: seen.append(k))
	await _shield(); await _dodge(); await _blades(); await _lunges(); await _time()
	Rules.use("new")
	finish()
func clean(dist: float) -> void: await fresh(dist); await wait(0.5); h.mana = 60.0; seen.clear(); own = 0.0; hits.clear(); way = Vector2.ZERO
## Чужой снаряд в dist метрах от героя летит в него.
func shot(kind: K, charge := 0.0, dist := 3.0) -> Projectile:
	var p := Projectile.spawn(f, kind, charge, (h.global_position - f.global_position).normalized())
	p.global_position = h.chest() + (f.global_position - h.global_position).normalized() * dist
	p.reset_physics_interpolation()
	return p
func press(k: String) -> void: act = k; await get_tree().physics_frame; act = "" ## ровно один тик, как у клавиши
func _shield() -> void:
	await clean(9.0); var p := shot(K.BOLT, 0.0, 3.0); await press("shield"); await wait(0.13)
	check("снаряд в свежий щит: идеально, и он летит назад", seen == [P.SHIELD] and is_instance_valid(p) and p.source == h and p.vel.z < 0.0)
	check("мана вернулась с прибавкой: %.0f" % h.mana, h.mana > 66.0 and h.shield); await wait(0.6)
	check("вернулся во врага: %.0f, герою %.0f" % [got(Hit.Kind.BOLT), own], got(Hit.Kind.BOLT) > 0.0 and own == 0.0)
	await clean(9.0); await press("shield"); await wait(0.4); var m := h.mana; shot(K.BOLT); await wait(0.3)
	check("щит поднят давно: обычный, мана ушла", seen.is_empty() and h.mana < m and own == 0.0)
	await clean(9.0); await press("shield"); await wait(0.06); await press("shield"); await wait(0.06); shot(K.BOLT, 0.0, 2.6); await press("shield"); await wait(0.2)
	check("частое нажатие точностью не считается", seen.is_empty())
	await clean(9.0); p = shot(K.FIREBALL, 0.3, 2.6); await press("shield"); await wait(0.13)
	check("слабый фаербол летит назад", seen == [P.SHIELD] and is_instance_valid(p) and p.source == h and own == 0.0)
	await clean(9.0); shot(K.FIREBALL, 1.0, 2.6); await press("shield"); await wait(0.25)
	check("полный фаербол щит держит и цел, урон %.0f" % own, seen == [P.SHIELD] and own == 0.0 and h.shield)
	await clean(9.0); Rules.pick("st_shield", 3); shot(K.FIREBALL, 1.0, 2.6); await press("shield"); await wait(0.25)
	check("правило «выключен»: полный фаербол щит ломает", seen.is_empty() and own > 0.0 and not h.shield); Rules.use("new")
	await clean(9.0); Rules.pick("st_back", 1); p = shot(K.BOLT); await press("shield"); await wait(0.2)
	check("правило «гаснет»: идеально, но назад не летит", seen == [P.SHIELD] and not is_instance_valid(p)); Rules.use("new")
	await clean(9.0); f.shield = false; act = ""; f.shield = true; f.perfect.raised(); shoot_foe(); await wait(0.3); check("врагу точность ничего не даёт", got(Hit.Kind.BOLT) == 0.0 and h.alive() and own == 0.0 and f.mana < 100.0); f.shield = false
func shoot_foe() -> void:
	var p := Projectile.spawn(h, K.BOLT, 0.0, (f.global_position - h.global_position).normalized()); p.global_position = f.chest() + (h.global_position - f.global_position).normalized() * 2.5
func _dodge() -> void:
	await clean(9.0); shot(K.BOLT, 0.0, 2.6); way = Vector2(1, 0); await press("dash"); await wait(0.2)
	check("рывок из-под снаряда: идеально, урон %.0f" % own, seen == [P.DODGE] and own == 0.0)
	check("заряд вернулся: %.2f, мана %.0f, быстрее в %.1f" % [h.dash_charges, h.mana, h.perfect.rush()], h.dash_charges >= 2.0 and h.mana > 65.0 and h.perfect.rush() > 1.2)
	await wait(1.6); check("прибавка к скорости кончилась", h.perfect.rush() == 1.0)
	await clean(9.0); shot(K.BOLT, 0.0, 7.0); way = Vector2(1, 0); await press("dash"); await wait(0.5)
	check("рывок слишком рано: не считается", seen.is_empty() and h.dash_charges < 2.0)
	await clean(9.0); way = Vector2(1, 0); await press("dash"); await wait(0.3); check("рывок просто так: не считается", seen.is_empty())
	await clean(9.0); shot(K.BOLT, 0.0, 2.6); way = Vector2(0, -1); await press("dash"); await wait(0.3)
	check("рывок прямо в снаряд: задело, не считается", seen.is_empty() and own > 0.0)
	await clean(9.0); var z := FirePillar.spawn(f, h.global_position + Vector3(-1.0, 0, 0)); z.age = Balance.PILLAR_DELAY - 0.13; way = Vector2(1, 0); await press("dash"); await wait(0.3)
	check("столб огня: урон %.0f, засчитан %s" % [own, seen], own == 0.0 and seen == [P.DODGE])
	await clean(9.0); Rules.pick("st_dodge", 3); shot(K.BOLT, 0.0, 2.6); way = Vector2(1, 0); await press("dash"); await wait(0.3); check("правило «выключен»", seen.is_empty()); Rules.use("new")
func _blades() -> void:
	for q: Array in [["swing", 0.33], ["chop", 0.89]]:
		for how: String in ["dash", "shield"]:
			await clean(12.0); f.global_position = Vector3(8, 0, -8)
			var k := Foes.make("sword"); duel.add_child(k); var b := Hands.new(); var go := [true]
			b.does = func(it: Intent) -> void: it.aim = h.chest(); it.set(q[0], go[0])
			k.set_brain(b); k.reset(h.global_position + Vector3(0, 0, -1.6), h.global_position); k.control = true
			await wait(0.03); go[0] = false; await wait(q[1] - 0.03); way = Vector2(0, 1); await press(how); await wait(0.35)
			check("%s рыцаря, %s вовремя: урон %.0f" % [q[0], how, own], seen == [P.DODGE if how == "dash" else P.SHIELD] and own == 0.0)
			k.appear(false); k.queue_free()
## Выпад рыцаря: вовремя рванул в любую сторону, и он мимо. from_mana: мана-рывком, заметно раньше «идеального» срока. Поздно не поможет, следующий выпад бьёт как обычно.
func _lunges() -> void:
	for q: Array in [["sword", 0.08, "dash", 4.5], ["heavy", 0.08, "dash", 4.5], ["heavy", 0.14, "dash", 2.5], ["heavy", 0.23, "mana_dash", 4.5]]:
		var hurt := 0.0; var good := 0; var again := 0
		for a in 4:
			await clean(12.0); f.global_position = Vector3(9, 0, -9)
			var k := Foes.make(q[0]); duel.add_child(k); var b := Hands.new(); var go := [true]
			b.does = func(it: Intent) -> void: it.aim = h.chest(); it.lunge = go[0]
			k.set_brain(b); k.reset(h.global_position + Vector3(0, 0, -q[3]), h.global_position); k.control = true
			await wait(0.03); go[0] = false
			for i in 200: if k.strikes_in(h) <= q[1]: break
			else: await get_tree().physics_frame
			way = Vector2(0, 1).rotated(TAU * a / 4.0 + 0.4); await press(q[2]); await wait(0.9)
			hurt += own; good += int(seen == [P.DODGE]); way = Vector2.ZERO
			k.reset(h.global_position + Vector3(0, 0, -3.0), h.global_position); k.control = true; go[0] = true; await wait(0.03); go[0] = false; await wait(0.9)
			again += int(own > 0.0)
			k.appear(false); k.queue_free()
		check("выпад %s, %s за %.2f с, четыре стороны: урон %.0f, идеальных %d, следующий выпад попал %d" % [q[0], q[2], q[1], hurt, good, again], hurt == 0.0 and (good == 4 or q[2] == "mana_dash") and again == 4)
## Дольше всего стоял кадр и тянулось время, пока шли n кадров.
func longest(n := 60) -> Vector2:
	var most := Vector2.ZERO
	for i in n: await get_tree().process_frame; most = most.max(Vector2(Fx._stop, Fx._slow))
	return most
func _bangs() -> void:
	for q: Array in [["мелкий взрыв", 1.1, 0.05, 0.0, false], ["полный фаербол мимо всех", 3.0, 0.07, 0.0, true], ["бочка", 3.4, 0.08, 0.1, true]]:
		await clean(9.0); Fx.clear(); await wait(0.1); Fx.explosion(h.global_position + Vector3(3, 1, 0), q[1], 0.1 if q[1] < 2.0 else 1.0); var r := await longest()
		check("%s: стоп %.3f, замедление %.2f" % [q[0], r.x, r.y], (r.x >= q[2]) == q[4] and (r.y > 0.0) == (q[3] > 0.0))
	await clean(9.0); Fx.clear(); var sum := 0
	for i in 6: Fx.explosion(h.global_position + Vector3(3, 1, 0), 3.0, 1.0); if Fx._stop > 0.079: sum += 1; Fx._stop = 0.0; await get_tree().process_frame
	check("шесть взрывов подряд: остановок %d" % sum, sum == 1)
	for own: bool in [false, true]:
		await clean(4.0); Fx.clear(); var a: Mage = f if own else h; var b: Mage = h if own else f
		b.shield = true; await wait(0.3); var x := Hit.make(Hit.Kind.BLADE, 5.0, a, b.chest()); x.heavy = true; b.take_hit(x); var r := await longest()
		check("сломан %s щит: стоп %.3f, замедление %.2f" % ["твой" if own else "чужой", r.x, r.y], not b.shield and r.x > 0.07 and r.y > 0.15)
	Rules.pick("st_break", 2); await clean(4.0); Fx.clear(); f.shield = true; var y := Hit.make(Hit.Kind.BLADE, 5.0, h, f.chest()); y.heavy = true; f.take_hit(y); var z := await longest()
	check("правило щита «как было»: %.3f" % z.x, z.x < 0.05 and z.y == 0.0); Rules.use("new")
	await clean(9.0); var k := Foes.make("shield") as ShieldKnight; duel.add_child(k); k.set_brain(Brain.new()); k.reset(h.global_position + Vector3(0, 0, -3), h.global_position); k.control = true; Fx.clear()
	k.opened.connect(func(q: Hit) -> void: Fx.shield_break(k.global_position, false, q.full)); await wait(0.1)
	y = Hit.make(Hit.Kind.GUST, 5.0, h, k.chest() + Vector3(0, 0, 0.5)); k.take_hit(y); z = await longest(); check("отброшен щит рыцаря: %.3f" % z.x, z.x > 0.07); k.appear(false); k.queue_free()
## Сколько простоял кадр после попадания героя.
func stood(k: K, charge: float) -> float:
	await clean(5.0); Projectile.spawn(h, k, charge, (f.global_position - h.global_position).normalized())
	var most := 0.0
	for i in 90: await get_tree().process_frame; most = maxf(most, Fx._stop)
	return most
func _time() -> void:
	Fx.times = true
	for q: Array in [["фаербол", K.FIREBALL], ["сверло", K.DRILL]]:
		var part := await stood(q[1], 0.5); var whole := await stood(q[1], 1.0)
		check("%s: неполный стоит %.3f, полный %.3f" % [q[0], part, whole], part < 0.05 and whole > 0.07)
	await clean(5.0); act = "shackles"; await wait(1.5); act = ""; var grip := 0.0
	for i in 90: await get_tree().process_frame; grip = maxf(grip, Fx._stop)
	check("полные оковы: %.3f" % grip, grip > 0.07)
	await clean(2.5); act = "hurricane"; await wait(2.2); act = ""; grip = 0.0
	for i in 60: await get_tree().process_frame; grip = maxf(grip, Fx._stop)
	check("полный ураган: %.3f" % grip, grip > 0.07)
	await _bangs()
	Rules.pick("st_blast", 2); Rules.pick("st_full", 2); check("правило «как было»", await stood(K.FIREBALL, 1.0) < 0.05); Rules.use("new")
	await clean(9.0); shot(K.BOLT); await press("shield"); var low := 1.0; var frames := 0
	for i in 40: await get_tree().process_frame; low = minf(low, Engine.time_scale)
	check("время замерло: %.2f" % low, low < 0.1)
	while Engine.time_scale < 1.0 and frames < 200: await get_tree().process_frame; frames += 1
	check("и пошло как обычно", Engine.time_scale == 1.0); await wait(0.1)
	check("звук тоже", AudioServer.playback_speed_scale == 1.0 and not AudioServer.is_bus_effect_enabled(AudioServer.get_bus_index("Sfx"), 0))
	Fx.slow_down(0.1, 5.0); await get_tree().process_frame; Fx.clear(); check("новый бой сбрасывает замедление", Engine.time_scale == 1.0)
	Rules.pick("st_slow", 2); Fx.slow_down(0.1, 1.0); check("правило «выключено»", Engine.time_scale == 1.0); Fx.times = false
