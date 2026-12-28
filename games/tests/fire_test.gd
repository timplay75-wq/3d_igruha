extends "res://tests/bench.gd"
## Режимы и огненные скиллы: цена, урон, размеры, что с ними делают ветер, лёд и камень, всё ли убирается.
## godot --headless --fixed-fps 120 --path . res://tests/fire_test.tscn
const F := Mage.Mode.FIRE; const I := Mage.Mode.ICE; const N := Mage.Mode.NONE
func near(a: float, b: float, by := 0.6) -> bool: return absf(a - b) < by
func _ready() -> void:
	await open(Kit.FIRE)
	take_hands()
	if not OS.get_cmdline_user_args().is_empty():               # только названное: ... fire_test.tscn -- meteor
		for id in OS.get_cmdline_user_args(): await call(id)
		finish(); return
	await modes()
	await sizes()
	await wall()
	await meteor()
	await ring()
	await phoenix()
	finish()
# ------------------------------------------------------------ режимы
func modes() -> void:
	print("режимы")
	await fresh(6.0); await cast("fire_mode")
	check("огненный режим включён, маны %.1f" % h.mana, h.mode == F and near(h.mana, 100.0 - Balance.MODE_COST, 1.0) and h.spell("fire_mode").on())
	h.mana = 40.0; await wait(1.0); check("за секунду вернулось %.1f маны вместо %.1f" % [h.mana - 40.0, Balance.MANA_REGEN], near(h.mana - 40.0, Balance.MANA_REGEN * Balance.MODE_REGEN - Balance.MODE_DRAIN, 0.2))
	var x := Hit.make(Hit.Kind.FIREBALL, 30.0, f, h.chest()); x.stagger = 0.3; h.take_hit(x); await wait(0.5); check("удар режим не сбил", h.mode == F)
	await wait(1.2); var was := h.mana; await cast("ice_mode"); check("ледяной включился и погасил огненный, взял %.1f" % (was - h.mana), h.mode == I and not h.spell("fire_mode").on() and near(was - h.mana, Balance.MODE_COST, 1.0))
	await wait(0.1); was = h.mana; await cast("ice_mode"); check("второе нажатие выключило бесплатно", h.mode == N and h.mana >= was)
	await wait(0.1); h.mana = 5.0; await cast("fire_mode"); check("без маны не включается", h.mode == N and h.mana >= 5.0)
	await wait(0.1); h.mana = 60.0; await cast("fire_mode"); h.mana = 0.0; await wait(0.05); check("мана кончилась, погас сам", h.mode == N)
	h.mana = 100.0; act = "fireball"; await wait(0.5); var c := h.charge; act = ""; var it := h.brain as Hands; var does := it.does
	it.does = func(q: Intent) -> void: does.call(q); q.fireball = true; q.set("fire_mode", true)
	await wait(0.1); check("включается посреди заряда и не сбивает его: %.2f, потом %.2f" % [c, h.charge], h.mode == F and h.act == Mage.Act.CHARGE and h.charge >= c); it.does = does
	await fresh(6.0); check("новый бой выключил", h.mode == N)
	Rules.pick("mode_cost", 1); await cast("fire_mode"); await wait(0.3); check("правило «ничего»: маны %.1f" % h.mana, h.mode == F and h.mana == 100.0); h.set_mode(N); check("  цена словами: %s" % h.spell("fire_mode").price(), h.spell("fire_mode").price() == "маны не стоит")
	Rules.pick("mode_cost", 0); check("  и обычно: %s" % h.spell("fire_mode").price(), h.spell("fire_mode").price() == "12 маны и 5 в секунду")
	Rules.pick("mode_wind", 1); h.set_mode(F); var p := Projectile.spawn(h, Projectile.Kind.BLADE, 0.0); var v := Vortex.spawn(h, Vector3.RIGHT); check("правило «ветер обычный»: разрез и вихрь без огня", not p.lit and v.heat == 0.0); v.spend(); p.queue_free(); Rules.pick("mode_wind", 0)
	Rules.pick("mode_other", 1); check("правило «как в 0.8»: размер льда %.2f, срок %.2f, сила %.2f" % [h.size(Spells.School.ICE), h.lasts(Spells.School.ICE), h.power(Spells.School.ICE)], h.size(Spells.School.ICE) == 0.75 and h.lasts(Spells.School.ICE) == 0.65 and h.power(Spells.School.ICE) == 0.7 and h.pace(Spells.School.ICE) == 1.0); Rules.pick("mode_other", 0)
	Rules.use("new")
