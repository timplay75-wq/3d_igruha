extends "res://tests/foes_test.gd"
## Копейщики, молотобоец, сильный лучник и воры: чем бьют, что их сбивает, от чего открыты. Без картинки.
## godot --headless --fixed-fps 120 --path . res://tests/new_foes_test.tscn -- [part=spear|hammer|marksman|thief|goblin|stone|hob|orc|bigs|tight|shaman|aid|heads]
func _ready() -> void:
	for s in OS.get_cmdline_user_args(): if s.begins_with("part="): part = s.substr(5)
	await open(Kit.FIRE)
	f.set_brain(AIBrain.new()); crew(0, 1); duel.start(); await wait(1.7)
	duel.squad.set_physics_process(false); duel.knights[0].appear(false); duel.set_physics_process(false); duel.set_process(false)
	var hh := Hands.new(); hh.does = func(it: Intent) -> void:
		it.aim = k.chest() + turn; it.ground = k.global_position + turn
		if act != "": it.set(act, true)
	h.set_brain(hh)
	h.hurt.connect(func(_x: Hit, d: float) -> void: own += d)
	for p: Array in [["spear", _spear], ["hammer", _hammer], ["marksman", _marksman], ["thief", _thief], ["goblin", _goblin], ["stone", _stones], ["hob", _hob], ["orc", _orc], ["bigs", _bigs], ["tight", _tight], ["shaman", _shaman], ["aid", _aid], ["heads", _heads]]: if part in ["", p[0]]: await (p[1] as Callable).call()
	finish()
## Сколько мана-снарядов нужно, чтобы его убить.
func bolts(id: String) -> int:
	call_out(id); await place(4.0); var n := 0
	while k.alive() and n < 40: shoot(Projectile.Kind.BOLT); n += 1; await wait(0.35)
	return n
func _spear() -> void:
	for id: Array in [["spear", "swing", 14.0, 8.0, 26.0], ["spear_strong", "flurry", 33.0, 13.0, 40.0]]:
		call_out(id[0]); var sk := k as SpearKnight; var strong: bool = id[0] == "spear_strong"; var poke: String = id[1]; var run := k.blow(A.LUNGE)
		await place(2.7); await strike(poke); await wait(0.45 if strong else 1.4); var first := own; await wait(1.0); check("%s: укол с 2,7 м: первый %.0f, всего %.0f" % [id[0], first, own], near(own, id[2]) and near(first, 11.0 if strong else 14.0))
		await place(1.0); await strike(poke); await wait(1.4); check("вплотную: %.0f" % own, near(own, 33.0) if strong else own == 0.0)
		await place(1.2); var from := h.global_position; await strike("bash"); await wait(1.2); check("щитом вплотную: %.0f, отбросил на %.1f м" % [own, from.distance_to(h.global_position)], near(own, id[3]) and from.distance_to(h.global_position) > 0.8)
		await place(7.5); await strike("lunge"); await wait(0.5); var early := own; await wait(1.6); check("разбег с 7,5 м: %.0f, через полсекунды ещё %.0f" % [own, early], near(own, id[4]) and early == 0.0)
		await place(8.0); await strike("lunge"); await wait(run.windup + 0.02); h.global_position.x += 1.7; await wait(0.8); check("шагнул вбок уже на разбеге: %.0f, доворачивает только сильный" % own, near(own, 40.0) if strong else own == 0.0)
		await place(5.0, Vector3(0, 0, -6)); await strike("lunge"); await wait(run.windup + 0.02); var z0 := k.global_position.z; h.global_position.x += 4.5; await wait(run.lasts + 0.05); var went := k.global_position.z - z0; var open_ := not sk.guarding() and k.act == A.LUNGE
		var t0 := k.clock; while k.act == A.LUNGE: await wait(0.05)
		check("промахнулся: пронёсся на %.1f м, открыт %s ещё %.1f с, мне %.0f" % [went, open_, k.clock - t0, own], went > 6.0 and open_ and k.clock - t0 > 0.5 and own == 0.0)
		var c0: Vector3 = duel.arena.covers[0]; var post := Vector3(c0.x, 0, c0.z); var way := -post.normalized()
		await place(4.0); k.reset(post + way * (c0.y + 3.0), post); h.reset(post - way * (c0.y + 1.0), post); await strike("lunge"); await wait(run.windup + 0.5); check("в колонну: оглушён %s" % (k.act == A.STAGGER), k.act == A.STAGGER and own == 0.0)
		var gone: bool = await swing_and(poke, 0.25, func() -> void: shoot(Projectile.Kind.BOLT), 2.6); check("на уколе открыт: снаряд сбил %s, ему %.0f" % [gone, pain], gone and near(pain, 9.0))
		await place(2.4); q.reset(Vector3(0, 0, -0.75), Vector3(0, 0, 9)); await strike(poke); await wait(1.4); check("прокалывает обоих: своему %.0f, мне %.0f" % [q.hp_max - q.hp, own], q.hp < q.hp_max and own > 0.0)
	call_out("spear"); await place(6.0); k.hp = 1.0; check("обычный копьё не бросает", not (k as SpearKnight).can_throw())
	call_out("spear_strong"); var s := k as SpearKnight; await place(7.0); var whole := s.can_throw(); k.hp = k.hp_max * 0.04; var last := s.can_throw(); await strike("throw"); await wait(1.6)
	check("сильный бросает только еле живой: %s, %s; мне %.0f, копья больше нет" % [whole, last, own], not whole and last and near(own, 40.0) and not s.armed)
	own = 0.0; await strike("flurry"); await wait(0.3); check("без копья не колет", k.act == A.NONE)
	await place(7.0); check("новый бой: копьё снова в руке", s.armed); h.shield = true; h.mana = 100.0; k.hp = 2.0; await strike("throw"); await wait(1.6); check("бросок ломает мана-щит: щит %s, маны %.0f" % [h.shield, h.mana], not h.shield)
	print("  снарядов: копейщик %d, сильный %d (в щит)" % [await bolts("spear"), await bolts("spear_strong")])
