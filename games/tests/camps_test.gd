extends "res://tests/bench.gd"
## Лагеря гоблинов: составы по правилам, формы проходимы, задели одного и поднялись все, после победы новый лагерь.
## godot --headless --fixed-fps 120 --path . res://tests/camps_test.tscn -- part=mixes|forms|cry
var part := ""
func _ready() -> void:
	for s in OS.get_cmdline_user_args(): if s.begins_with("part="): part = s.substr(5)
	seed(3)
	if part in ["", "mixes"]: _mixes()
	if part in ["", "forms"]: await _forms()
	if part in ["", "cry"]: await _cry()
	finish()
# ---------------------------------------------------------------- составы
func _mixes() -> void:
	var rng := RandomNumberGenerator.new()
	for size: String in Camps.SIZES: for step in 3:
		var wrong := 0; var seen := {}; var orcs := 0; var lo := INF; var hi := 0.0; var most_hob := 0; var most_mag := 0
		for i in 400:
			rng.seed = i; var k := Camps.roll(size, step, rng)
			if not Camps.suits(k, size, step): wrong += 1
			orcs += int(k.get("orc", 0)); seen[str(k)] = true; lo = minf(lo, Camps.sum(k)); hi = maxf(hi, Camps.sum(k)); most_hob = maxi(most_hob, k.get("hobgoblin", 0)); most_mag = maxi(most_mag, k.get("goblin_shaman", 0))
		check("%s, %s: по правилам все 400, очков %d..%d, хобгоблинов до %d, шаманов до %d, разных составов %d" % [Camps.SIZES[size].full, Camps.STEPS[step].to_lower(), lo, hi, most_hob, most_mag, seen.size()], wrong == 0 and seen.size() > 3 and (orcs == 0 or Foes.LIST.has("orc")))
	check("правила ловят чужой состав", not Camps.suits({goblin = 30}, "small", 1) and not Camps.suits({goblin = 2, goblin_stone = 3, hobgoblin = 1}, "small", 1) and Camps.suits({goblin = 3, goblin_dagger = 1, hobgoblin = 1}, "small", 1))
	var same := 0; var odd := 0
	for i in 40: for size: String in Camps.SIZES:
		var d := Camps.deal(size, i % 3, 4, i)
		for a in 4: for b in a: if d[a].kinds == d[b].kinds: same += 1
		for q in d: if Maps.CAMPS[q.map].size != size or Camps.kinds_of(Camps.crew(q.kinds)) != q.kinds: odd += 1
	check("в четвёрке одинаковые %d раз, чужая форма или потерянный гоблин %d раз" % [same, odd], same == 0 and odd == 0)
# ---------------------------------------------------------------- формы
func _forms() -> void:
	var rng := RandomNumberGenerator.new()
	for id: String in Maps.CAMPS:
		var bad_ := PackedStringArray(); var near := INF; var tight := INF
		for look in 6:
			Camps.look = look; rng.seed = look
			var p := Maps.build(id) as GoblinCamp; add_child(p); await get_tree().physics_frame
			var kinds := Camps.roll(Maps.CAMPS[id].size, 2, rng); var crew_ := Camps.crew(kinds)
			for i in crew_.size(): if crew_[i].kind == "hobgoblin" and i % 2 == 0: crew_[i].kind = "orc"     # орку нужно больше места
			var at := p.posts(crew_)
			if not p.fits(p.hero_at) or not p.fits(p.show_at): bad_.append("%d: герою негде стоять" % look)
			for i in at.size():
				var what := "%d: %s %.1f %.1f" % [look, crew_[i].kind, at[i].x, at[i].z]
				if not p.fits(at[i]): bad_.append(what + " в стене")
				elif crew_[i].kind == "orc" and p.space(at[i]) < 0.6: bad_.append(what + " тесно")
				if not p.reaches(p.hero_at, at[i]): bad_.append(what + " не дойти")
				if not p.guarded(at[i]): bad_.append(what + " вне своей земли")
				near = minf(near, at[i].distance_to(p.hero_at) - (11.25 if crew_[i].kind == "goblin_shaman" else 8.25))
				for k in i: tight = minf(tight, at[i].distance_to(at[k]))
			var mages := range(at.size()).filter(func(i: int) -> bool: return crew_[i].kind == "goblin_shaman").map(func(i: int) -> Vector3: return at[i])
			for a in mages.size(): for b in a: if mages[a].distance_to(mages[b]) < 7.0: bad_.append("%d: шаманы рядом, %.1f м" % [look, mages[a].distance_to(mages[b])])
			for list: Array in [p.thrones, p.strong, p.far, p.guards, p.seats]: for q: Vector2 in list: if not p.fits(Place.now.v3(q)): bad_.append("%d: место %.1f %.1f занято" % [look, q.x, q.y])
			p.queue_free(); await get_tree().process_frame
		check("%s: все стоят, ближе %.1f м друг к другу нет, до взгляда у входа запас %.1f м" % [Maps.title_of(id), tight, near], bad_.is_empty() and near > 0.5 and tight > 1.0)
		for s in bad_.slice(0, 8): print("        ", s)