## Прежние огненные скиллы в режимах: шире или уже, дольше или короче, и бьют ровно там, где нарисовано.
func sizes() -> void:
	print("размеры прежнего огня")
	for q: Array in [[N, 1.0, 1.0, 1.0], [F, Balance.MODE_WIDE, 1.0, Balance.MODE_BLAST], [I, Balance.MODE_NARROW, Balance.MODE_SHORT, Balance.MODE_NARROW]]:
		var who: String = Mage.Mode.keys()[q[0]]; var w: float = q[1]; var wide: float = q[3]
		await fresh(9.0); h.set_mode(q[0]); var z := FirePillar.spawn(h, f.global_position + Vector3(Balance.PILLAR_RADIUS * wide + 0.12, 0, 0)); await wait(Balance.PILLAR_DELAY + 0.05)
		var at_edge := got(Hit.Kind.PILLAR); hits.clear(); var left := z.time_left()
		check("%s: столб радиусом %.2f у края бьёт на %.1f, земля горит %.2f с" % [who, z.radius, at_edge, left + 0.05], near(z.radius, Balance.PILLAR_RADIUS * wide, 0.01) and at_edge > 15.0 and near(left, Balance.PILLAR_BURN_TIME * q[2], 0.1))
		await fresh(9.0); h.set_mode(q[0]); z = FirePillar.spawn(h, f.global_position + Vector3(Balance.PILLAR_RADIUS * wide + 0.35, 0, 0)); await wait(Balance.PILLAR_DELAY + 0.05); check("  чуть дальше не достал", got(Hit.Kind.PILLAR) == 0.0)
		# мана-снаряд насквозь через середину сгорает, по краю проходит
		await fresh(9.0); h.set_mode(q[0]); z = FirePillar.spawn(h, Vector3(0, 0, 3)); z.age = Balance.PILLAR_DELAY; await wait(0.05); var a := Vector3(0, 1, 6.5); var b := Vector3(0, 1, -0.5); var off := Vector3(z.radius * 0.95, 0, 0)
		check("  снаряд через середину сгорит, по краю пройдёт", Combat.burns_bolt(h, a, b) and not Combat.burns_bolt(h, a + off, b + off))
		await fresh(9.0); h.set_mode(q[0]); var ball := Projectile.spawn(h, Projectile.Kind.FIREBALL, 1.0); var r := Balance.FIREBALL_BLAST_MAX * wide
		check("  фаербол: шар %.2f, взрыв %.2f м" % [ball.radius, ball.blast()], near(ball.radius, Balance.FIREBALL_RADIUS_MAX * w, 0.01) and near(ball.blast(), r, 0.01)); ball.queue_free()
		for k: Array in [[r + 0.25, true], [r + 0.55, false]]:
			await fresh(9.0); h.set_mode(q[0]); hits.clear(); ball = Projectile.spawn(h, Projectile.Kind.FIREBALL, 1.0); ball.global_position = f.chest() + Vector3(k[0], 0, 0); ball._burst(Vector3.UP, null)
			check("  взрыв в %.2f м от врага: %.1f" % [k[0], got(Hit.Kind.FIREBALL)], (got(Hit.Kind.FIREBALL) > 0.0) == k[1])
		for k: Array in [[Balance.FLAME_RANGE * w + 0.3, true], [Balance.FLAME_RANGE * w + 0.6, false]]:
			await fresh(k[0]); h.set_mode(q[0]); act = "flame"; await wait(0.6); act = ""
			check("  огнемёт на %.2f м: %.1f" % [k[0], got(Hit.Kind.FLAME)], (got(Hit.Kind.FLAME) > 1.0) == k[1]); await wait(0.3)
	h.set_mode(N)
# ------------------------------------------------------------ стена огня
func burning() -> Array[Burning]:
	var out: Array[Burning] = []
	for q in Combat.fields(h): if q is Burning: out.append(q as Burning)
	return out
## Положить стену сразу, без каста, и дождаться, пока она догорит до нужного возраста.
func lay(z: float, old := 0.0) -> Burning:
	h.spell("fire_wall").call("_lay", Vector3(0, 0, z)); var w: Burning = burning()[-1]; w.age = old; return w