func _hammer() -> void:
	var n := await bolts("hammer"); check("молотобоец: мана-снарядов %d" % n, n == 15)
	call_out("hammer"); var hk := k as HammerKnight; var swats := []; hk.swatted.connect(func(_at: Vector3) -> void: swats.append(1))
	await place(2.5); var from := h.global_position; await strike("swing"); await wait(2.0); check("размах: %.0f, отбросил на %.1f м" % [own, from.distance_to(h.global_position)], near(own, 26.0) and from.distance_to(h.global_position) > 1.5)
	await place(2.0); h.global_position = k.global_position + Vector3(2.2, 0, 0.3); k.set_brain(Brain.new()); k.yaw = 0.0; k.intent.swing = true; k._set_act(A.SWING); await wait(1.3); check("размах широкий, достаёт сбоку: %.0f" % own, near(own, 26.0))
	call_out("hammer"); hk = k as HammerKnight; hk.swatted.connect(func(_at: Vector3) -> void: swats.append(1))
	await place(2.0); await strike("chop"); await wait(2.6); check("удар в землю: %.0f" % own, own > 34.0 and own < 43.0)
	await place(4.6); await strike("chop"); await wait(2.6); var edge := own; await place(5.6); await strike("chop"); await wait(2.6); check("волна: на краю %.0f, в метре за краем %.0f" % [edge, own], edge > 24.0 and edge < 34.0 and own == 0.0)
	await place(3.5); h.shield = true; h.mana = 100.0; await strike("chop"); await wait(1.7); check("волна ломает мана-щит: %s" % (not h.shield), not h.shield)
	await place(3.0); await strike("chop"); await wait(1.15); turn = Vector3(0, 0, -20); h.intent.move = Vector2(0, 1); act = "dash"; await wait(0.05); act = ""; await wait(1.0); check("рывок назад на последнем миге спасает: %.0f, до него %.1f м" % [own, h.global_position.distance_to(k.global_position)], own == 0.0)
	for a in ["swing", "chop"]: var gone: bool = await swing_and(a, 0.3, func() -> void: shoot(Projectile.Kind.BOLT)); check("%s: снаряд не сбивает" % a, not gone and pain > 1.0)
	check("полный фаербол сбивает размах", await swing_and("swing", 0.2, func() -> void: shoot(Projectile.Kind.FIREBALL, 1.0), 2.4))
	for c: Array in [["снаряд", Projectile.Kind.BOLT, 0.0, true], ["слабый фаербол", Projectile.Kind.FIREBALL, 0.25, true], ["полный фаербол", Projectile.Kind.FIREBALL, 1.0, false]]:
		await place(4.6); swats.clear(); await strike("swing"); await wait(0.84); var p := shoot(c[1], c[2]); p.global_position = k.chest() + Vector3(0, 0, 1.9); await wait(0.6)
		check("молот против: %s, погасил %s, ему %.0f" % [c[0], swats.size() > 0, pain], (swats.size() > 0) == c[3] and (pain == 0.0) == c[3])
	await place(6.0); q.reset(Vector3(0, 0, -0.5), Vector3(0, 0, 9)); await strike("chop"); await wait(1.7); check("своего задевает вполсилы: %.0f" % (q.hp_max - q.hp), q.hp_max - q.hp > 12.0 and q.hp_max - q.hp < 22.0)
func _marksman() -> void:
	var n := await bolts("marksman"); check("сильный лучник: мана-снарядов %d" % n, n == 7)
	call_out("marksman"); var a := k as Marksman; var out := []; a.loosed.connect(func(p: Arrow) -> void: out.append(p))
	for c: Array in [["shot", 13.0, 1, 1.4], ["fan", 11.0, 3, 1.8], ["pierce", 50.0, 1, 3.0]]: await place(8.0); out.clear(); await strike(c[0]); await wait(c[3]); check("%s: стрел %d, мне %.0f" % [c[0], out.size(), own], out.size() == c[2] and near(own, c[1]))
	await place(8.0); h.global_position = k.global_position + Vector3(0, 0, 8.0).rotated(Vector3.UP, deg_to_rad(13.0)); turn = Vector3.ZERO; k.set_brain(Brain.new()); k.yaw = 0.0; k._set_act(A.FAN); await wait(1.6); check("веер бьёт и вбок: %.0f" % own, near(own, 11.0))
	call_out("marksman"); a = k as Marksman; a.loosed.connect(func(p: Arrow) -> void: out.append(p))
	await place(8.0); h.shield = true; h.mana = 100.0; await strike("pierce"); await wait(2.9); check("тяжёлая ломает мана-щит", not h.shield)
	await place(9.0); await strike("pierce"); await wait(2.30); var b := shoot(Projectile.Kind.BOLT); await wait(0.6); check("тяжёлая прошибает мана-снаряд: мне %.0f, ему %.0f" % [own, pain], near(own, 50.0) and pain == 0.0 and not is_instance_valid(b))
	await place(9.0); await strike("pierce"); await wait(2.30); shoot(Projectile.Kind.FIREBALL, 1.0); await wait(0.8); check("полный фаербол её останавливает: мне %.0f, ему %.0f" % [own, pain], own == 0.0 and pain > 0.0)
	# что гасит в полёте и какую стихию забирает: сама летит дальше
	for c: Array in [["половинный фаербол", Projectile.Kind.FIREBALL, 0.5, 1], ["лезвие", Projectile.Kind.BLADE, 0.0, 0], ["слабое сверло", Projectile.Kind.DRILL, 0.2, 0]]:
		await place(11.0); out.clear(); await strike("pierce"); await wait(2.28); var z := shoot(c[1], c[2]); await wait(0.6)
		check("тяжёлая гасит: %s, мне %.0f, ему %.0f, горю %s" % [c[0], own, pain, h.burn_left > 0.0], own >= 50.0 and pain == 0.0 and not is_instance_valid(z) and (h.burn_left > 0.0) == (c[3] == 1)); h.burn_left = 0.0
	await place(11.0); await strike("pierce"); await wait(2.28); shoot(Projectile.Kind.DRILL, 1.0); await wait(0.7); check("полное сверло её ломает: мне %.0f" % own, own == 0.0)
	await place(9.0); FirePillar.spawn(h, k.global_position.lerp(h.global_position, 0.5)).burn = 9.0; await wait(0.9); await strike("pierce"); await wait(2.9); check("сквозь огонь: мне %.0f, горю %s" % [own, h.burn_left > 0.0], own >= 50.0 and h.burn_left > 0.0); h.burn_left = 0.0
	await place(9.0); FirePillar.spawn(h, k.global_position.lerp(h.global_position, 0.5)).burn = 9.0; await wait(0.9); await strike("shot"); await wait(1.4); check("обычная в огне сгорает: мне %.0f" % own, own == 0.0)
	await place(9.0); IceTrace.leave(h, k.global_position.lerp(h.global_position, 0.5), 1.2, true, 9.0); await strike("pierce"); await wait(2.75); check("сквозь лёд: мне %.0f, холод %.2f" % [own, h.chill], near(own, 50.0) and h.chill > 0.4); h.chill = 0.0
	for g: Node in get_tree().get_nodes_in_group("fields"): g.remove_from_group("fields"); g.queue_free()
	await place(5.5); await strike("pierce"); await wait(2.32); h._blow(); await wait(0.6); check("порыв её роняет: мне %.0f, ему %.0f" % [own, pain], own == 0.0 and pain < 5.0)
	await place(2.5); await strike("pierce"); await wait(1.0); k.intent.move = Vector2(0, -1); var at := k.global_position; var can := k.can_hop(); k._hop(); await wait(0.6); check("бросил тяжёлую и кувырнулся: %s, на %.1f м" % [can, at.distance_to(k.global_position)], can and at.distance_to(k.global_position) > 3.2)
	check("снаряд сбивает долгий выстрел", await swing_and("pierce", 1.0, func() -> void: shoot(Projectile.Kind.BOLT), 6.0))
