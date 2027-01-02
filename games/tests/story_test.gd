extends Node
## Обычная игра и мастерская не мешают друг другу. godot --headless --fixed-fps 120 --path . res://tests/story_test.tscn -- play
var bad := 0; var n := 0
func ok(what: String, yes: bool) -> void:
	n += 1
	if not yes: bad += 1; print("НЕТ  ", what)
## Путь от ручья до телеги: всё ли проходимо, сработал ли обрыв, где герой начинает после гибели.
func _walk(duel: Duel) -> void:
	var h := duel.hero; var j := duel.journey; var w := duel.arena as OpenWorld
	ok("за водой хода нет", w.path(w.hero_at, Vector3(0, 0, -6.3)).is_empty() or w.over(Vector3(0, 0, -4.4)) > 0.0)
	var b := Goer.new(); b.map = w; h.set_brain(b)
	b.to = BuiltArena.v3(OpenWorld.CHECK)
	var fell := false
	for i in 120 * 40:
		await get_tree().physics_frame
		if j.scene == Journey.Scene.STUMBLE: fell = true
		if BuiltArena.v2(h.global_position).distance_to(OpenWorld.CHECK) < 0.8: break
	ok("чуть не оступился", fell)
	ok("дошёл до лагеря", j.checked and h.control)
	h.take_hit(Hit.make(Hit.Kind.BOLT, 999.0, null, h.chest()))
	ok("погиб", not h.alive())
	for i in 30: await get_tree().physics_frame
	duel.next()
	await get_tree().physics_frame
	ok("начинает у лагеря и без сцены", h.alive() and h.control and not j.busy() and BuiltArena.v2(h.global_position).distance_to(OpenWorld.CHECK) < 0.5)
	await _raid(duel, b)

func _kill(duel: Duel, list: Array[Fighter]) -> void:
	for f in list: f.take_hit(Hit.make(Hit.Kind.BOLT, 999.0, duel.hero, f.chest()))
	await get_tree().physics_frame
func _calm(duel: Duel) -> bool: return duel.enemies().size() == 27 and duel.enemies().all(func(f: Fighter) -> bool: return f.alive() and duel.journey.bands.calm(f))