func wall() -> void:
	print("стена огня")
	await fresh(6.0); hits.clear(); await cast("fire_wall"); await wait(Balance.FIREWALL_CAST + Balance.FIREWALL_DELAY - 0.12)
	check("стоит %.0f, метка лежит, огня ещё нет" % (100.0 - h.mana + Balance.MANA_REGEN * 0.94), burning().size() == 1 and got(Hit.Kind.FLAME) == 0.0 and near(100.0 - h.mana, Balance.FIREWALL_COST - Balance.MANA_REGEN * 0.94, 1.5))
	var w := burning()[0]; var long := w.a.distance_to(w.b); check("  полоса %.2f м поперёк прицела" % long, near(long, Balance.FIREWALL_LONG, 0.1) and absf((w.b - w.a).normalized().z) < 0.02)
	await wait(0.2); check("  вспыхнула: %.1f, горит" % got(Hit.Kind.FLAME), near(got(Hit.Kind.FLAME), Balance.FIREWALL_DAMAGE, 0.1) and f.burn_left > 0.0)
	hits.clear(); await wait(1.0); check("  за секунду %.1f" % got(Hit.Kind.FLAME), near(got(Hit.Kind.FLAME), Balance.FIREWALL_DPS, 3.1))
	f.global_position = Vector3(0, 0, -2 + Balance.FIREWALL_HALF + 0.6); await wait(0.1); hits.clear(); await wait(0.6); check("  на шаг в сторону уже не жжёт", got(Hit.Kind.FLAME) == 0.0)
	await wait(Balance.FIREWALL_BURN); check("  догорела и пропала", burning().is_empty())
	# дальше девяти метров не ставится, за край арены и сквозь колонну не идёт
	await fresh(12.0); h.spell("fire_wall").call("_lay", h.spell("fire_wall").ground(Balance.FIREWALL_REACH)); w = burning()[-1]; check("дальше %.1f м от себя не легла" % w.global_position.distance_to(h.global_position), near(w.global_position.distance_to(h.global_position), Balance.FIREWALL_REACH, 0.05))
	await fresh(6.0); h.global_position = Vector3(0, 0, 0); h.spell("fire_wall").call("_lay", Vector3(9.0, 0, 9.0)); w = burning()[-1]; check("у края арены концы внутри: %.2f и %.2f" % [w.a.length(), w.b.length()], w.a.length() <= Combat.ARENA_RADIUS + 0.01 and w.b.length() <= Combat.ARENA_RADIUS + 0.01)
	var c: Vector3 = duel.arena.covers[0]; var at := Vector3(c.x, 0, c.z); await fresh(6.0); h.global_position = at + Vector3(c.y + 1.2, 0, 4); h.spell("fire_wall").call("_lay", at + Vector3(c.y + 1.2, 0, 0)); w = burning()[-1]
	check("колонна её прерывает: %.2f и %.2f м" % [w.global_position.distance_to(w.a), w.global_position.distance_to(w.b)], w.a.distance_to(w.b) < Balance.FIREWALL_LONG - 1.0 and w.a.distance_to(at) > c.y * 0.7 and w.b.distance_to(at) > c.y * 0.7)
	await fresh(6.0); h.global_position = at + Vector3(0, 0, 4); h.spell("fire_wall").call("_lay", at); w = burning()[-1]; check("прицел в колонне: встала перед ней", w.global_position.z > at.z + c.y * 0.8 and w.a.distance_to(w.b) > 5.0)
	# что она делает с летящим
	await fresh(8.0); w = lay(2.0, 1.0); hits.clear(); await cast("bolt"); await wait(0.7); check("мана-снаряд сгорел", got(Hit.Kind.BOLT) == 0.0)
	Projectile.shard(h, "icicle", {vel = Vector3(0, 0, -20), radius = 0.15, life = 1.0, damage = 9.0, school = Spells.School.ICE}); await wait(0.6); check("сосулька сгорела", got(Hit.Kind.ICE) == 0.0)
	Rules.pick("fw_bolts", 1); await cast("bolt"); await wait(0.6); check("правило «пролетают»: снаряд долетел", got(Hit.Kind.BOLT) > 0.0); Rules.pick("fw_bolts", 0)
	await fresh(8.0); w = lay(2.0, 1.0); hits.clear(); act = "fireball"; await wait(0.5); act = ""; await wait(0.9); check("фаербол пролетел: %.1f" % got(Hit.Kind.FIREBALL), got(Hit.Kind.FIREBALL) > 10.0)
	await fresh(4.0); w = lay(0.5, 1.0); hits.clear(); await cast("blade"); await wait(0.4); check("разрез сквозь неё загорелся: %.1f" % got(Hit.Kind.BLADE), near(got(Hit.Kind.BLADE), Balance.BLADE_DAMAGE * Balance.BLADE_LIT, 0.2) and f.burn_left > 0.0)
	# порыв и холод
	Rules.pick("ground_fan", 1); await fresh(5.0); w = lay(1.0, 1.0); var was := w.left(); hits.clear(); await cast("gust"); await wait(0.5); Rules.use("new"); check("порыв погнал волну: %.1f в трёх метрах за стеной, осталось гореть %.1f вместо %.1f" % [got(Hit.Kind.FLAME), w.left(), was - 0.56], near(got(Hit.Kind.FLAME), Balance.FAN_WAVE, 0.1) and near(was - w.left(), Balance.FAN_EATS + 0.56, 0.1) and own == 0.0)
	await fresh(9.0); w = lay(3.0, 1.0); hits.clear(); w.blow(Vector3(0, 0, -1), h); await wait(0.5); check("  в пяти метрах волны уже нет", got(Hit.Kind.FLAME) == 0.0)
	await fresh(8.0); w = lay(2.0, 1.0); was = w.left(); Combat.cool(h, Vector3(-1, 0, 2), Vector3(1, 0, 2), 0.3, 1.0, f); check("холод отнял %.1f с" % (was - w.left()), near(was - w.left(), Balance.ICE_EATS_FIRE, 0.05)); Combat.cool(h, Vector3(0, 0, 2), Vector3(0, 0, 2), 0.3, 1.0, f); await wait(0.1); check("  второй раз погасил", burning().is_empty())
	# честность: своя жжёт хозяина, каст тики не сбивают, а вспышка сбивает
	await fresh(8.0); w = lay(6.0, 1.0); own = 0.0; act = "fireball"; await wait(0.9); check("своя жжёт хозяина: %.1f, а каст не сбит" % own, own > 6.0 and h.act == Mage.Act.CHARGE); act = ""
	await fresh(8.0); w = lay(6.0); act = "fireball"; await wait(Balance.FIREWALL_DELAY - 0.1); var before := h.act == Mage.Act.CHARGE; await wait(0.15); check("вспышка каст сбивает", before and h.act != Mage.Act.CHARGE); act = ""
	await fresh(8.0); var mana := h.mana; await cast("fire_wall"); await wait(0.15); var x := Hit.make(Hit.Kind.BOLT, 9.0, f, h.chest()); h.take_hit(x); await wait(0.6); check("сбитый каст ничего не поставил", burning().is_empty() and h.mana < mana)
	# режимы: шире и дольше или уже и короче
	for q: Array in [[F, Balance.MODE_WIDE, 1.0], [I, Balance.MODE_NARROW, Balance.MODE_SHORT]]:
		await fresh(8.0); h.set_mode(q[0]); w = lay(2.0); check("%s: %.2f на %.2f м, горит %.2f с" % [Mage.Mode.keys()[q[0]], w.a.distance_to(w.b), w.wide * 2.0, w.burn], near(w.a.distance_to(w.b), Balance.FIREWALL_LONG * q[1], 0.1) and near(w.wide, Balance.FIREWALL_HALF * q[1], 0.01) and near(w.burn, Balance.FIREWALL_BURN * q[2], 0.01))
	# враг обходит, а в счёт идёт одно попадание
	await fresh(8.0); w = lay(0.0, 1.0); check("враг видит: идти в огонь %.1f, стоять рядом %.1f, внутри %.1f" % [w.danger(Vector3(0, 0, -2), Vector3(0, 0, 4.6), 0.4), w.danger(Vector3(0, 0, -2), Vector3.ZERO, 0.4), w.danger(Vector3(0, 0, 0.1), Vector3.ZERO, 0.4)], w.danger(Vector3(0, 0, -2), Vector3(0, 0, 4.6), 0.4) > 3.0 and w.danger(Vector3(0, 0, -2), Vector3.ZERO, 0.4) == 0.0 and w.danger(Vector3(0, 0, 0.1), Vector3.ZERO, 0.4) > 3.0)
	await fresh(6.0); var sc := Score.new(h); sc.watch(f); await cast("fire_wall"); await wait(2.4); check("в счёте %s" % sc.words("fire_wall"), sc.words("fire_wall") == "1 из 1" and sc.damage > 20.0)