func _thief() -> void:
	var n := await bolts("thief"); var m := await bolts("thief_strong"); check("мана-снарядов: вор %d, сильный %d" % [n, m], n == 4 and m == 7)
	call_out("thief"); var t := k as Thief
	await place(1.4); act = "fireball"; await wait(0.3); await strike("swing"); await wait(0.35); act = ""; check("кинжал: %.0f, каст сбит %s" % [own, h.act == Mage.Act.STAGGER or h.act == Mage.Act.NONE], near(own, 6.0) and h.act != Mage.Act.CHARGE)
	await place(6.0); k.set_brain(Brain.new()); var did := []
	for i in 3: did.append(t.can_hop()); if t.can_hop(): t._hop(); await wait(0.6)
	var pause := 0.0; while not t.can_hop() and pause < 5.0: pause += 0.05; await wait(0.05)
	check("два рывка подряд, третьего нет, снова через %.1f с" % pause, did == [true, true, false] and pause > 1.5 and pause < 3.0 and t.charges == 2)
	call_out("thief_strong"); t = k as Thief
	await place(1.4); await strike("swing"); await wait(0.4); var cut := own; h.set_brain(h.brain); await wait(4.5); check("яд: удар %.0f, потом ещё %.0f" % [cut, own - cut], near(cut, 7.0, 1.2) and own - cut > 6.0 and own - cut < 9.0)
	await place(5.0); t.smoke_in = 0.0; await strike("smoke"); await wait(0.4); var gone_ := t.unseen(); await wait(3.4); var still := t.unseen(); await wait(1.0); check("дым: пропал %s, через 3,8 с %s, потом виден %s" % [gone_, still, not t.unseen()], gone_ and still and not t.unseen() and not t.can_smoke())
	await place(1.4); t.smoke_in = 0.0; await strike("smoke"); await wait(0.4); await strike("swing"); check("замахнулся: снова виден", not t.unseen())
	Balance.SMOKE_TIME = 0.0; await place(5.0); t.smoke_in = 0.0; check("правило «не прячется»", not t.can_smoke()); Balance.SMOKE_TIME = 4.5
func _goblin() -> void:
	var n := await bolts("goblin"); check("гоблин: мана-снарядов %d" % n, n == 2)
	call_out("goblin"); var g := k as Goblin
	check("ниже всех и быстрее героя: рост %.2f, скорость %.2f" % [g.tall(), g.swift], g.tall() < 0.8 and g.swift > 1.0)
	for c: Array in [["swing", 1.4, 5.0, 0.8], ["lunge", 4.4, 11.0, 1.3]]:
		await place(c[1]); await strike(c[0]); await wait(c[3]); check("%s с %.1f м: %.0f" % [c[0], c[1], own], near(own, c[2]))
		await place(c[1]); act = "fireball"; await wait(0.25); var charged := h.act == Mage.Act.CHARGE; await strike(c[0]); await wait(0.9 if c[0] == "lunge" else 0.45); var gone := h.act != Mage.Act.CHARGE or h.act_time < 0.3; act = ""; check("%s сбивает каст: %s, %s" % [c[0], charged, gone], charged and gone)
		await place(c[1]); h.shield = true; h.mana = 100.0; await strike(c[0]); await wait(c[3]); check("%s щит не пробивает: щит %s, маны %.0f, мне %.0f" % [c[0], h.shield, h.mana, own], h.shield and own == 0.0 and landed.size() == 1)
	await place(4.4); await strike("lunge"); await wait(0.60); var up := g.flight(); await wait(1.0); check("в прыжке в воздухе %.2f, потом на земле" % up, up > 0.2 and up < 0.8 and g.flight() < 0.0)
	await place(4.4); await strike("lunge"); await wait(0.46); h.global_position.x += 2.2; await wait(1.0); check("от прыжка можно уйти вбок: %.0f" % own, own == 0.0)
	check("снаряд сбивает замах", await swing_and("swing", 0.15, func() -> void: shoot(Projectile.Kind.BOLT), 1.8))
	# едва живой всё равно лезет в драку
	await place(5.0); k.set_brain(Foes.brain_for(k)); Squad.head(k).covers = duel.arena.covers; var sq := Squad.new(); add_child(sq); sq.gather([k], h, []); k.hp = 1.0; h.set_brain(Brain.new()); await wait(4.0)
	check("еле живой не отступает: %.1f м, мне %.0f" % [k.global_position.distance_to(h.global_position), own], own > 0.0); sq.queue_free()