## Трое в лагере, засада у телеги, лекарь и первое зелье.
func _raid(duel: Duel, b: Goer) -> void:
	var h := duel.hero; var j := duel.journey; var w := duel.arena as OpenWorld; var q := j.bands
	b.to = h.global_position
	for i in 150: await get_tree().physics_frame
	ok("все на местах и спокойны", _calm(duel) and not duel.enemies().any(duel.shown))
	ok("четверо сидят у огня", q.camp.foes.size() == 4 and q.camp.foes.all(func(f: Fighter) -> bool: return f.get("seated") == 1.0 and f.global_position.distance_to(BuiltArena.v3(OpenWorld.CAMP)) < 2.4))
	ok("издалека купол молчит", w.ward._hits.is_empty() and w.ward.up)
	b.to = BuiltArena.v3(OpenWorld.CAMP + Vector2(-0.5, 4.5))
	h.endless_hp = true
	for i in 120 * 6:
		await get_tree().physics_frame
		if q.camp.foes.all(func(f: Fighter) -> bool: return q.camp.garrison.mood_of(f) == Garrison.Mood.FIGHT): break
	ok("заметили и встали", q.camp.garrison.alarm and q.camp.foes.all(func(f: Fighter) -> bool: return q.camp.garrison.mood_of(f) == Garrison.Mood.FIGHT))
	ok("у телеги о нём не знают", not q.cart.garrison.alarm and q.cart.foes.all(q.calm))
	var hurt := [0.0]
	h.hurt.connect(func(_x: Hit, d: float) -> void: hurt[0] += d)
	for i in 120 * 5: await get_tree().physics_frame
	ok("дерутся", hurt[0] > 0.0)
	h.endless_hp = false
	h.hp = 30.0
	await _kill(duel, q.camp.foes)
	ok("победой это не считается", duel.state == Duel.State.FIGHT and h.control)
	ok("за каждого монеты", Purse.coins == OpenWorld.CAMP_KINDS.map(func(k: String) -> int: return Purse.PAY[k]).reduce(func(a: int, b: int) -> int: return a + b))
	b.to = BuiltArena.v3(OpenWorld.CAMP + Vector2(-1.0, 1.2))
	for i in 120 * 6: await get_tree().physics_frame
	ok("у костра зажило: %d" % h.hp, h.hp == h.hp_max)
	b.to = BuiltArena.v3(Vector2(46.5, -40.6))
	var glare := 0.0
	for i in 120 * 40:
		await get_tree().physics_frame
		glare = maxf(glare, j.day - j.eye)
		if h.global_position.distance_to(b.to) < 0.8 and j.eye > 0.99: break
	ok("на выходе слепит, потом проходит", glare > 0.5 and j.eye > 0.99 and j.day > 0.99)
	var blows := [0]
	for f in q.cart.foes: (f as Knight).blow_fell.connect(func(_a: Knight.Act) -> void: blows[0] += 1)
	for i in 120 * 6: await get_tree().physics_frame
	ok("ломают купол, героя не видят: %d ударов" % blows[0], blows[0] >= 6 and q.cart.foes.all(q.calm) and w.ward.up)
	ok("у купола стоят на местах", range(OpenWorld.BEATS).all(func(i: int) -> bool: return q.cart.foes[i].global_position.distance_to(BuiltArena.v3(OpenWorld.CART_FOES[i])) < 0.9))
	ok("с лекарем пока не поговорить", duel.village.on and w.folk[0].reach == 0.0)
	h.take_hit(Hit.make(Hit.Kind.BOLT, 999.0, null, h.chest()))
	for i in 30: await get_tree().physics_frame
	b.to = BuiltArena.v3(OpenWorld.CHECK)
	duel.next()
	for i in 90: await get_tree().physics_frame
	ok("погиб: снова перед лагерем, все на местах", _calm(duel) and h.potions == 0 and h.alive() and BuiltArena.v2(h.global_position).distance_to(OpenWorld.CHECK) < 1.0)
	b.to = BuiltArena.v3(OpenWorld.CART + Vector2(1.9, 3.0))
	h.global_position = b.to
	await _kill(duel, q.cart.foes)
	ok("отбил лекаря, лагерь ещё цел", q.saved and not w.ward.up and q.camp.foes.all(func(f: Fighter) -> bool: return f.alive()))
	for i in 10: await get_tree().process_frame
	ok("можно поговорить", duel.village.near == w.folk[0])
	duel.village.meet(w.folk[0])
	ok("говорит", duel.village.busy() and duel.village.talk.visible)
	duel.village._go(0); duel.village._go(0)
	ok("первое зелье, одно", h.potions == 1 and h.potions_max == 1 and duel.village._line == "given")
	duel.village.stop_talk()
	ok("разговор окончен", not duel.village.busy() and Story.stage == Story.Stage.CART)
	duel.village.meet(w.folk[0])
	ok("второго не даст", duel.village._line == "after" and not str(Talks.line("healer", "after")).contains("flask"))
	duel.village.stop_talk()
	h.hp = 20.0
	Input.action_press("potion")
	for i in 240: await get_tree().physics_frame
	Input.action_release("potion")
	h.take_hit(Hit.make(Hit.Kind.BOLT, 999.0, null, h.chest()))
	for i in 30: await get_tree().physics_frame
	duel.next()
	for i in 5: await get_tree().physics_frame
	ok("после спасения гоблинов у пещеры нет, зелье с ним", duel.enemies().size() == 20 and q.camp.foes.is_empty() and q.cart.foes.is_empty() and h.potions == 1 and h.alive() and h.global_position.distance_to(w.ward.global_position) < 8.0)

	await _road(duel, b)

