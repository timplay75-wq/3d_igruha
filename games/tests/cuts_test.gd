extends "res://tests/bench.gd"
## Сверло и сильные разрезы, без картинки.
## godot --headless --fixed-fps 120 --path . res://tests/cuts_test.tscn
func blade() -> float: return got(Hit.Kind.BLADE)
func near(a: float, b: float) -> bool: return absf(a - b) < 0.6
## Раскрутить сверло до конца и отпустить. Возвращает, через сколько секунд после выстрела попало.
func drill(s := 1.8) -> float:
	var born := [0.0]; var met := [-1.0]; var seen := func(p: Projectile) -> void: born[0] = duel.time; p.sliced.connect(func(_m: Fighter) -> void: met[0] = duel.time - born[0])
	h.blade_fired.connect(seen, CONNECT_ONE_SHOT); await cast("drill", s); await wait(0.6)
	return met[0]
func _ready() -> void:
	await open(Kit.WIND)
	# карточки встают на клавиши
	for q: Array in [["drill", "DRILL"], ["sweep", "SWEEP"], ["rift", "RIFT"], ["wave", "WAVE"]]:
		var acts := []; var note := func(a: int) -> void: acts.append(Mage.Act.keys()[a])
		h.act_started.connect(note); Kit.put(0, q[0]); h.mana = 100.0; key(KEY_E, true); await wait(0.1); key(KEY_E, false); await wait(1.0); h.act_started.disconnect(note)
		check("карточка «%s» на E даёт %s" % [Kit.SKILLS[q[0]][0], acts], acts == [q[1]] and not Kit.READY.any(func(r: Array) -> bool: return q[0] in r[1]))
	take_hands()
	# взмах
	for q: Array in [[3.5, Balance.SWEEP_DAMAGE], [6.0, 0.0]]:
		await fresh(q[0]); var z0 := f.global_position.z; await cast("sweep"); await wait(0.8)
		check("взмах с %.1f м: урон %.0f, отбросил на %.1f м, маны ушло %.0f" % [q[0], blade(), z0 - f.global_position.z, Balance.SWEEP_COST], near(blade(), q[1]) and own == 0.0)
	await fresh(3.0); turn = Vector3(3.8, 0, 1.6); await wait(0.3); await cast("sweep"); await wait(0.6)
	check("взмах вбок достаёт краем дуги: %.0f" % blade(), near(blade(), Balance.SWEEP_DAMAGE))
	await fresh(3.0); turn = Vector3(0, 0, 9.0); await wait(0.5); await cast("sweep"); await wait(0.6); turn = Vector3.ZERO
	check("взмах не бьёт за спину: %.0f" % blade(), blade() == 0.0)
	await fresh(4.4); f.yaw = 0.0; act = "sweep"; await wait(0.19); act = ""; Projectile.spawn(f, Projectile.Kind.BOLT, 0.0); await wait(0.7)
	check("взмах погасил снаряд и ослаб: %.0f, мне %.0f" % [blade(), own], near(blade(), Balance.SWEEP_DAMAGE * 0.7) and own == 0.0)
	# рассечение
	await fresh(7.0); await cast("rift"); await wait(0.9)
	check("рассечение с 7 м: %.0f" % blade(), near(blade(), 30.0) and own == 0.0)
	await fresh(7.0); await cast("rift", 0.3); f.global_position.z -= 1.2; await wait(0.9)
	check("сошёл с линии: %.0f" % blade(), blade() == 0.0)
	await fresh(7.0); f.global_position.x = 2.6; turn = Vector3(-2.6, 0, 0); await cast("rift", 0.25); await wait(0.9); var side := blade()
	await fresh(7.0); f.global_position.x = 4.0; turn = Vector3(-4.0, 0, 0); await cast("rift", 0.25); await wait(0.9); turn = Vector3.ZERO
	check("линия 6 м: в 2,6 м от середины %.0f, в 4 м %.0f" % [side, blade()], near(side, 30.0) and blade() == 0.0)
	await fresh(14.0); await cast("rift", 0.25); var far_ := [0.0]
	for r in get_tree().get_nodes_in_group("rifts"): far_[0] = (r as Rift).global_position.distance_to(h.global_position)
	check("дальше %.1f м линию не поставить: %.1f" % [Balance.RIFT_REACH, far_[0]], near(far_[0], Balance.RIFT_REACH))
	await fresh(7.0); turn = Vector3(0, 0, 6.8); await cast("rift", 0.25); await wait(0.9); turn = Vector3.ZERO
	check("на своей линии ранит и меня: %.0f" % own, near(own, 30.0))
	await fresh(7.0); fire_at(-2.0); f.global_position.z = -2.0; await wait(0.05); hits.clear(); await cast("rift", 0.25); await wait(0.6)
	check("рассечение по горящей земле горит само: %.0f" % blade(), blade() >= 45.0)
	# волна
	for q: Array in [[7.0, 30.0], [10.0, 0.0]]:
		await fresh(q[0]); await cast("wave"); await wait(0.9)
		check("волна с %.0f м: %.0f" % [q[0], blade()], near(blade(), q[1]))
	await fresh(6.0); f.global_position.x = 1.9; turn = Vector3(-1.9, 0, 0); await cast("wave"); await wait(0.9); turn = Vector3.ZERO
	check("волна шире мага: в 1,9 м от середины %.0f" % blade(), near(blade(), 30.0))
	await fresh(7.0); f.yaw = 0.0; act = "wave"; await wait(0.25); act = ""; for i in 2: Projectile.spawn(f, Projectile.Kind.BOLT, 0.0); await wait(0.06)
	await wait(0.9); check("волна погасила два снаряда и дошла слабее: %.0f, мне %.0f" % [blade(), own], blade() > 13.0 and blade() < 20.0 and own == 0.0)
	# сверло
	await fresh(14.0); var t := await drill(); var paid := Balance.DRILL_COST_FULL
	check("сверло с 14 м: урон %.0f, долетело за %.2f с" % [blade(), t], near(blade(), 50.0) and t < 0.25)
	await fresh(14.0); h.mana = Balance.DRILL_COST_FULL + 0.5; act = "drill"; await wait(1.2); var left := h.mana; act = ""
	var spent := paid + 0.5 - left; var want := lerpf(Balance.DRILL_COST_START, paid, 1.2 * Balance.GALE_PURE / Balance.DRILL_CHARGE) - 1.2 * Balance.MANA_REGEN
	check("за 1,2 с раскрутки ушло %.0f маны, по расчёту %.0f" % [spent, want], near(spent, want))
	await fresh(8.0); await drill(0.5)
	check("недокрученное сверло слабое: %.0f" % blade(), blade() > 11.0 and blade() < 25.0)
	await fresh(8.0); f.shield = true; await drill()
	check("сверло пробило щит: щит %s, урон %.0f" % ["цел" if f.shield else "сломан", blade()], not f.shield and blade() > 5.0)
	for q in 3:
		Rules.pick("drill_pierce", q); await fresh(8.0); f.shield = true; await drill(0.5)
		check("сверло через полсекунды, щит ломает %s: щит %s, урон %.0f" % [["с четверти", "с любого", "с 60 %"][q], "цел" if f.shield else "сломан", blade()], f.shield == (q == 2) and (blade() > 5.0) == (q < 2))
	Rules.use("new")
	await fresh(9.0); f.yaw = 0.0; act = "drill"; await wait(1.72); act = ""; Projectile.spawn(f, Projectile.Kind.BOLT, 0.0); await wait(0.6)
	check("снаряд сверло почти не ослабил: %.0f, мне %.0f" % [blade(), own], blade() > 42.0 and blade() < 50.0 and own == 0.0)
	await fresh(12.0); f.yaw = 0.0; act = "drill"; await wait(1.72); act = ""; var ball := Projectile.spawn(f, Projectile.Kind.FIREBALL, 0.6); await wait(0.6)
	check("фаербол от сверла взорвался, сверло загорелось: %.0f" % blade(), ball == null or not is_instance_valid(ball) or ball.dead); check("и дальше оно горит, но слабее полного горящего: %.0f" % blade(), blade() > 50.0 and blade() < 74.0)
	await fresh(12.0); var w := Vortex.spawn(f, Vector3(0, 0, 1)); w.vel = Vector3.ZERO; w.global_position = Vector3(0.9, 0, 4); await drill()
	check("вихрь сверло не сбил: %.0f" % blade(), near(blade(), 50.0))
	var c0: Vector3 = duel.arena.covers[0]; var out := Vector3(c0.x, 0, c0.z).normalized()
	await fresh(8.0); f.global_position = Vector3(c0.x, 0, c0.z) + out * (c0.y + 1.0); h.global_position = Vector3(c0.x, 0, c0.z) - out * 5.0; await wait(0.3); await drill()
	check("за колонной сверло не достанет: %.0f" % blade(), blade() == 0.0)
	await fresh(1.5); act = "drill"; await wait(0.8); f.yaw = 0.0; h.take_hit(Hit.make(Hit.Kind.PUNCH, 5.0, f, h.chest())); await wait(0.05); act = ""; await wait(0.3)
	check("кулак сбил раскрутку: %.0f" % blade(), blade() == 0.0)
	await fresh(7.0); f.yaw = 0.0; h.yaw = PI; Projectile.spawn(h, Projectile.Kind.DRILL, 1.0); await wait(0.02); f._blow(); await wait(0.4)
	check("порыв в последний миг отводит сверло: %.0f" % blade(), blade() == 0.0)
	var line := ""; for k: String in ["drill", "sweep", "rift", "wave"]: line += "%s %d из %d, " % [k, duel.score.hit[k], duel.score.used[k]]
	check("счёт за бой: " + line, ["drill", "sweep", "rift", "wave"].all(func(k: String) -> bool: return duel.score.hit[k] > 0.0 and duel.score.used[k] > duel.score.hit[k]))
	finish()