func _stones() -> void:
	var n := await bolts("goblin_stone"); check("гоблин с камнями: мана-снарядов %d" % n, n == 2)
	call_out("goblin_stone"); var out := []; (k as Archer).loosed.connect(func(p: Arrow) -> void: out.append(p))
	await place(6.5); await strike("stone"); await wait(1.5); check("камень с 6,5 м: %.0f" % own, near(own, 8.0) and out.size() == 1)
	await place(6.5); act = "fireball"; await wait(0.4); var charged := h.act == Mage.Act.CHARGE; await strike("stone"); await wait(1.25); var gone := h.act != Mage.Act.CHARGE or h.act_time < 0.5; act = ""; check("камень сбивает каст: %s, %s" % [charged, gone], charged and gone)
	await place(6.5); h.shield = true; h.mana = 100.0; await strike("stone"); await wait(1.5); check("щит камень держит: %s, мне %.0f" % [h.shield, own], h.shield and own == 0.0)
	await place(6.5); await strike("stone"); await wait(0.82); h.global_position.x += 1.4; await wait(0.9); check("от камня можно шагнуть вбок: %.0f" % own, own == 0.0)
	await place(6.5); await strike("stone"); await wait(0.82); h.global_position.z += 6.0; await wait(1.0); check("дальше прицела камень падает: %.0f" % own, own == 0.0)
	await place(9.0); FirePillar.spawn(h, k.global_position.lerp(h.global_position, 0.5)).burn = 9.0; await wait(0.9); await strike("stone"); await wait(1.7); check("сквозь огонь долетает: %.0f" % own, own >= 8.0)
	for g: Node in get_tree().get_nodes_in_group("pillars"): g.remove_from_group("pillars"); g.queue_free()
	await place(6.5); await strike("stone"); await wait(0.88); var b := shoot(Projectile.Kind.BOLT); await wait(0.8); check("мана-снаряд и камень пропадают оба: мне %.0f, ему %.0f" % [own, pain], own == 0.0 and pain == 0.0 and not is_instance_valid(b))
	check("снаряд сбивает бросок", await swing_and("stone", 0.3, func() -> void: shoot(Projectile.Kind.BOLT), 5.0))
func _hob() -> void:
	var n := await bolts("hobgoblin"); check("хобгоблин: мана-снарядов %d" % n, n == 10)
	call_out("hobgoblin"); var g := k as Hobgoblin; var who: Array[float] = []; k.blow_landed.connect(func(m: Fighter, _a: A) -> void: if m == h: who.append(k.clock))
	for c: Array in [["swing", 1.8, 18.0, 1.3], ["chop", 1.9, 32.0, 2.0], ["lunge", 6.5, 28.0, 2.1]]: await place(c[1]); await strike(c[0]); await wait(c[3]); check("%s с %.1f м: %.0f" % [c[0], c[1], own], near(own, c[2]))
	await place(6.5); h.shield = true; h.mana = 100.0; await strike("lunge"); await wait(2.0); check("удар на бегу ломает мана-щит: щит %s, мне %.0f" % [h.shield, own], not h.shield and own > 0.0)
	await place(1.8); h.shield = true; h.mana = 100.0; await strike("swing"); await wait(1.2); check("взмах щит держит: %s" % h.shield, h.shield)
	await place(6.0); await strike("lunge"); await wait(0.60); h.global_position.x += 2.6; await wait(1.4); check("от удара на бегу можно уйти вбок: %.0f" % own, own == 0.0)
	# крутится трижды, стоящего рядом задевает на каждом обороте, с любой стороны
	for side: Array in [["спереди", 0.0], ["слева", 90.0], ["сзади", 180.0], ["справа", -80.0]]:
		await place(1.6); k.set_brain(Brain.new()); k.yaw = 0.0; h.global_position = k.global_position + Vector3(0, 0, 1.6).rotated(Vector3.UP, deg_to_rad(side[1])); who.clear(); k._set_act(A.SPIN)
		var first := 0.0; while who.is_empty() and first < 2.6: await wait(0.05); first += 0.05; h.global_position = k.global_position + Vector3(0, 0, 1.6).rotated(Vector3.UP, deg_to_rad(side[1]))
		while k.act == A.SPIN: h.global_position = k.global_position + Vector3(0, 0, 1.6).rotated(Vector3.UP, deg_to_rad(side[1])); await wait(0.02)
		check("раскрутка, стою %s: ударов %d, первый через %.2f с, всего %.0f" % [side[0], who.size(), first, own], who.size() == 3 and near(own, 42.0))
	call_out("hobgoblin"); g = k as Hobgoblin
	await place(3.4); await strike("spin"); await wait(2.4); var dizzy := g.dizzy(); var can := k.act == A.SPIN; await wait(0.9); check("после раскрутки отдыхает: %s, потом снова готов %s, мне %.0f" % [dizzy, k.act == A.NONE, own], dizzy and can and k.act == A.NONE and own == 0.0)
	check("снаряд сбивает взмах", await swing_and("swing", 0.2, func() -> void: shoot(Projectile.Kind.BOLT), 1.9))
	for a: String in ["chop", "spin", "lunge"]: var gone: bool = await swing_and(a, 0.3, func() -> void: shoot(Projectile.Kind.BOLT), 3.2); check("%s: слабый снаряд не сбивает" % a, not gone and pain > 1.0)
	check("полный фаербол сбивает раскрутку", await swing_and("spin", 0.2, func() -> void: shoot(Projectile.Kind.FIREBALL, 1.0), 3.0))
