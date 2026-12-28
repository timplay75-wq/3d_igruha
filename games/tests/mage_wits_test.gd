extends "res://tests/bench.gd"
## Случайные наборы магов, маг ветра и льда, ответ на снаряды героя, и как рыцари обходят огонь и уходят из-под удара своего мага.
## godot --headless --fixed-fps 120 --path . res://tests/mage_wits_test.tscn
const S := AILevel.School
func mage(rank: int, school: int, kit: Array[String] = []) -> void:
	Roster.list = [Roster.one(Roster.MAGE, rank, school)]
	duel._books.clear()
	if not kit.is_empty(): duel._books["0 %d %d" % [rank, school]] = kit
	duel.start()
	while duel.state != Duel.State.FIGHT: await get_tree().physics_frame
	f = duel.foe
	h.endless_hp = true; h.endless_mana = true; f.endless_hp = true; f.endless_mana = true
func deals() -> void:
	for school: int in [S.FIRE, S.WIND, S.BOTH, S.COLD]:
		for rank in [1, 2, 3]:
			var bad := []; var kits := {}; var bare := 0; var plain := 0; var bolts := 0
			for i in 400:
				var k := Spellbook.deal(school, rank)
				kits[",".join(k)] = true
				bare += int(not k.has("shield")); bolts += int(k.has("bolt")); plain += int(not ["fire_mode", "ice_mode", "chill"].any(k.has))
				var alien := k.filter(func(id: String) -> bool: return Spellbook.PLAN.has(id) and not Spellbook.REST[school].has(id))
				var twice := k.any(func(id: String) -> bool: return k.count(id) > 1)
				var quick := k.any(func(id: String) -> bool: return Spellbook.QUICK[school].has(id))
				var pair := (Spellbook.PAIRS[school] as Array).any(func(p: Array) -> bool: return p.all(k.has))
				var two: bool = school in [S.FIRE, S.WIND] or [Spells.School.WIND, Spells.School.ICE if school == S.COLD else Spells.School.FIRE].all(func(q: int) -> bool: return k.any(func(id: String) -> bool: return Spellbook.PLAN.has(id) and Spellbook.of(id) == q))
				var needs := k.all(func(id: String) -> bool: return not Spellbook.NEEDS.has(id) or Spellbook.NEEDS[id].any(k.has) or Spellbook.PAIRS[school].any(func(p: Array) -> bool: return p.has(id) and p.all(k.has)))
				if not alien.is_empty() or twice or not quick or not pair or not two or not needs or k.size() != Spellbook.MANY[rank - 1]: bad.append(k)
			check("%s, уровень %d: разных наборов %d, без щита %d%%, без режима %d%%, с мана-снарядом %d%%, нескладных %s" % [AILevel.SCHOOLS[school], rank, kits.size(), bare / 4, plain / 4, bolts / 4, bad.slice(0, 3)],
				bad.is_empty() and kits.size() > 25 and bare > 8 and bare < 70 and plain > 100 and plain < 380 and bolts > 20 and bolts < 330)
	check("у мага льда набор прежний", Spellbook.deal(S.ICE, 3).is_empty())
func books() -> void:
	await mage(3, S.BOTH)
	var first := duel.foe_level().kit.duplicate()
	duel._finish(Duel.State.LOST); duel.start(); await wait(0.1)
	check("после поражения набор тот же", duel.foe_level().kit == first)
	duel._go(); duel._finish(Duel.State.WON); duel.start(); await wait(0.1)
	check("после победы набор другой", duel.foe_level().kit != first)
	Rules.pick("foe_kit", 0); await mage(3, S.BOTH)
	check("правило «всегда одни»: набор прежний", duel.foe_level().kit.is_empty() and duel.ai().knows == [AIBrain.Plan.BLADE, AIBrain.Plan.FIREBALL, AIBrain.Plan.FLAME, AIBrain.Plan.VORTEX, AIBrain.Plan.MELEE])
	Rules.pick("foe_kit", 2)
## Каждый новый скилл маг хоть раз применяет по-настоящему.
func uses() -> void:
	for q: Array in [[S.FIRE, ["fire_swarm", "fire_wall", "meteor", "fire_ring", "phoenix", "fire_mode"]], [S.WIND, ["drill", "sweep", "rift", "wave", "blade_fan"]], [S.WIND, ["bolt", "wind_step", "wind_pull", "hurricane", "sweep"]], [S.COLD, ["icicle", "blade", "ice_breath", "wind_pull", "ice_mode", "chill"]]]:
		var kit: Array[String] = []; kit.assign(q[1])
		await mage(3, q[0], kit)
		h.set_brain(Brain.new())
		var done := {}
		var hear := func(id: String) -> void: done[id] = true
		var act := func(a: Mage.Act) -> void: done[{Mage.Act.DRILL: "drill", Mage.Act.SWEEP: "sweep", Mage.Act.RIFT: "rift", Mage.Act.WAVE: "wave", Mage.Act.BLADE: "blade", Mage.Act.BOLT: "bolt"}.get(a, "")] = true
		f.spell_cast.connect(hear); f.act_started.connect(act)
		for i in 180:
			await wait(1.0)
			if kit.all(func(id: String) -> bool: return done.has(id)): break
			if i % 6 == 5: h.global_position = f.global_position + (Vector3.ZERO - f.global_position).normalized() * [2.2, 5.0, 8.0][i / 6 % 3]
		f.spell_cast.disconnect(hear); f.act_started.disconnect(act)
		check("%s применил всё, что умеет: не применил %s" % [duel.foe_level().title, kit.filter(func(id: String) -> bool: return not done.has(id))], kit.all(func(id: String) -> bool: return done.has(id)))
