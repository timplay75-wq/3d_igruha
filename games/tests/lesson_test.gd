extends "res://tests/bench.gd"
## Тренировка: маг повторяет выбранный скилл, огненный и ледяной ветер, возврат на место.
## godot --headless --fixed-fps 120 --path . res://tests/lesson_test.tscn
func set_up(skill: String, drill := AIBrain.Drill.STAND, mode := Mage.Mode.NONE, gap := 1.0) -> void:
	duel.foe_skill = skill; duel.drill = drill; duel.foe_mode = mode; duel.foe_gap = gap
func used(id: String) -> float: return duel.foe_score.used[id]
func _ready() -> void:
	Rules.use("new"); Settings.map = "arena"; crew(2)
	duel = (load("res://scenes/duel.tscn") as PackedScene).instantiate(); add_child(duel)
	while not duel.menu.visible: await get_tree().process_frame
	h = duel.hero; f = duel.foe; duel.menu.close(); h.set_brain(Brain.new())
	# каждый скилл уходит не раз, другие нет, маг остаётся у своего места
	for id: String in Lesson.skills():
		set_up(id); duel.train(); var post := f.global_position; await wait(12.0); var far := f.global_position.distance_to(post)
		var others := Score.ROWS.filter(func(r: Array) -> bool: return r[0] != id and used(r[0]) > 0.0).map(func(r: Array) -> String: return r[0])
		if id == "chill": check("%s: включил и держит" % id, f.spell(id).on() and others.is_empty())
		else: check("%s: %.0f раз, другого %s, от места %.1f м" % [id, used(id), others, far], used(id) >= 2.0 and others.is_empty())
	# заряжает до конца
	var full := [0.0]; f.fireball_thrown.connect(func(p: Projectile) -> void: full[0] = p.charge)
	set_up("fireball"); duel.train(); await wait(4.0); check("фаербол полный: %.2f" % full[0], full[0] >= 0.99)
	# скилл меняют на ходу, холод вокруг гаснет
	set_up("chill"); duel._set_up(); await wait(2.0); var was := f.spell("chill").on()
	set_up("bolt"); duel._set_up(); await wait(0.2); check("сменили скилл: холод гаснет", was and not f.spell("chill").on())
	# стихия атак
	for m: Mage.Mode in [Mage.Mode.NONE, Mage.Mode.FIRE, Mage.Mode.ICE]:
		var seen := [0, 0]; set_up("blade", AIBrain.Drill.STAND, m); duel.train(); h.global_position = f.global_position + Vector3(0, 0, 4)
		var see := func(x: Hit, _d: float) -> void: seen[0] += int(x.kind == Hit.Kind.BLADE and x.burns); seen[1] += int(x.chill > 0.0)
		h.hurt.connect(see); await wait(5.0); h.hurt.disconnect(see)
		check("разрез в режиме %d: горит %d, морозит %d, мана %.0f" % [m, seen[0], seen[1], f.mana], (seen[0] > 0) == (m == Mage.Mode.FIRE) and (seen[1] > 0) == (m == Mage.Mode.ICE) and f.mode == m)
	# в остальных видах поведения бьёт тем же
	for d: AIBrain.Drill in [AIBrain.Drill.SHIELD, AIBrain.Drill.DODGE, AIBrain.Drill.FIGHT]:
		for id: String in ["gust", "fireball", "shackles"]:
			set_up(id, d); duel.train(); await wait(12.0)
			var others := Score.ROWS.filter(func(r: Array) -> bool: return r[0] != id and used(r[0]) > 0.0).map(func(r: Array) -> String: return r[0])
			check("поведение %d, %s: %.0f раз, другого %s" % [d, id, used(id), others], used(id) >= 2.0 and others.is_empty() and (d != AIBrain.Drill.SHIELD or f.shield))
	# в настоящем бою задание не действует
	set_up("bolt", AIBrain.Drill.STAND, Mage.Mode.ICE); duel.start(2); await wait(3.0)
	check("в бою маг решает сам", not duel.ai().lesson.on() and f.mode == Mage.Mode.NONE and duel.ai().drill == AIBrain.Drill.FIGHT and not f.endless_mana)
	# мага нет: страница его зовёт
	crew(0, 2); duel.menu.open("practice"); (duel.menu._root.find_children("*", "VBoxContainer", true, false).filter(func(n: Node) -> bool: return n is Page)[0] as Page).call("_pick", "vortex")
	check("без мага его зовут: %s" % Roster.words(), Roster.count("mage") == 1 and Roster.count("sword") == 2)
	finish()