## Орк: рубка, толчок, прыжок по кругу, воздушные разрезы и как трудно его сбить.
func _orc() -> void:
	var n := await bolts("orc"); check("орк: мана-снарядов %d" % n, n == 18)
	call_out("orc"); var o := k as Orc; var out: Array[float] = []; o.loosed.connect(func(_p: Arrow) -> void: out.append(k.clock))
	check("выше и шире хобгоблина: %.2f, %.2f" % [o.tall(), o.hit_radius()], o.tall() > Balance.BRUTE_TALL and o.hit_radius() > Balance.HOB_RADIUS and not Foes.goblin(o))
	for c: Array in [["swing", 2.3, 24.0, 1.5], ["chop", 2.4, 42.0, 2.3]]: await place(c[1]); await strike(c[0]); await wait(c[3]); check("%s с %.1f м: %.0f" % [c[0], c[1], own], near(own, c[2]))
	await place(1.3); var from := h.global_position; await strike("bash"); await wait(1.0); check("отпихивает кулаком: %.0f, на %.1f м" % [own, from.distance_to(h.global_position)], near(own, 10.0) and from.distance_to(h.global_position) > 1.2)
	# рубка: стоящий на месте получает все три, последний сильнее
	await place(1.9); h.endless_hp = true; await strike("flurry"); await wait(0.75); var first := own; await wait(0.55); var second := own; await wait(1.9); h.endless_hp = false; check("рубка: %.0f, %.0f, всего %.0f" % [first, second, own], near(first, 15.0) and near(second, 30.0) and near(own, 55.5, 1.5) and k.act == A.NONE)
	# прыжок
	for far: float in [4.0, 7.0]: await place(far); var at0 := k.global_position; await strike("lunge"); await wait(1.0); var up := o.flight(); await wait(1.6); check("прыжок с %.1f м: %.0f, пролетел %.1f, в воздухе %.2f" % [far, own, at0.distance_to(k.global_position), up], near(own, 36.0) and up > 0.0 and o.flight() < 0.0)
	await place(6.0); h.shield = true; h.mana = 100.0; await strike("lunge"); await wait(2.0); check("прыжок ломает мана-щит: %s" % (not h.shield), not h.shield)
	await place(6.0); await strike("lunge"); await wait(0.75); var spot := o.lands_at(); h.global_position.x += 3.4; await wait(0.9); check("круг не сдвигается, из него можно уйти: %.0f, сдвиг %.2f" % [own, spot.distance_to(o.lands_at())], own == 0.0 and spot.distance_to(o.lands_at()) < 0.15)
	var stuck := 0.0; while k.act == A.LUNGE: await wait(0.05); stuck += 0.05
	check("промахнулся: ещё %.2f с вытаскивает тесак" % stuck, stuck > 0.6 and stuck < 1.3)
	var c0: Vector3 = duel.arena.covers[0]; var post := Vector3(c0.x, 0, c0.z); var way := -post.normalized()
	await place(4.0); k.reset(post + way * (c0.y + 3.0), post); h.reset(post - way * (c0.y + 1.0), post); await strike("lunge"); await wait(2.0); check("сквозь колонну не перепрыгнет: до неё %.1f м, мне %.0f" % [k.global_position.distance_to(post) - c0.y, own], k.global_position.distance_to(post) > c0.y and own == 0.0)
	# разрезы
	await place(6.0); out.clear(); await strike("cuts"); await wait(0.7); var hang := o.hung; await wait(1.8); check("разрезы: висело %d, улетело %d, мне %.0f" % [hang, out.size(), own], hang == 2 and out.size() == 3 and near(own, 39.0) and out[1] - out[0] > 0.15)
	await place(6.0); h.shield = true; h.mana = 100.0; await strike("cuts"); await wait(2.3); check("мана-щит разрезы держит: %s, маны %.0f, мне %.0f" % [h.shield, h.mana, own], h.shield and own == 0.0)
	await place(6.0); await strike("cuts"); await wait(1.16); h.global_position.x += 3.0; await wait(1.3); check("отошёл вбок после первого: %.0f, остальные летят туда, где я сейчас" % own, near(own, 26.0))
	await place(8.0); await strike("cuts"); await wait(1.20); var b := shoot(Projectile.Kind.BOLT); await wait(1.3); check("разрез рассекает мана-снаряд и летит дальше: мне %.0f, ему %.0f" % [own, pain], near(own, 39.0) and pain == 0.0 and not is_instance_valid(b))
	await place(8.0); await strike("cuts"); await wait(1.20); shoot(Projectile.Kind.FIREBALL, 1.0); await wait(1.3); check("полный фаербол гасит разрез: мне %.0f" % own, own <= 26.5)
	await place(6.0); await strike("cuts"); await wait(1.28); h._blow(); await wait(1.0); check("порыв разворачивает разрез: мне %.0f, ему %.0f" % [own, pain], pain > 10.0)
	# сбить
	for a: String in ["swing", "chop", "flurry", "lunge", "cuts"]: var gone: bool = await swing_and(a, 0.25, func() -> void: shoot(Projectile.Kind.BOLT), 2.4); check("%s: снаряд не сбивает" % a, not gone and pain > 1.0)
	check("полный фаербол в одиночку не сбивает", not await swing_and("chop", 0.3, func() -> void: shoot(Projectile.Kind.FIREBALL, 1.0), 2.4))
	check("фаербол и снаряд почти сразу сбивают", await swing_and("cuts", 0.1, func() -> void: shoot(Projectile.Kind.FIREBALL, 1.0); await wait(0.12); shoot(Projectile.Kind.BOLT); shoot(Projectile.Kind.BOLT), 2.4))
	await place(4.0); k.take_hit(Hit.make(Hit.Kind.SWORD, 40.0, h, k.chest())); await wait(3.2); k.take_hit(Hit.make(Hit.Kind.SWORD, 40.0, h, k.chest())); check("через три секунды забыл", k.act != A.STAGGER); k.take_hit(Hit.make(Hit.Kind.SWORD, 40.0, h, k.chest())); await wait(0.1); check("два подряд: сбит", k.act == A.STAGGER)
	await place(6.0); q.reset(Vector3(0, 0, -2.0), Vector3(0, 0, 9)); h.reset(Vector3(6, 0, 0), Vector3.ZERO); k.hp = k.hp_max; await strike("cuts"); await wait(0.4); check("нового боя не портит", o.hung <= 3)
## Гоблины покрупнее: с луком и с кинжалом.
func _bigs() -> void:
	for id: String in ["goblin_archer", "goblin_dagger"]: var n := await bolts(id); check("%s: мана-снарядов %d" % [id, n], n == 4)
	call_out("goblin_archer"); var out := []; (k as Archer).loosed.connect(func(p: Arrow) -> void: out.append(p))
	await place(7.0); await strike("shot"); await wait(1.6); check("стрела: %.0f" % own, near(own, 12.0) and out.size() == 1)
	await place(7.0); h.shield = true; h.mana = 100.0; await strike("shot"); await wait(1.6); check("щит стрелу держит", h.shield and own == 0.0)
	check("снаряд сбивает выстрел", await swing_and("shot", 0.3, func() -> void: shoot(Projectile.Kind.BOLT), 5.0))
	call_out("goblin_dagger"); var g := k as Goblin; check("между мелким и хобгоблином: рост %.2f" % g.tall(), g.tall() > Balance.GOBLIN_TALL and g.tall() < Balance.HOB_TALL)
	for c: Array in [["swing", 1.4, 9.0, 0.8], ["lunge", 5.0, 20.0, 1.5]]:
		await place(c[1]); await strike(c[0]); await wait(c[3]); check("%s с %.1f м: %.0f" % [c[0], c[1], own], near(own, c[2]))
		await place(c[1]); h.shield = true; h.mana = 100.0; await strike(c[0]); await wait(c[3]); check("%s щит не пробивает: %s, мне %.0f" % [c[0], h.shield, own], h.shield and own == 0.0 and landed.size() == 1)
	await place(5.0); await strike("lunge"); await wait(0.50); h.global_position.x += 2.2; await wait(1.0); check("от прыжка можно уйти вбок: %.0f" % own, own == 0.0)
	check("снаряд сбивает прыжок на замахе", await swing_and("lunge", 0.2, func() -> void: shoot(Projectile.Kind.BOLT), 4.0))
