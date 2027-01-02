extends Node3D
## Бои бота за героя против рыцарей, без картинки. Проверяет, сколько рыцарей он тянет, и ловит ошибки.
## godot --headless --fixed-fps 60 --path . res://tests/crowd.tscn -- n=10 knights=3 mage=0 sips=0 seed=1 map=outpost
## Герой бьёт по толпе волной или веером: area=wave, area=blade_fan. Режим: mode=1 огненный, 2 ледяной
## Другие враги: foes=shield,archer,heavy вместо knights=. Сколько стоит процессору толпа: endless=1 limit=20 n=1
var n := 10; var many := 3; var lv := 0; var school := 0; var sips := false; var react := 0.28; var alert := 0.65; var seed_ := 1; var limit := 150.0; var trace := false; var map := "arena"; var place: Place; var kinds: Array[String] = []; var endless := false; var since := 0; var steps := 0
var body_of := {sword = Knight, shield = ShieldKnight, heavy = HeavyKnight, archer = Archer, spear = SpearKnight, spear_strong = SpearKnight, hammer = HammerKnight, marksman = Marksman, thief = Thief, thief_strong = Thief, goblin = Goblin, goblin_stone = StoneGoblin, goblin_archer = GoblinArcher, goblin_dagger = DaggerGoblin, hobgoblin = Hobgoblin, orc = Orc}
var hero: Mage; var foe: Mage; var knights: Array[Knight] = []; var squad := Squad.new(); var bot := CrowdBot.new(); var t := 0.0; var round_ := 0; var cov: Array[Vector3] = []
var res := []; var got := {}; var blows := {}; var own := 0.0; var broken := 0; var by_mage := 0.0; var from_mage := 0.0; var worst := 0; var stuck := 0.0; var _was := {}; var died := {}; var thrown := {}; var mates := {}
var mode := 0; var casts := 0; var caught := {}; var loosed := 0; var struck := 0; var dealt := 0.0; var by := {}
func _ready() -> void:
	Rules.use("new"); Fx.world = self
	for s in OS.get_cmdline_user_args():
		var kv := s.split("=")
		match kv[0]:
			"n": n = int(kv[1])
			"knights": many = int(kv[1])
			"foes": kinds.assign(Array(kv[1].split(","))); many = kinds.size()
			"mage": lv = int(kv[1])
			"school": school = int(kv[1])
			"sips": sips = kv[1] == "1"
			"react": react = float(kv[1])
			"alert": alert = float(kv[1])
			"seed": seed_ = int(kv[1])
			"trace": trace = kv[1] == "1"
			"map": map = kv[1]
			"limit": limit = float(kv[1])
			"endless": endless = kv[1] == "1"
			"area": bot.area = kv[1]
			"mode": mode = int(kv[1])
			"err": bot.err = float(kv[1])
			"idle": bot.idle = float(kv[1])
			_:
				if Rules.chosen.has(kv[0]): Rules.pick(kv[0], int(kv[1]))
				else: (Balance as GDScript).set(kv[0], float(kv[1]) if kv[1].contains(".") else int(kv[1]))   # число из Balance прямо: KNIGHT_HP=60.0
	Engine.physics_ticks_per_second = 60
	seed(seed_)
	place = Maps.build(map); add_child(place); cov = place.covers
	hero = _body(Mage.new()) as Mage; hero.is_player = true; hero.set_brain(bot); bot.sips = sips; bot.react = react; bot.alert = alert; bot.covers = cov
	hero.hurt.connect(func(h: Hit, d: float) -> void: var k: String = Hit.Kind.keys()[h.kind]; got[k] = got.get(k, 0.0) + d; if h.source == foe and foe: from_mage += d)
	if lv > 0:
		foe = _body(GoblinShaman.new() if lv == 9 else Mage.new()) as Mage          # mage=9: гоблин-шаман
		var ab := ShamanBrain.new() if lv == 9 else AIBrain.new(); foe.set_brain(ab); ab.covers = cov; ab.view = func(p: Vector3) -> float: return CameraRig.beyond(hero.global_position, p)
		ab.fight(hero, ShamanBrain.level() if lv == 9 else AILevel.get_level(lv, school as AILevel.School)); foe.mercy = Balance.SHAMAN_MERCY if lv == 9 else 1.0
	for i in many:
		var id := kinds[i] if i < kinds.size() else "sword"; var kn: Knight = body_of[id].new(); if id.ends_with("_strong"): kn.set("veteran", true)
		var k := _body(kn) as Knight; knights.append(k)
		var b: KnightBrain = Foes.brain_for(k); k.set_brain(b); b.covers = cov; b.view = func(p: Vector3) -> float: return CameraRig.beyond(hero.global_position, p)
		k.act_started.connect(func(a: Knight.Act) -> void: var q: String = Knight.Act.keys()[a]; blows[q] = blows.get(q, 0) + 1)
		k.died.connect(func(h: Hit) -> void: var q: String = Hit.Kind.keys()[h.kind]; died[q] = died.get(q, 0) + 1)
		k.blow_broken.connect(func(_a: Knight.Act) -> void: broken += 1)
		k.blow_landed.connect(func(m: Fighter, a: Knight.Act) -> void: var q: String = Knight.Act.keys()[a] + (" попал" if m == hero else " по своему"); blows[q] = blows.get(q, 0) + 1)
		if k.has_signal("loosed"): k.connect("loosed", func(p: Arrow) -> void: loosed += 1; p.burst.connect(func(_a: Vector3, _n: Vector3, m: Fighter) -> void: if m == hero: struck += 1))
		k.hurt.connect(func(h: Hit, d: float) -> void:
			if h.source == hero:
				dealt += d; var w: String = Hit.Kind.keys()[h.kind]; by[w] = by.get(w, 0.0) + d
				if h.kind == Hit.Kind.BLADE: caught[[k, casts]] = true
			if h.source is Knight: own += d
			elif h.source == foe and foe: by_mage += d; var q: String = Hit.Kind.keys()[h.kind]; mates[q] = mates.get(q, 0.0) + d)
	hero.act_started.connect(func(a: int) -> void: var q: String = Mage.Act.keys()[a]; thrown[q] = thrown.get(q, 0) + 1)
	hero.bolt_fired.connect(func(_p: Projectile) -> void: thrown["BOLT"] = thrown.get("BOLT", 0) + 1)
	hero.act_started.connect(func(a: int) -> void: if a == Mage.Act.WAVE or a == Mage.Act.SPELL: casts += 1)
	add_child(squad)
	var all: Array[Fighter] = []; for k in knights: all.append(k)
	if foe: all.append(foe)
	bot.foes = all
	print("колонны ", cov)
	await get_tree().physics_frame
	_start()