## Дорога: прощание, огонёк, засада, камни, солдаты у костра.
func _road(duel: Duel, b: Goer) -> void:
	var h := duel.hero; var j := duel.journey; var w := duel.arena as OpenWorld; var q := j.bands
	b.to = h.global_position
	duel.village.meet(w.folk[0])
	duel.village._go(0); duel.village._go(0)
	ok("лекарь исчез, огонёк ведёт", Story.stage == Story.Stage.ROAD and not w.folk[0].visible and w.folk[0].reach == 0.0 and j.guide.on and not duel.village.busy())
	ok("от телеги до деревни есть путь", w.reaches(h.global_position, BuiltArena.v3(OpenWorld.HOME)))
	ok("на месте лекаря можно пройти", not w._guests.has("ward") and w.fits(BuiltArena.v3(OpenWorld.CART_FRIEND)))
	ok("засада пока спит", q.ambush.asleep == (q.ambush.mid.distance_to(h.global_position) > Bands.SLEEPS))
	b.to = BuiltArena.v3(Vector2(94, -42))
	var led := true
	for i in 120 * 30:
		await get_tree().physics_frame
		if i > 240 and h.global_position.distance_to(j.guide.global_position) > 7.0: led = false
		if h.global_position.distance_to(b.to) < 0.8: break
	ok("огонёк держится рядом и впереди", led and j.guide.ahead(BuiltArena.v2(h.global_position), 3.0).x > h.global_position.x + 2.0)
	ok("камень зажёгся, гоблины не заметили", j.rest == 2 and w.road.stones[2].lit and not w.road.stones[3].lit and q.ambush.foes.all(q.calm) and not q.ambush.foes.any(func(f: Fighter) -> bool: return f.visible))
	h.hp = 40.0
	b.to = BuiltArena.v3(OpenWorld.RESTS[2].stone + Vector2(0, 1.6))
	for i in 480: await get_tree().physics_frame
	ok("у камня зажило: %d" % h.hp, h.hp == h.hp_max)
	b.to = BuiltArena.v3(OpenWorld.AMBUSH)
	for i in 120 * 8:
		await get_tree().physics_frame
		if q.ambush.garrison.alarm: break
	ok("выскочили все разом", h.global_position.x > 100.0 and q.ambush.foes.all(q.awake) and q.ambush.foes.all(func(f: Fighter) -> bool: return f.visible) and q.ambush.foes.size() == 6)
	for i in 120: await get_tree().physics_frame
	ok("в бою огонёк гаснет и отлетает: %.2f, %.1f м" % [j.guide.glow, h.global_position.distance_to(j.guide.global_position)], j.guide.shy and j.guide.glow < 0.3 and h.global_position.distance_to(j.guide.global_position) > 3.0)
	h.take_hit(Hit.make(Hit.Kind.BOLT, 999.0, null, h.chest()))
	for i in 30: await get_tree().physics_frame
	duel.next()
	for i in 60: await get_tree().physics_frame
	ok("погиб в засаде: снова у камня, гоблины спрятались", h.global_position.distance_to(BuiltArena.v3(OpenWorld.RESTS[2].at)) < 12.0 and q.ambush.foes.size() == 6 and j.guide.on)
	b.to = h.global_position
	h.reset(BuiltArena.v3(OpenWorld.RESTS[2].at), BuiltArena.v3(OpenWorld.AMBUSH)); b.to = h.global_position
	var won: Array[String] = []
	q.won.connect(func(id: String) -> void: won.append(id))
	await _kill(duel, q.ambush.foes)
	ok("засада отбита", won == ["ambush"] and q.done.has("ambush"))
	b.to = BuiltArena.v3(Vector2(131, -42))
	for i in 120 * 25:
		await get_tree().physics_frame
		if h.global_position.distance_to(b.to) < 0.8: break
	ok("второй камень, солдаты спокойны", j.rest == 3 and q.fire.foes.size() == 4 and q.fire.foes.all(q.calm) and not q.fire.asleep)
	h.endless_hp = true
	b.to = BuiltArena.v3(OpenWorld.FIRE + Vector2(-2, 3))
	for i in 120 * 8:
		await get_tree().physics_frame
		if q.fire.garrison.alarm: break
	ok("солдаты подняли тревогу", q.fire.garrison.alarm)
	for i in 240: await get_tree().physics_frame
	h.endless_hp = false
	h.take_hit(Hit.make(Hit.Kind.BOLT, 999.0, null, h.chest()))
	for i in 30: await get_tree().physics_frame
	b.to = BuiltArena.v3(OpenWorld.RESTS[3].at)
	duel.next()
	for i in 30: await get_tree().physics_frame
	ok("погиб у костра: у второго камня, засады больше нет", h.global_position.distance_to(BuiltArena.v3(OpenWorld.RESTS[3].at)) < 1.0 and q.ambush.foes.is_empty() and q.fire.foes.size() == 4 and duel.enemies().size() == 14)
	await _kill(duel, q.fire.foes)
	ok("костёр отбит", won == ["ambush", "fire"])
	b.to = BuiltArena.v3(OpenWorld.GATE + Vector2(-1, 0))
	for i in 120 * 25:
		await get_tree().physics_frame
		if h.global_position.distance_to(b.to) < 0.8: break
	ok("дошёл до ворот", h.global_position.distance_to(b.to) < 0.8 and j.rest == 4)