## Шаман со своими гоблинами против стоящего героя, потом один.
func _shaman() -> void:
	for x: Knight in [k, q]: if x: x.appear(false); x.queue_free()
	k = null; q = null; h.set_brain(Brain.new())
	duel.set_physics_process(true); duel.set_process(true); duel.squad.set_physics_process(true)
	Roster.list = Roster.clean([{kind = "goblin_shaman"}, {kind = "goblin"}, {kind = "goblin"}, {kind = "goblin_dagger"}, {kind = "goblin_dagger"}, {kind = "goblin_archer"}]); check("словами: %s" % Roster.words(), Roster.words().contains("гоблин-шаман"))
	duel.start(); await wait(1.7); h.endless_hp = true; var m := duel.mages[0] as GoblinShaman
	check("маны %.0f, здоровья %.0f, зелий %d, умеет %d планов" % [m.mana_max(), m.hp_max, m.potions, duel.ai(m).knows.size()], m is GoblinShaman and near(m.mana_max(), 150.0) and m.hp_max < 60.0 and m.potions == 0)
	print("  виден ли на экране: ", duel.camera.outside(m.global_position))
	var cast := {}; m.act_started.connect(func(a: int) -> void: var n: String = Mage.Act.keys()[a]; cast[n] = cast.get(n, 0) + 1); m.spell_cast.connect(func(id: String) -> void: cast[id] = cast.get(id, 0) + 1)
	for f_: Fighter in duel.team: f_.endless_hp = true
	var far := []; var shut := 0; var cover := 0; var busy := 0; var sees := [0.0]; h.hurt.connect(func(x: Hit, d: float) -> void: if x.source == m: sees[0] += d)
	var full := []; m.fireball_thrown.connect(func(p: Projectile) -> void: full.append(p.charge))
	for i in 250:
		await wait(0.1); var to := h.global_position - m.global_position; far.append(to.length()); shut += int(m.shield); busy += int(m.act != Mage.Act.NONE)
		if duel.knights.any(func(g: Knight) -> bool: var off := g.global_position - m.global_position; return off.length() < 2.9 and off.normalized().dot(to.normalized()) > 0.45): cover += 1
	far.sort(); check("за 25 с: %s, шары %s; мне от него %.0f" % [cast, full, sees[0]], cast.get("BOLT", 0) == 0 and not cast.has("PUNCH") and cast.get("CHARGE", 0) + cast.get("SPELL", 0) + cast.get("PILLAR", 0) >= 4 and sees[0] > 40.0)
	check("огонь разный", int(cast.has("CHARGE")) + int(cast.has("meteor")) + int(cast.has("fire_wall")) + int(cast.has("PILLAR")) >= 2)
	check("пока свои рядом, мелочи нет", not cast.has("fire_swarm") and not cast.has("fire_ring"))
	check("держится далеко: обычно %.1f м, ближе всего %.1f" % [far[125], far[0]], far[125] > 7.5)
	check("под щитом %d%% времени, колдует %d%%, свой впереди %d%%" % [shut / 2.5, busy / 2.5, cover / 2.5], shut > 60 and cover > 125)
	# один: вспомнил мелочь
	for g: Knight in duel.knights: g.endless_hp = false; g.hp = 1.0; g.take_hit(Hit.make(Hit.Kind.BOLT, 50.0, h, g.chest()))
	cast.clear(); await wait(30.0); check("остался один: %s" % cast, cast.has("fire_swarm") or cast.has("fire_ring"))
	# каст дольше обычного и срывается от одного снаряда
	for who: Mage in [m, duel._fighter("mage", 0) as Mage]:
		if who != m: who.appear(true)
		var b := Hands.new(); b.does = func(it: Intent) -> void: it.fireball = true; it.aim = h.chest()
		who.set_brain(b); who.reset(Vector3(-6, 0, -6), h.global_position); who.control = true; while who.act != Mage.Act.CHARGE: await wait(0.02)
		var t0 := who.clock; while who.charge < 1.0 and who.clock - t0 < 6.0: await wait(0.02)
		print("  полный шар копит %.2f с: %s" % [who.clock - t0, who.get_script().get_global_name()])
		if who == m:
			check("дольше обычного мага: %.2f с" % (who.clock - t0), near((who.clock - t0) / Balance.FIREBALL_CHARGE, Balance.SHAMAN_SLOW, 0.12))
			who.take_hit(Hit.make(Hit.Kind.BOLT, 9.0, h, who.chest())); check("снаряд сорвал каст", who.act == Mage.Act.STAGGER)
		who.appear(false)
	h.endless_hp = false