# ---------------------------------------------------------------- тревога и новый лагерь
func _cry() -> void:
	Wardrobe.worn = {look = "guy"}; Rules.use("new"); Settings.reset_keys(false); Settings.map = "arena"
	duel = (load("res://scenes/duel.tscn") as PackedScene).instantiate(); add_child(duel)
	while not duel.menu.visible: await get_tree().process_frame
	h = duel.hero
	for id: String in ["camp_meadow_medium", "camp_cave_large", "camp_wood_small"]:
		for kill: bool in [false, true]:
			var plan: Dictionary = {}
			for i in 40: plan = Camps.deal(Maps.CAMPS[id].size, 1, 1, i)[0]; if plan.map == id: break
			duel.menu.close()
			await duel.choose_camp(plan)
			duel.start(); await wait(0.5)
			h.set_brain(Brain.new()); h.endless_hp = true
			var gs := duel.siege.garrison.guards
			var calm := gs.all(func(g: Garrison.Guard) -> bool: return g.mood == Garrison.Mood.CALM)
			check("%s: в бою %d из %d, герой у входа, все спокойны, сидят %d" % [Maps.title_of(id), duel.enemies().size(), Camps.heads(plan.kinds), gs.filter(func(g: Garrison.Guard) -> bool: return g.who is Goblin and g.who.seated > 0.5).size()], calm and duel.arena.id == id and Camps.kinds_of(Roster.list) == plan.kinds and duel.enemies().size() == Camps.heads(plan.kinds))
			var one := duel.enemies()[-1]
			var hit := Hit.make(Hit.Kind.BOLT, 999.0 if kill else 3.0, h, one.global_position)
			one.take_hit(hit); await wait(0.05)
			var up := gs.filter(func(g: Garrison.Guard) -> bool: return g.who.alive() and g.mood in [Garrison.Mood.FIGHT, Garrison.Mood.NOTICED]).size(); var left := gs.filter(func(g: Garrison.Guard) -> bool: return g.who.alive()).size()
			check("%s одного: через 0,05 с поднялись %d из %d" % ["убил" if kill else "ударил", up, left], up == left and duel.siege.garrison.alarm and one.alive() != kill)
			await wait(1.2)
			check("через секунду никто не сидит", gs.all(func(g: Garrison.Guard) -> bool: return not g.who is Goblin or g.who.seated < 0.05))
			if not kill: continue
			for f_ in duel.enemies(): if f_.alive(): f_.take_hit(Hit.make(Hit.Kind.BOLT, 9999.0, h, f_.global_position))
			await wait(1.0)
			check("все упали: победа, игра зовёт в новый лагерь", duel.state == Duel.State.WON and duel.siege.marks.hint.contains("новый"))
			var was := Camps.now
			duel.next(); await wait(1.5)
			check("Enter: %s, %s, бой идёт" % [Maps.title_of(Settings.map), Camps.words(Camps.sum(Camps.now.kinds))], Camps.now != was and Camps.now.size == was.size and Camps.now.step == was.step and duel.arena.id == Camps.now.map and duel.state == Duel.State.FIGHT)
	Settings.save_roster(); var kept := Camps.now; var size := Camps.size; Camps.now = {}; Camps.look = -1; Roster.all = {}
	Settings._load_roster()
	check("после перезапуска тот же лагерь", Camps.now == kept and Camps.look == kept.look and Camps.untouched() and Camps.size == kept.size)