class Goer extends Brain:
	var map: Place; var to := Vector3.ZERO; var way: PackedVector2Array; var i := 0
	func think(it: Intent, _dt: float) -> void:
		var h: Fighter = get_parent()
		if way.is_empty() or i % 60 == 0: way = map.path(h.global_position, to)
		i += 1
		while way.size() > 1 and BuiltArena.v2(h.global_position).distance_to(way[0]) < 0.6: way.remove_at(0)
		var d := (BuiltArena.v3(way[0]) if not way.is_empty() else to) - h.global_position
		it.move = Vector2(d.x, d.z).limit_length(1.0); it.aim = h.global_position + d * 3.0 + Vector3.UP

func _ready() -> void:
	ok("обычная игра", Story.on)
	ok("свои файлы", Story.file("purse") == "user://story_purse.cfg")
	Purse.keeps = false
	var roster := FileAccess.get_file_as_bytes(Settings.ROSTER_PATH)
	var c := ConfigFile.new(); c.load(Settings.PATH); c.set_value("game", "level", 3); c.save(Settings.PATH)
	Settings.save(); Settings.save_rules(); Settings.save_kit(); Settings.save_roster()
	c = ConfigFile.new(); c.load(Settings.PATH)
	ok("общий файл цел", int(c.get_value("game", "level", 0)) == 3)
	ok("враги мастерской целы", FileAccess.get_file_as_bytes(Settings.ROSTER_PATH) == roster)
	Duel.hurry = true
	var duel := (load("res://scenes/duel.tscn") as PackedScene).instantiate() as Duel
	add_child(duel)
	while not duel.menu.visible: await get_tree().process_frame
	ok("на заставке без врагов", duel.enemies().is_empty())
	duel.menu._play()
	for i in 10: await get_tree().physics_frame
	var h := duel.hero
	var j := duel.journey
	ok("сцена пробуждения", duel.state == Duel.State.FIGHT and j.scene == Journey.Scene.WAKE and not h.control and not duel.hud.visible)
	for i in 60: await get_tree().process_frame
	var key := InputEventKey.new(); key.keycode = KEY_SPACE; key.pressed = true
	get_viewport().push_input(key)
	await get_tree().physics_frame
	ok("клавиша её пропускает", h.control and not j.busy() and duel.hud.visible and duel.camera.hold == 0.0)
	ok("монет нет", Purse.coins == 0)
	ok("маны 100", h.mana_max() == 100.0)
	ok("зелий нет", h.potions == 0)
	ok("мана-снаряд и рывок", Kit.slots.filter(func(q: String) -> bool: return q != "") == ["bolt", "dash"])
	for a: String in ["flame", "pillar", "shield"]:
		Input.action_press(a)
		for i in 20: await get_tree().physics_frame
		Input.action_release(a)
	ok("пустые места молчат", h.mana == 100.0 and h.act == Mage.Act.NONE)
	Input.action_press("bolt")
	for i in 40: await get_tree().physics_frame
	Input.action_release("bolt")
	ok("мана-снаряд", h.mana < 100.0)
	await _walk(duel)
	for a: String in ["tree", "hero", "chart", "rules"]:
		var e := InputEventAction.new(); e.action = a; e.pressed = true
		duel._unhandled_input(e)
		ok("страница " + a, duel.menu.is_open() == (a != "rules") and duel.menu.page == ("" if a == "rules" else a) and get_tree().paused == duel.menu.is_open())
		if duel.menu.is_open(): duel.menu.back()
	duel.pause()
	ok("пауза", duel.menu.page == "pause")
	duel.menu._quit_to_title()
	await get_tree().process_frame
	ok("снова заставка", duel.state == Duel.State.TITLE and duel.menu.page == "title" and not get_tree().paused)
	duel.menu._play()
	for i in 5: await get_tree().physics_frame
	ok("новая игра забывает прежнюю", Purse.coins == 0 and duel.hero.potions == 0 and not duel.journey.bands.saved and duel.enemies().size() == 27)
	print("итог: %d из %d" % [n - bad, n])
	get_tree().quit()