## Шаман лечит своих и приводит в ярость.
func _aid() -> void:
	# ярость на одном гоблине: больнее, быстрее, и сама проходит
	for c: Array in [["goblin", "swing", 1.4, 5.0], ["goblin", "lunge", 4.4, 11.0], ["goblin_dagger", "lunge", 5.0, 20.0], ["goblin_archer", "shot", 7.0, 12.0], ["goblin_stone", "stone", 6.5, 8.0], ["hobgoblin", "swing", 1.8, 18.0]]:
		call_out(c[0]); await place(c[2]); var calm: float = k.blow(Knight.BLOW.find_key(c[1])).windup; k.enrage(8.0); await strike(c[1]); await wait(1.6)
		check("%s %s в ярости: %.1f, замах %.2f вместо %.2f" % [c[0], c[1], own, k.blow(Knight.BLOW.find_key(c[1])).windup, calm], near(own, c[3] * Balance.RAGE_DAMAGE))
	call_out("goblin"); await place(6.0); k.enrage(0.5); await wait(0.3); var on := k.raging(); await wait(0.4); check("ярость проходит, числа прежние", on and not k.raging() and near(k.blow(A.SWING).damage, 5.0))
	for x: Knight in [k, q]: if x: x.appear(false); x.queue_free()
	k = null; q = null; h.set_brain(Brain.new())
	duel.set_physics_process(true); duel.set_process(true); duel.squad.set_physics_process(true)
	Roster.list = Roster.clean([{kind = "goblin_shaman"}, {kind = "goblin"}, {kind = "goblin"}, {kind = "goblin_dagger"}, {kind = "goblin_dagger"}, {kind = "goblin_archer"}, {kind = "sword"}])
	duel.start(); await wait(1.7); h.endless_hp = true; var m := duel.mages[0] as GoblinShaman; var cast := {}; m.spell_cast.connect(func(id: String) -> void: cast[id] = cast.get(id, 0) + 1)
	# сам каст: ручной шаман, гоблины стоят по местам
	var brain := m.brain; m.remove_child(brain); m.brain = null; var hands := Hands.new(); var press := [""]; hands.does = func(it: Intent) -> void: it.aim = h.chest(); if press[0] != "": it.set(press[0], true)
	m.set_brain(hands); duel.squad.set_physics_process(false); for g: Knight in duel.knights: g.control = false
	var stand := func() -> void:
		m.reset(Vector3(0, 0, -6), h.global_position); m.control = true; m.mana = 150.0; m.hp = 10.0
		for i in duel.knights.size(): duel.knights[i].reset(m.global_position + Vector3(1.5 * (i - 3), 0, 1.5) if i != 0 else m.global_position + Vector3(0, 0, 8.5), h.global_position); duel.knights[i].hp = 5.0
	stand.call(); var t0 := m.clock; press[0] = "goblin_heal"; await wait(0.1); press[0] = ""; while m.act == Mage.Act.SPELL and not cast.has("goblin_heal"): await wait(0.02)
	var hps := duel.knights.map(func(g: Knight) -> int: return roundi(g.hp)); var sorts := duel.knights.map(func(g: Knight) -> String: return g.sort())
	check("лечение за %.2f с: %s %s, шаман %.0f, маны %.0f" % [m.clock - t0, sorts, hps, m.hp, m.mana], hps[0] == 5 and hps[sorts.find("sword")] == 5 and near(m.hp, 30.0) and hps[sorts.find("goblin_archer")] == 25 and m.clock - t0 > 1.15)
	await wait(1.0); press[0] = "goblin_rage"; await wait(0.1); press[0] = ""; await wait(2.4); var mad := duel.knights.map(func(g: Knight) -> bool: return g.raging())
	check("ярость: %s" % [mad], not mad[0] and not mad[sorts.find("sword")] and mad.count(true) == 4)
	stand.call(); cast.clear(); press[0] = "goblin_heal"; await wait(0.1); press[0] = ""; await wait(0.6); m.take_hit(Hit.make(Hit.Kind.BOLT, 1.0, h, m.chest())); await wait(1.5); check("снаряд срывает лечение", cast.is_empty() and near(m.hp, 9.0))
	# когда помогает, а когда незачем: спрашиваем голову прямо
	var sb := ShamanBrain.new(); m.set_brain(sb); duel.ai(m).fight(h, ShamanBrain.level()); sb.restart(); sb._now = 100.0; sb._heal_at = 0.0; sb._rage_at = 0.0; sb._fires = 99; sb._own.assign(duel.knights); m.control = false
	var ask := func(own_: float, hurt: int, mad_n: int) -> int:
		m.hp = m.hp_max * own_; var n := 0
		for g: Knight in duel.knights:
			g.reset(m.global_position + Vector3(n - 3, 0, 1.5), h.global_position); if not Foes.goblin(g): continue
			if n < hurt: g.hp = g.hp_max * 0.5
			if n < mad_n: g.enrage(8.0)
			n += 1
		return sb._help()
	var P := AIBrain.Plan; var said := [ask.call(1.0, 0, 0), ask.call(0.5, 0, 5), ask.call(1.0, 2, 5), ask.call(1.0, 0, 5), ask.call(1.0, 0, 3), ask.call(1.0, 0, 2)]
	check("все целы: злит; ранен сам: лечит; ранены другие: лечит; все или трое из пяти в ярости: ничего; двое из пяти: злит %s" % [said], said == [P.RAGE, P.HEAL, P.HEAL, P.NONE, P.NONE, P.RAGE])
	# и своей головой: как часто помогает, кто приходит в круг, сколько лезет в драку в ярости и без неё
	m.set_brain(ShamanBrain.new()); duel.squad.set_physics_process(true); duel.start(); await wait(1.7); m = duel.mages[0] as GoblinShaman; cast.clear()
	var near_ := [0.0, 0.0]; var ticks := [0, 0]; var fires := [0]; m.fireball_thrown.connect(func(_p: Projectile) -> void: fires[0] += 1); m.pillar_placed.connect(func(_p: FirePillar) -> void: fires[0] += 1)
	var came := {goblin_heal = [0, 0], goblin_rage = [0, 0]}; var want := []; var log_ := []; var had := ""; var c0 := m.clock
	m.spell_cast.connect(func(id: String) -> void:
		if not id.begins_with("goblin_"): fires[0] += 1; return
		log_.append("%s %.0f с" % [id, m.clock - c0])
		for g: Knight in want: if g.alive(): came[id][1] += 1; came[id][0] += int(g.global_position.distance_to(m.global_position) < Balance.SHAMAN_CIRCLE))
	for i in 900:
		await wait(0.1); m.endless_hp = true; h.endless_hp = true; h.hp = maxf(h.hp, 60.0); for g: Knight in duel.knights: g.endless_hp = true; g.hp = g.hp_max * (0.4 if i % 300 < 150 else 1.0); g.burn_left = 0.0   # по 15 с то раненые, то целые, и никто не гибнет
		var now_: String = m.casting.id if m.casting else ""
		if now_ != had and now_.begins_with("goblin_"): want.assign(duel.knights.filter(func(g: Knight) -> bool: return m.calls(g, not g is Archer and Squad.head(g).role == KnightBrain.Role.PRESS) and g.global_position.distance_to(m.global_position) > Balance.SHAMAN_CIRCLE))
		had = now_
		if now_.begins_with("goblin_") and i % 3 == 0 and "trace" in OS.get_cmdline_user_args(): print("   %s %.1f: %s" % [now_, m.act_time, want.map(func(g: Knight) -> String: return "%s %.1f м %s%s зов %s скор %.1f отдых %s" % [g.sort(), g.global_position.distance_to(m.global_position), KnightBrain.Role.keys()[Squad.head(g).role][0], A.keys()[g.act], Squad.head(g).called != Vector3.INF, g.velocity.length(), Squad.head(g)._waited])])
		if i < 20 or now_.begins_with("goblin_"): continue
		var mad_ := int(duel.knights.any(func(g: Knight) -> bool: return g.raging() and not g is Archer)); ticks[mad_] += 1
		near_[mad_] += duel.knights.filter(func(g: Knight) -> bool: return g.alive() and not g is Archer and Squad.head(g).role == KnightBrain.Role.PRESS).size()
	print("  нападают: без ярости в среднем %.1f, в ярости %.1f; долей времени в ярости %.2f" % [near_[0] / maxf(1, ticks[0]), near_[1] / maxf(1, ticks[1]), ticks[1] / 900.0])
	var helps: int = cast.get("goblin_heal", 0) + cast.get("goblin_rage", 0)
	check("за 90 с помогал %d раз на %d огненных: %s" % [helps, fires[0], log_], cast.has("goblin_heal") and cast.has("goblin_rage") and helps <= 8 and fires[0] >= helps * 4)
	check("были снаружи и успели в круг: %s" % came, came.goblin_heal[0] + came.goblin_rage[0] >= 1 and came.goblin_heal[0] + came.goblin_rage[0] >= (came.goblin_heal[1] + came.goblin_rage[1]) * 0.5)
	check("в ярости нападает на одного больше", near_[1] / maxf(1, ticks[1]) > near_[0] / maxf(1, ticks[0]) + 0.6)
	h.endless_hp = false; for g: Knight in duel.knights: g.endless_hp = false