# ------------------------------------------------------------ метеор
## Дать врагу настоящую голову, которая только уворачивается.
func dodger(level: int) -> void:
	var b := AIBrain.new(); f.set_brain(b); b.covers = duel.arena.covers; b.fight(h, AILevel.get_level(level)); b.drill = AIBrain.Drill.DODGE; b.restart()
## Сколько раз из n враг этого уровня получил от скилла меньше limit.
func escapes(id: String, level: int, n: int, limit: float, dist: float, long: float, pause := 0.4) -> int:
	var out := 0
	for i in n:
		await fresh(dist); dodger(level); await wait(pause); hits.clear(); await cast(id); await wait(long)
		if hits.values().reduce(func(a: float, b: float) -> float: return a + b, 0.0) < limit: out += 1
	f.set_brain(Brain.new()); await wait(0.1); return out
func meteor() -> void:
	print("метеор")
	var total := Balance.METEOR_CAST + Balance.METEOR_FALL
	await fresh(7.0); hits.clear(); await cast("meteor"); await wait(Balance.METEOR_CAST + 0.05); var z := Combat.fields(h)[0] as MeteorFall
	check("стоит %.0f (осталось %.1f), метка радиусом %.1f лежит" % [Balance.METEOR_COST, h.mana, z.radius], near(h.mana, 100.0 - Balance.METEOR_COST + Balance.MANA_REGEN * (Balance.METEOR_CAST + 0.1), 1.0) and near(z.radius, Balance.METEOR_RADIUS, 0.01))
	check("  враг знает: удар через %.2f с, стоять опасно %.1f, уходить туда %s" % [z.strikes_in(), z.danger(f.global_position, Vector3.ZERO, 0.4), z.way_out(z.global_position + Vector3(1, 0, 0))], near(z.strikes_in(), Balance.METEOR_FALL, 0.1) and z.danger(f.global_position, Vector3.ZERO, 0.4) > 5.0 and z.way_out(z.global_position + Vector3(1, 0, 0)).x > 0.9 and z.danger(z.global_position + Vector3(4.5, 0, 0), Vector3.ZERO, 0.4) == 0.0)
	await wait(Balance.METEOR_FALL - 0.2); check("  пока летит, не бьёт", got(Hit.Kind.FIREBALL) == 0.0)
	await wait(0.2); check("  в середине %.1f, горит, отбросило" % got(Hit.Kind.FIREBALL), near(got(Hit.Kind.FIREBALL), Balance.METEOR_DAMAGE, 0.5) and f.burn_left > 0.0)
	hits.clear(); f.global_position = z.global_position + Vector3(1.0, 0, 0); await wait(1.0); check("  земля жжёт %.1f за секунду" % got(Hit.Kind.FLAME), near(got(Hit.Kind.FLAME), Balance.METEOR_DPS, 3.6))
	f.global_position = z.global_position + Vector3(Balance.METEOR_BURN_RADIUS + 0.6, 0, 0); await wait(0.1); hits.clear(); await wait(0.5); check("  а рядом уже нет", got(Hit.Kind.FLAME) == 0.0)
	await wait(Balance.METEOR_BURN); check("  и всё убралось", Combat.fields(h).is_empty())
	for q: Array in [[Balance.METEOR_RADIUS + 0.2, true], [Balance.METEOR_RADIUS + 0.7, false]]:
		await fresh(7.0); hits.clear(); z = MeteorFall.call_down(h, "meteor", f.global_position + Vector3(q[0], 0, 0)); await wait(Balance.METEOR_FALL + 0.05); check("в %.1f м от середины: %.1f" % [q[0], got(Hit.Kind.FIREBALL)], near(got(Hit.Kind.FIREBALL), Balance.METEOR_DAMAGE * Balance.METEOR_EDGE if q[1] else 0.0, 3.0))
	# камень прикрывает, щит нет
	var c: Vector3 = duel.arena.covers[0]; var at := Vector3(c.x, 0, c.z); await fresh(7.0); f.global_position = at + Vector3(0, 0, c.y + 0.5); h.global_position = at + Vector3(0, 0, 8); hits.clear(); MeteorFall.call_down(h, "meteor", at - Vector3(0, 0, c.y + 0.6)); await wait(Balance.METEOR_FALL + 0.1); check("за колонной не достал", got(Hit.Kind.FIREBALL) == 0.0)
	await fresh(7.0); f.shield = true; hits.clear(); MeteorFall.call_down(h, "meteor", f.global_position); await wait(Balance.METEOR_FALL + 0.05); check("щит сломал и достал на %.1f" % got(Hit.Kind.FIREBALL), not f.shield and got(Hit.Kind.FIREBALL) > 10.0)
	# вихрь взрывает, лёд сносит, свой бьёт и хозяина
	await fresh(9.0); var v := Vortex.spawn(h, Vector3.RIGHT); v.global_position = Vector3(3, 0, 0); v.vel = Vector3(0.01, 0, 0); MeteorFall.call_down(h, "meteor", Vector3(3, 0, 1)); await wait(Balance.METEOR_FALL + 0.05); check("вихрь под ним заряжен", v.fuse >= 0.0); await wait(0.5); check("  и рванул", v.over)
	await fresh(7.0); own = 0.0; MeteorFall.call_down(h, "meteor", h.global_position); await wait(Balance.METEOR_FALL + 0.05); check("свой бьёт хозяина: %.1f" % own, near(own, Balance.METEOR_DAMAGE, 1.5))
	# сбить можно только каст
	await fresh(7.0); await cast("meteor"); await wait(0.5); var x := Hit.make(Hit.Kind.BOLT, 9.0, f, h.chest()); h.take_hit(x); await wait(0.8); check("сбитый каст никого не позвал", Combat.fields(h).is_empty())
	await fresh(7.0); hits.clear(); await cast("meteor"); await wait(Balance.METEOR_CAST + 0.1); x = Hit.make(Hit.Kind.BOLT, 9.0, f, h.chest()); x.stagger = 0.3; h.take_hit(x); await wait(Balance.METEOR_FALL); check("а летящий уже не остановить", got(Hit.Kind.FIREBALL) > 40.0)
	await fresh(18.0); h.global_position = Vector3(0, 0, 11.5); await cast("meteor"); await wait(Balance.METEOR_CAST + 0.1); check("дальше %.1f м не достаёт" % Combat.fields(h)[0].global_position.distance_to(h.global_position), near(Combat.fields(h)[0].global_position.distance_to(h.global_position), minf(Balance.METEOR_REACH, 13.5), 0.1))
	# режимы
	for q: Array in [[F, Balance.MODE_BLAST, 1.0, Balance.MODE_STRONG], [I, Balance.MODE_NARROW, Balance.MODE_SHORT, Balance.MODE_WEAK]]:
		await fresh(7.0); h.set_mode(q[0]); hits.clear(); z = MeteorFall.call_down(h, "meteor", f.global_position); await wait(Balance.METEOR_FALL + 0.02); var b := burning(); check("%s: взрыв %.2f м на %.1f, земля %.2f м горит %.2f с" % [Mage.Mode.keys()[q[0]], z.radius, got(Hit.Kind.FIREBALL), b[0].wide, b[0].burn], near(z.radius, Balance.METEOR_RADIUS * q[1], 0.01) and near(got(Hit.Kind.FIREBALL), Balance.METEOR_DAMAGE * q[3], 0.5) and near(b[0].wide, Balance.METEOR_BURN_RADIUS * h.size(Spells.School.FIRE), 0.01) and near(b[0].burn, Balance.METEOR_BURN * q[2], 0.01))
	await fresh(7.0); var sc := Score.new(h); sc.watch(f); await cast("meteor"); await wait(total + 1.5); check("в счёте %s" % sc.words("meteor"), sc.words("meteor") == "1 из 1")
	var n: Array[int] = []
	for level in [1, 2, 3]: n.append(await escapes("meteor", level, 10, 1.0, 7.0, total + 0.1))
	check("ушли из-под него невредимыми: ученик %d, боевой маг %d, архимаг %d из 10" % n, n[2] >= 7 and n[0] <= n[2])