func _body(f: Fighter) -> Fighter:
	var c := CollisionShape3D.new(); var s := CapsuleShape3D.new(); s.radius = f.hit_radius(); s.height = 1.8; c.shape = s; c.position.y = 0.92; f.add_child(c); add_child(f); return f
func _start() -> void:
	t = 0.0; round_ += 1
	for g: String in ["projectiles", "pillars", "vortexes", "rifts"]: for x in get_tree().get_nodes_in_group(g): x.queue_free()
	var out := place as Outpost
	var from := place.hero_at if out == null else Vector3(0, 0, 9)
	hero.reset(from, place.foe_at); hero.control = true; hero.set_mode(mode as Mage.Mode)
	if foe: foe.potions_max = 0; foe.reset(place.foe_at + Vector3(0, 0, -2.5) if out == null else Vector3(0, 0, -21.6), from); foe.control = true; (foe.brain as AIBrain).restart()
	for i in many: knights[i].reset(Squad.start_at(i, many, from, 8.4) if out == null else out.spot(i, many, false), from); knights[i].control = true
	var with: Array[Mage] = []; if foe: with.append(foe)
	squad.gather(knights, hero, with)
	if endless: since = Time.get_ticks_usec(); for f in Combat.fighters(self): f.endless_hp = true
func _physics_process(dt: float) -> void:
	if round_ == 0: return
	t += dt; steps += 1
	worst = maxi(worst, knights.filter(func(k: Knight) -> bool: return k.winding()).size())
	for k in knights:
		if k.alive() and hero.alive() and k.act == Knight.Act.NONE and Squad.head(k).role == KnightBrain.Role.PRESS and k.global_position.distance_to(hero.global_position) > 3.5 and k.velocity.length() < 0.5: stuck += dt
	if trace and round_ == 1 and Engine.get_physics_frames() % 15 == 0: print("%.1f герой %d (%.1f %.1f) " % [t, hero.hp, hero.global_position.x, hero.global_position.z], " | ".join(knights.map(func(k: Knight) -> String: return "%d %s %s %.1f" % [k.hp, KnightBrain.Role.keys()[Squad.head(k).role], Knight.Act.keys()[k.act], k.global_position.distance_to(hero.global_position)])))
	var left := knights.filter(func(k: Knight) -> bool: return k.alive()).size() + (1 if foe and foe.alive() else 0)
	if hero.alive() and left > 0 and t < limit: return
	res.append([hero.alive() and left == 0, t, hero.hp, left])
	if round_ < n: _start(); return
	var wins := res.filter(func(r: Array) -> bool: return r[0]).size(); var time := 0.0; var hp := 0.0; var alive := 0.0
	for r: Array in res: time += r[1]; hp += r[2]; alive += r[3]
	print("ИТОГ %s %d маг %d зелья %d: победил %d из %d, бой %.0f с, осталось здоровья %.0f, врагов %.1f, вместе замахивались %d, стояли без дела %.1f с" % [",".join(kinds) if kinds.size() > 0 else "рыцарей", many, lv, int(sips), wins, n, time / n, hp / n, alive / n, worst, stuck])
	print("  за один удар по толпе задел %.2f, ударов %d; стрелы %d из %d; урон врагам %.1f в секунду, герою %.1f в секунду" % [caught.size() / maxf(casts, 1.0), casts, struck, loosed, dealt / time, got.values().reduce(func(a: float, b: float) -> float: return a + b, 0.0) / time])
	if endless: print("  шаг боя %.2f мс" % ((Time.get_ticks_usec() - since) / 1000.0 / steps))
	if foe: print("  от мага рыцарям ", mates)
	print("  урон героя ", by)
	print("  умерли от ", died, " герой делал ", thrown)
	print("  получил ", got, "\n  удары ", blows, " сбито ", broken, " урон своим мечом %d, от мага рыцарям %d, от мага герою %d" % [own, by_mage, from_mage])
	get_tree().quit()