## Герой со щитом встал впритык: центр врага внутри щита. Бить он должен всё равно (игрок, 0.17.1: гоблин стоял и не бил).
func _tight() -> void:
	for id: String in Foes.LIST:
		if id in Foes.SHOOTERS: continue
		call_out(id); await place(0.85); h.shield = true; h.mana = 100.0; var a: String = "bash" if k is SpearKnight else "swing"
		await strike(a); await wait(1.6); check("%s впритык к щиту: ударов %d, маны %.0f" % [id, landed.size(), h.mana], landed.size() >= 1)
	# и сам, своей головой: герой со щитом всё время лезет на него
	for id: String in ["goblin", "sword", "hobgoblin", "thief"]:
		var acts := []; 
		call_out(id); await place(1.2); k.set_brain(Foes.brain_for(k)); Squad.head(k).covers = duel.arena.covers; var sq := Squad.new(); add_child(sq); sq.gather([k], h, []); k.act_started.connect(func(a: A) -> void: acts.append("%s@%.1f/%.1f" % [A.keys()[a], k.clock, k.global_position.distance_to(h.global_position)]))
		var push := Hands.new(); push.does = func(it: Intent) -> void: var to := k.global_position - h.global_position; it.aim = k.chest(); it.move = Vector2(to.x, to.z).normalized() if to.length() > 0.75 else Vector2.ZERO; h.shield = true; h.mana = 100.0
		var was := h.brain; h.remove_child(was); h.brain = null; h.set_brain(push); await wait(7.0); check("%s сам бьёт в щит впритык: %d за 7 с, %s" % [id, landed.size(), acts], landed.size() >= 3 if id in ["goblin", "thief"] else acts.size() >= 3); sq.queue_free()   # удар сверху медленный, и герой успевает соскользнуть за спину
		h.set_brain(was)
## Каждый со своей головой против стоящего героя, 14 секунд.
func _heads() -> void:
	for x: Knight in [k, q]: if x: x.appear(false); x.queue_free()
	k = null; q = null; h.set_brain(Brain.new()); h.endless_hp = true; duel.set_process(true)
	for id: String in ["spear", "spear_strong", "hammer", "marksman", "thief", "thief_strong", "goblin", "goblin_stone", "goblin_archer", "goblin_dagger", "hobgoblin", "orc"]:
		var x := Foes.make(id); duel.add_child(x); Squad.head(x).covers = duel.arena.covers; Squad.head(x).view = duel.camera.outside
		var acts := {}; x.act_started.connect(func(a: A) -> void: acts[A.keys()[a]] = acts.get(A.keys()[a], 0) + 1)
		var sq := Squad.new(); add_child(sq); sq.count(x)
		h.reset(Vector3(0, 0, 3), Vector3(0, 0, -5)); h.control = true; x.reset(Vector3(0, 0, -5), h.global_position); x.control = true; own = 0.0
		if id == "spear_strong": x.hp = 4.0
		sq.gather([x], h, []); await wait(14.0)
		check("%s: %s, урон за 14 с %.0f, до героя %.1f м" % [id, acts, own, x.global_position.distance_to(h.global_position)], own > 20.0)
		if id == "spear_strong": check("бросил копьё", acts.get("THROW", 0) == 1)
		if id == "marksman":
			check("по стоящему чаще тяжёлой: %s" % acts, acts.get("PIERCE", 0) >= 2)
			# герой бегает туда-сюда: обычные, веер и каждая четвёртая тяжёлая
			var runs := Hands.new(); runs.does = func(it: Intent) -> void: it.move = Vector2(1.0 if fmod(h.clock, 1.6) < 0.8 else -1.0, 0); it.aim = x.chest()
			h.set_brain(runs); await wait(2.0); acts.clear(); await wait(26.0); var heavy: int = acts.get("PIERCE", 0); var light: int = acts.get("SHOT", 0) + acts.get("FAN", 0); h.set_brain(Brain.new()); h.global_position = Vector3(0, 0, 3)
			check("по бегущему: %s" % acts, acts.get("FAN", 0) >= 2 and heavy >= 1 and light >= heavy * 2)
			x.reset(h.global_position + Vector3(0, 0, -2.0), h.global_position); x.control = true; acts.clear(); await wait(1.0); check("вплотную отскочил и стреляет: %s" % acts, acts.get("HOP", 0) >= 1 and acts.get("SHOT", 0) >= 1)
		if id == "goblin": check("лезет без передышки", acts.get("SWING", 0) + acts.get("LUNGE", 0) >= 8)
		if id == "goblin_stone":
			check("кидает камни: %s" % acts, acts.get("STONE", 0) >= 4)
			# герой подбежал: удрал, а потом кидает снова
			h.global_position = x.global_position + Vector3(0, 0, 1.5); acts.clear(); own = 0.0; await wait(1.2); var ran := x.global_position.distance_to(h.global_position); var held: int = acts.get("STONE", 0); await wait(5.0); check("подбежал к нему: удрал на %.1f м, потом камней %d" % [ran, acts.get("STONE", 0)], ran > 3.5 and held == 0 and acts.get("STONE", 0) >= 1)
		if id == "hobgoblin": check("бьёт по-разному: %s" % acts, acts.get("SWING", 0) >= 1 and acts.get("SPIN", 0) + acts.get("CHOP", 0) >= 1)
		if id.begins_with("thief"): check("бьёт и отскакивает", acts.get("SWING", 0) >= 4 and acts.get("HOP", 0) >= 2)
		for p in get_tree().get_nodes_in_group("projectiles"): p.remove_from_group("projectiles"); p.queue_free()
		x.appear(false); x.queue_free(); sq.queue_free(); await wait(0.1)
	h.endless_hp = false