# ------------------------------------------------------------ огненное кольцо
## Лёд для проверок: только считает, сколько жара до него дошло.
class Ice extends Field:
	var got := 0.0
	func cold() -> bool: return true
	func covers(a: Vector3, b: Vector3, w: float) -> bool: return gap(global_position, a, b) < w + 0.5
	func warm(k: float, _who: Mage) -> void: got += k
func ring() -> void:
	print("огненное кольцо")
	var near_ := func(d: float) -> float: return lerpf(Balance.FIRERING_DAMAGE, Balance.FIRERING_EDGE, maxf(0.0, d - Balance.BODY_RADIUS) / Balance.FIRERING_RADIUS)
	await fresh(1.6); await cast("fire_ring", Balance.FIRERING_CAST - 0.05); var z := Combat.fields(h)[0] as RingWave
	check("стоит %.0f, на земле видно, что достанет на %.1f м; пока присел, не бьёт и сам стоит" % [Balance.FIRERING_COST, z.radius], near(h.mana, 100.0 - Balance.FIRERING_COST + Balance.MANA_REGEN * 0.4, 1.0) and near(z.radius, Balance.FIRERING_RADIUS, 0.01) and got(Hit.Kind.PILLAR) == 0.0 and h.move_mult() == 0.0)
	await wait(0.2); check("  вплотную %.1f, горит, каст бы сбило" % got(Hit.Kind.PILLAR), near(got(Hit.Kind.PILLAR), near_.call(1.6), 0.1) and f.burn_left > 0.0 and f.act == Mage.Act.STAGGER)
	await wait(0.6); check("  отлетел на %.2f м, второй раз не задело" % (h.global_position.distance_to(f.global_position) - 1.6), near(h.global_position.distance_to(f.global_position) - 1.6, 1.2, 0.35) and near(got(Hit.Kind.PILLAR), near_.call(1.6), 0.1))
	await wait(1.5); check("  и всё убралось", Combat.fields(h).is_empty() and own == 0.0)
	for q: Array in [[4.0, true], [5.5, true], [6.1, false]]:
		await fresh(q[0]); await cast("fire_ring"); await wait(Balance.FIRERING_CAST + (q[0] - Balance.BODY_RADIUS) / Balance.FIRERING_SPEED - 0.09); var early := got(Hit.Kind.PILLAR); await wait(0.12)
		check("в %.1f м: %.1f, и не раньше, чем добежит" % [q[0], got(Hit.Kind.PILLAR)], early == 0.0 and near(got(Hit.Kind.PILLAR), near_.call(q[0]) if q[1] else 0.0, 0.2))
	var c: Vector3 = duel.arena.covers[0]; var at := Vector3(c.x, 0, c.z); await fresh(3.0); f.global_position = at + Vector3(0, 0, -c.y - 0.5); h.global_position = at + Vector3(0, 0, c.y + 0.6); hits.clear(); await cast("fire_ring"); await wait(1.2); check("за колонной не достало (до мага %.1f м)" % h.global_position.distance_to(f.global_position), got(Hit.Kind.PILLAR) == 0.0)
	Rules.pick("shield_more", 1); await fresh(2.0); f.shield = true; await cast("fire_ring"); await wait(0.7); check("правило «как было»: щит удержал, маны осталось %.0f" % f.mana, f.shield and got(Hit.Kind.PILLAR) == 0.0)
	Rules.pick("shield_more", 0); await fresh(2.0); f.shield = true; await cast("fire_ring"); await wait(0.7); check("правило «ломается»: щита нет, прошло %.1f" % got(Hit.Kind.PILLAR), not f.shield and got(Hit.Kind.PILLAR) > 3.0); Rules.use("new")
	await fresh(9.0); var v := Vortex.spawn(h, Vector3.RIGHT); v.global_position = h.global_position + Vector3(3, 0, 0); v.vel = Vector3(0.01, 0, 0); var ice := Ice.new(); ice.place(f, "", h.global_position + Vector3(0, 0, -3)); var far := Ice.new(); far.place(f, "", h.global_position + Vector3(0, 0, -7.5))
	await cast("fire_ring"); await wait(1.0); check("вихрь рядом загорелся (жар %.1f), лёд получил жара %.1f, дальний %.1f" % [v.heat, ice.got, far.got], v.heat > 0.9 and near(ice.got, Balance.FIRERING_HEAT, 0.01) and far.got == 0.0)
	await fresh(1.6); await cast("fire_ring"); await wait(0.15); var x := Hit.make(Hit.Kind.BOLT, 9.0, f, h.chest()); h.take_hit(x); await wait(0.8); check("сбили, пока присел: вала нет, метка пропала", got(Hit.Kind.PILLAR) == 0.0 and Combat.fields(h).is_empty())
	for q: Array in [[F, Balance.MODE_WIDE, Balance.MODE_STRONG], [I, Balance.MODE_NARROW, Balance.MODE_WEAK]]:
		await fresh(1.6); h.set_mode(q[0]); await cast("fire_ring"); await wait(0.2); z = Combat.fields(h)[0]; var r := z.radius; await wait(0.65); check("%s: достаёт на %.2f м, вплотную %.1f" % [Mage.Mode.keys()[q[0]], r, got(Hit.Kind.PILLAR)], near(r, Balance.FIRERING_RADIUS * q[1], 0.01) and near(got(Hit.Kind.PILLAR), near_.call(1.6) * q[2], 0.5))
	# рыцари обступили
	await fresh(9.0); var sc := Score.new(h); var pain := {}; var round := [man(0), man(1), man(2)]
	for i in 3:
		var k: Knight = round[i]; k.appear(true); k.reset(h.global_position + Vector3(sin(i * 2.1), 0, cos(i * 2.1)) * 1.6, h.global_position); k.control = true; sc.watch(k); pain[k] = 0.0; k.hurt.connect(func(_x: Hit, d: float) -> void: pain[k] += d)
		var b := Hands.new(); b.does = func(it: Intent) -> void: it.aim = h.chest(); it.chop = act == "fire_ring"
		k.set_brain(b)
	var shoved := round.map(func(k: Knight) -> float: return k.global_position.distance_to(h.global_position)); await cast("fire_ring", 0.1); await wait(0.4); var broken := round.filter(func(k: Knight) -> bool: return k.act == Knight.Act.STAGGER).size(); await wait(0.7)
	for i in 3: shoved[i] = round[i].global_position.distance_to(h.global_position) - shoved[i]
	check("троих рыцарей оглушило (%d), отбросило на %.1f м, им по %.0f, мне %.0f" % [broken, shoved.min(), pain.values().min(), own], broken == 3 and shoved.min() > 0.9 and pain.values().min() > 17.0 and own == 0.0)
	check("в счёте %s, хотя задело троих" % sc.words("fire_ring"), sc.words("fire_ring") == "1 из 1")
	for k: Knight in round: k.set_brain(KnightBrain.new()); k.appear(false)
	var far_ := await escapes("fire_ring", 3, 10, 1.0, 4.4, 1.2); var close := await escapes("fire_ring", 3, 10, 1.0, 1.1, 1.2, 0.0)
	check("архимаг с четырёх метров ушёл %d раз из 10, вплотную %d" % [far_, close], far_ >= 5 and close < far_ and close <= 5)