## Фаерболы героя летят в архимага: сколько он встретил своей магией.
func answers() -> void:
	for q: Array in [[3, ["blade", "wave", "hurricane", "wind_pull", "sweep"]], [1, ["blade", "wave", "hurricane", "wind_pull", "sweep"]]]:
		var kit: Array[String] = []; kit.assign(q[1])
		await mage(q[0], S.WIND, kit)
		h.set_brain(Brain.new())
		var met := 0
		for i in 30:
			f.reset(Vector3(0, 0, -5), Vector3(0, 0, 5)); f.control = true; h.reset(Vector3(0, 0, 6), Vector3(0, 0, -5))
			var b := duel.ai(); b.restart(); b._opening = false; b._gap = 9.0
			await wait(0.5)
			h.yaw = atan2(f.global_position.x - h.global_position.x, f.global_position.z - h.global_position.z)
			Projectile.spawn(h, Projectile.Kind.FIREBALL, 0.6)
			for j in 100:
				await get_tree().physics_frame
				if b._threats.values().any(func(t: AIBrain.Threat) -> bool: return t.answered and t.dash_checked): met += 1; break
			for p in get_tree().get_nodes_in_group("projectiles"): p.queue_free()
		check("уровень %d ответил своей магией на %d фаерболов из 30" % [q[0], met], met >= 6 if q[0] == 3 else met == 0)
## Стена огня между рыцарем и героем: обходит, а не идёт насквозь.
func walks() -> void:
	for kind: String in ["sword", "heavy", "archer"]:
		var burnt := 0; var came := 0
		for i in 8:
			Roster.list = [Roster.one(kind)]; duel.start()
			while duel.state != Duel.State.FIGHT: await get_tree().physics_frame
			var k := duel.knights[0]; h.endless_hp = true; k.endless_hp = true; h.set_brain(Brain.new())
			h.reset(Vector3(0, 0, 5), Vector3(0, 0, -5)); k.reset(Vector3(0, 0, -5), Vector3(0, 0, 5))
			(k.brain as KnightBrain)._lunge_in = 99.0
			var z := Burning.new(); z.a = Vector3(-2.5, 0, 0); z.b = Vector3(2.5, 0, 0); z.wide = 0.6; z.burn = 30.0; z.dps = 1.0; z.place(h, "fire_wall", Vector3.ZERO)
			var hit := [false]; var on := func(x: Hit, _d: float) -> void: hit[0] = hit[0] or x.ground
			k.hurt.connect(on)
			for j in 60:
				await wait(0.1)
				if k.global_position.distance_to(h.global_position) < 3.0: came += 1; break
			k.hurt.disconnect(on); burnt += int(hit[0]); z.queue_free()
		check("%s: обжёгся %d раз из 8, дошёл %d" % [kind, burnt, came], burnt <= (2 if kind == "sword" else 0) and (came >= 5 or kind == "archer"))
## Свой маг заряжает фаербол, а рыцарь стоит возле героя: к броску отойдёт.
func steps_out() -> void:
	for kind: String in ["sword", "heavy"]:
		var out := 0
		for i in 12:
			Roster.list = [Roster.one(Roster.MAGE, 3, S.FIRE), Roster.one(kind)]; duel.start()
			while duel.state != Duel.State.FIGHT: await get_tree().physics_frame
			var k := duel.knights[0]; f = duel.foe; h.endless_hp = true; k.endless_hp = true; h.set_brain(Brain.new())
			f.set_brain(Hands.new()); (f.brain as Hands).does = func(it: Intent) -> void: it.fireball = f.charge < 1.0; it.aim = h.chest(); it.ground = h.global_position
			h.reset(Vector3(0, 0, 5), Vector3(0, 0, -5)); f.reset(Vector3(0, 0, -6), Vector3(0, 0, 5)); f.control = true; k.reset(Vector3(0.6, 0, 3.2), Vector3(0, 0, 5)); k.control = true
			while f.act == Mage.Act.NONE: await get_tree().physics_frame
			while f.act == Mage.Act.CHARGE: await get_tree().physics_frame
			await wait(0.6)
			out += int(k.global_position.distance_to(h.global_position) > Balance.FIREBALL_BLAST_MAX * 0.85)
			f.set_brain(AIBrain.new()); duel._brief(f)
		check("%s ушёл из-под шара своего мага %d раз из 12" % [kind, out], out >= (5 if kind == "sword" else 9))
func _ready() -> void:
	Rules.use("new"); Settings.map = "arena"; seed(7); crew(2)
	deals()
	duel = (load("res://scenes/duel.tscn") as PackedScene).instantiate(); add_child(duel)
	while not duel.menu.visible: await get_tree().process_frame
	h = duel.hero; duel.menu.close(); h.set_brain(Brain.new())
	var only := ""
	for s in OS.get_cmdline_user_args(): if s.begins_with("only="): only = s.trim_prefix("only=")
	for part: Callable in [books, uses, answers, walks, steps_out]: if only == "" or only == part.get_method(): await part.call()
	finish()