# ------------------------------------------------------------ жар феникса
## Полёт от нажатия до приземления.
func fly() -> void: await cast("phoenix"); await wait(Balance.PHOENIX_CAST + Balance.PHOENIX_TIME + 0.04)
func bodies() -> bool: return h.collision_layer == Combat.LAYER_BODY and h.collision_mask == (Combat.LAYER_WORLD | Combat.LAYER_LOW | Combat.LAYER_BODY)
func phoenix() -> void:
	print("жар феникса")
	await fresh(3.5); var at := h.global_position; var foe_at := f.global_position; var dash := h.dash_charges; await cast("phoenix", Balance.PHOENIX_CAST - 0.03)
	check("стоит %.0f, пока раскрывает крылья, стоит на месте" % Balance.PHOENIX_COST, near(h.mana, 100.0 - Balance.PHOENIX_COST + Balance.MANA_REGEN * 0.15, 1.0) and h.global_position.distance_to(at) < 0.05 and got(Hit.Kind.PILLAR) == 0.0)
	await wait(Balance.PHOENIX_TIME + 0.12); var far := h.global_position.distance_to(at); var z := burning()[0]
	check("  пролетел %.2f м сквозь врага: %.1f, горит, сбит, заряды рывка целы" % [far, got(Hit.Kind.PILLAR)], near(far, Balance.PHOENIX_FAR, 0.3) and near(got(Hit.Kind.PILLAR), Balance.PHOENIX_DAMAGE, 0.1) and f.burn_left > 0.0 and h.dash_charges >= dash)
	check("  след %.2f м шириной %.2f, кончается в %.2f м за спиной, и тело снова твёрдое" % [z.a.distance_to(z.b), z.wide * 2.0, z.b.distance_to(h.global_position)], near(z.a.distance_to(z.b), far - Balance.PHOENIX_BEHIND, 0.1) and near(z.wide, Balance.PHOENIX_HALF, 0.01) and bodies())
	f.reset(foe_at, at); f.control = true; hits.clear(); own = 0.0; await wait(1.0); check("  след жжёт %.1f за секунду, хозяина за ним не трогает" % got(Hit.Kind.FLAME), near(got(Hit.Kind.FLAME), Balance.PHOENIX_DPS, 2.6) and own == 0.0 and z.hot())
	f.reset(foe_at + Vector3(1.1, 0, 0), at); f.control = true; await wait(0.1); hits.clear(); await wait(0.4); check("  в метре сбоку уже не жжёт", got(Hit.Kind.FLAME) == 0.0)
	await wait(Balance.PHOENIX_TRAIL - 1.2); check("  и через %.1f с погас" % Balance.PHOENIX_TRAIL, Combat.fields(h).is_empty())
	for q: Array in [[0.8, true], [1.15, false]]: await fresh(3.5); turn = Vector3(q[0], 0, 0); await wait(0.15); hits.clear(); await fly(); turn = Vector3.ZERO; check("в %.2f м от пути: %.0f" % [q[0], got(Hit.Kind.PILLAR)], (got(Hit.Kind.PILLAR) > 0.0) == q[1])
	# камень
	var c: Vector3 = duel.arena.covers[0]; var stone := Vector3(c.x, 0, c.z); await fresh(3.5); h.global_position = stone + Vector3(0, 0, c.y + 2.5); f.global_position = stone - Vector3(0, 0, c.y + 1.0); await wait(0.15); hits.clear(); await fly()
	check("колонна остановила в %.2f м от себя, за ней никого не задело" % (h.global_position.distance_to(stone) - c.y), h.global_position.z > stone.z + c.y and got(Hit.Kind.PILLAR) == 0.0 and bodies())
	await fresh(3.5); h.global_position = Vector3(0, 0, 10.5); f.global_position = Vector3(0, 0, 13.0); await wait(0.15); await fly(); check("за край арены не вылетел: %.2f м от середины" % h.global_position.length(), h.global_position.length() < 13.9)
	# сбивается, не бессмертен
	await fresh(6.0); at = h.global_position; await cast("phoenix"); await wait(0.05); h.take_hit(Hit.make(Hit.Kind.BOLT, 9.0, f, h.chest())); await wait(0.5); check("сбили в замахе: никуда не полетел", h.global_position.distance_to(at) < 0.4 and burning().is_empty() and bodies())
	await fresh(6.0); at = h.global_position; await cast("phoenix"); await wait(Balance.PHOENIX_CAST + 0.04); h.take_hit(Hit.make(Hit.Kind.BOLT, 9.0, f, h.chest())); await wait(0.3); far = h.global_position.distance_to(at); check("сбили в полёте: упал через %.1f м, тело твёрдое" % far, far > 1.0 and far < 5.5 and bodies() and h.hp < 100.0)
	await fresh(9.0); own = 0.0; Projectile.spawn(f, Projectile.Kind.BOLT, 0.0); await wait(0.02); await cast("phoenix"); await wait(0.4); check("встречный мана-снаряд в полёте попадает: %.0f" % own, own >= 9.0)
	await fresh(6.0); await cast("phoenix"); await wait(Balance.PHOENIX_CAST + 0.04); h.take_hit(Hit.make(Hit.Kind.BOLT, 500.0, f, h.chest())); await wait(0.1); check("погиб в полёте: лежит и никого не держит", not h.alive() and h.collision_layer == 0)
	await fresh(6.0); at = h.global_position; h.bound_left = 1.0; await cast("phoenix"); await wait(0.7); check("ноги примёрзли: не взлетает, и мана цела (%.0f)" % h.mana, h.global_position.distance_to(at) < 0.05 and h.mana > 99.0)
	Rules.pick("px_dash", 1); await fresh(6.0); h.dash_charges = 2.0; await fly(); var left := h.dash_charges; h.dash_charges = 0.0; at = h.global_position; h.mana = 100.0; await cast("phoenix"); await wait(0.5); check("правило «тратит рывок»: осталось %.1f, без зарядов не взлетел" % left, left < 1.6 and h.global_position.distance_to(at) < 0.05); Rules.pick("px_dash", 0)
	# огонь для ветра и льда
	await fresh(9.0); var v := Vortex.spawn(f, Vector3.RIGHT); v.global_position = h.global_position + Vector3(0.6, 0, -3); v.vel = Vector3(0.01, 0, 0); var ice := Ice.new(); ice.place(f, "", h.global_position + Vector3(0, 0, -5)); await fly(); check("вихрь на пути загорелся (жар %.1f), лёд получил жара %.1f" % [v.heat, ice.got], v.heat > 0.4 and near(ice.got, Balance.PHOENIX_HEAT, 0.2))
	for q: Array in [[F, Balance.MODE_WIDE, 1.0, Balance.MODE_STRONG], [I, Balance.MODE_NARROW, Balance.MODE_SHORT, Balance.MODE_WEAK]]:
		await fresh(3.5); h.set_mode(q[0]); await fly(); z = burning()[0]; check("%s: %.0f урона, след шириной %.2f на %.2f с" % [Mage.Mode.keys()[q[0]], got(Hit.Kind.PILLAR), z.wide * 2.0, z.burn - Balance.PHOENIX_TIME], near(got(Hit.Kind.PILLAR), Balance.PHOENIX_DAMAGE * q[3], 0.1) and near(z.wide, Balance.PHOENIX_HALF * q[1], 0.01) and near(z.burn - Balance.PHOENIX_TIME, Balance.PHOENIX_TRAIL * q[2], 0.01))
	# сквозь двоих рыцарей, второй стоит ровно там, где маг приземлится
	await fresh(9.0); var sc := Score.new(h); var pain := {}; var two := [man(0), man(1)]
	for i in 2:
		var k: Knight = two[i]; k.appear(true); k.reset(h.global_position + Vector3(0.1, 0, [-3.0, -7.05][i]), h.global_position); k.control = true; k.set_brain(Brain.new()); sc.watch(k); pain[k] = 0.0; k.hurt.connect(func(x: Hit, d: float) -> void: if x.kind == Hit.Kind.PILLAR: pain[k] += d)
	await fly(); var apart: Vector3 = two[1].global_position - h.global_position; await wait(0.35)
	check("пронзил обоих рыцарей по %.0f, в счёте %s; приземлился на второго и разошёлся: было %.2f м, стало %.2f" % [pain.values().min(), sc.words("phoenix"), apart.length(), two[1].global_position.distance_to(h.global_position)], pain.values().min() >= Balance.PHOENIX_DAMAGE - 0.1 and sc.words("phoenix") == "1 из 1" and two[1].global_position.distance_to(h.global_position) > 0.6)
	for k: Knight in two: k.set_brain(KnightBrain.new()); k.appear(false)
	await wait(0.6); check("перьев и крыльев не осталось", h.visual().find_children("*", "", true, false).filter(func(n: Node) -> bool: return n is FireFx.Bird).is_empty())
