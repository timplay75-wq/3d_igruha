extends Node
## Деревня на общей карте: затемнение, отстройка, лекарь, монеты, щит, лавки. godot --headless --fixed-fps 60 --path . res://tests/homecoming_test.tscn -- play
var bad := 0; var n := 0
func ok(what: String, yes: bool) -> void:
	n += 1
	if not yes: bad += 1; print("НЕТ  ", what)
func sec(s: float) -> void: for i in int(s * Engine.physics_ticks_per_second): await get_tree().physics_frame

## Солдаты громят деревню, рыцарь вступает последним, гибель героя возвращает всех.
func _raid(duel: Duel) -> void:
	var h := duel.hero; var q := duel.journey.bands; var home := BuiltArena.v3(OpenWorld.HOME)
	var four := q.band("village"); var boss := q.band("village_chief")
	ok("все пятеро внутри", four.foes.size() == 4 and boss.foes.size() == 1 and (four.foes + boss.foes).all(func(f: Fighter) -> bool: return duel.arena.fits(f.global_position)))
	var blows := {}
	for f in four.foes + boss.foes: (f as Knight).blow_fell.connect(func(_a: Knight.Act) -> void: blows[f] = true)
	h.reset(home + Vector3(-24, 0, 0), home); h.control = true
	await sec(7.0)
	ok("громят, героя не видят: %d" % blows.size(), blows.size() == 4 and (four.foes + boss.foes).all(q.calm))
	ok("стоят на местах и целы", (four.foes + boss.foes).all(func(f: Fighter) -> bool: return f.hp == f.hp_max) and four.foes[0].global_position.distance_to(home + Vector3(-9, 0, -1.35)) < 0.9)
	h.endless_hp = true
	h.reset(home + Vector3(-13, 0, 1), home); h.control = true
	four.foes[2].take_hit(Hit.make(Hit.Kind.BOLT, 1.0, h, h.chest()))
	await sec(4.0)
	ok("тревога у четверых, рыцарь занят своим", four.garrison.alarm and four.foes.all(q.awake) and q.calm(boss.foes[0]))
	for i in 2: four.foes[i].take_hit(Hit.make(Hit.Kind.BOLT, 999.0, h, h.chest()))
	await sec(0.3)
	ok("осталось двое: рыцарь заметил", boss.garrison.mood_of(boss.foes[0]) != Garrison.Mood.CALM)
	await sec(2.0)
	ok("и дерётся в одном строю", boss.garrison.mood_of(boss.foes[0]) == Garrison.Mood.FIGHT and four.squad.members.has(boss.foes[0]))
	h.endless_hp = false
	h.take_hit(Hit.make(Hit.Kind.BOLT, 999.0, null, h.chest())); await sec(0.3); duel.next(); await sec(0.3)
	ok("погиб: у ворот, все пятеро снова громят", h.global_position.distance_to(home + Vector3(-27, 0, 0)) < 1.0 and (four.foes + boss.foes).size() == 5 and (four.foes + boss.foes).all(q.calm))
	h.reset(home + Vector3(-6, 0, 3), home); h.control = true
	for f: Fighter in four.foes + boss.foes: f.take_hit(Hit.make(Hit.Kind.BOLT, 999.0, h, h.chest()))
	ok("победа считается", q.done.has("village") and q.done.has("village_chief"))

## Поле «сколько до края» считают квадратами, пропуская далёкое. Сверяем с честным подсчётом.
func _field(w: OpenWorld) -> void:
	var t := Time.get_ticks_msec(); w._measure(); print("поле за %d мс" % (Time.get_ticks_msec() - t))
	var off := 0
	for i in range(0, w._edge.size(), 13):
		var p := w._box.position + Vector2(i % w._wide, i / w._wide) * BuiltArena.CELL
		var d := INF
		for k in w.outline.size(): d = minf(d, BuiltArena._to_line(p, w.outline[k], w.outline[(k + 1) % w.outline.size()]))
		if not Geometry2D.is_point_in_polygon(p, w.outline): d = -d
		for q: PackedVector2Array in w.pits: d = minf(d, BuiltArena._to_poly(p, q))
		for q: Array in w.lows: d = minf(d, BuiltArena._to_line(p, q[0], q[1]) - q[2] * 0.5)
		var e := w._edge[i]
		if absf(d) > BuiltArena.PLENTY and absf(e) >= BuiltArena.PLENTY and absf(e) < absf(d) + 0.001 and e * d > 0.0: continue   # далеко от всего: точно не считаем
		if absf(d - e) > 0.001: off += 1
	ok("поле сходится: мимо %d" % off, off == 0)

func tap(k: Key) -> void:
	for down: bool in [true, false]:
		var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = down
		Input.parse_input_event(e); await get_tree().process_frame; await get_tree().process_frame

## Меню персонажа в обычной игре: выучить щит, поставить, вкладки, пустые кружки.
func _menu(duel: Duel) -> void:
	var h := duel.hero; var m := duel.menu
	if m.is_open(): m.close()                                             # заставка, с которой тест не начинал
	ReadyTree.points = 2
	await tap(KEY_K)
	var t := m._root as TreePage
	ok("древо на K, видно только готовое", t != null and get_tree().paused and t.canvas.ready_made and not t._bar.mine.is_visible_in_tree())
	t._own(4, true)
	ok("мана-рывок учится и без щита", ReadyTree.has("mana_dash") and not ReadyTree.has("shield") and ReadyTree.points == 1 and ReadyTree.dash() == ReadyTree.Way.SAME)
	t._reset()
	t._own(3, true)
	ok("щит выучен и стоит на своём месте", ReadyTree.has("shield") and ReadyTree.points == 1 and Kit.slots == (["bolt", "", "", "", "shield"] as Array[String]))
	t._own(4, true)
	ok("мана-рывок выучен и стоит в пассивках", ReadyTree.points == 0 and ReadyTree.passives[0] == "mana_dash" and ReadyTree.dash() == ReadyTree.Way.SAME and not Kit.slots.has("mana_dash"))
	await tap(KEY_N)
	var p := m._root as HeroPage
	ok("N листает на персонажа", p != null and m.page == "hero")
	ok("скиллы только открытые", p._cards.keys() == ["bolt", "shield"])
	p._open("feet")
	ok("ботинок нет: пусто", (p._body.get_child(0) as Label).text == "Пусто")
	p._open("feet")
	ok("второй щелчок закрывает", p._place == "")
	HeroPage._slot = 0; p._put("shield")
	ok("щит и снаряд поменялись", Kit.slots == (["shield", "", "", "", "bolt"] as Array[String]))
	HeroPage._part = "passives"; p._refresh()
	ReadyTree.set_passive(3, "mana_dash")
	ok("пассивка переехала", ReadyTree.passives[0] == "" and ReadyTree.passives[3] == "mana_dash")
	ReadyTree.set_passive(3, "mana_dash")
	ok("и снялась", ReadyTree.dash() == ReadyTree.Way.OFF)
	p.locked = true; p._refresh(); HeroPage._slot = 0; p._put("bolt"); p._open("right"); p._wear("sword")
	ok("в бою не меняется", Kit.slots[0] == "shield" and not Wardrobe.worn.has("right"))
	p.locked = false; p._open("right"); HeroPage._part = "skills"
	HeroPage._slot = 0; p._put("bolt")
	await tap(KEY_M); ok("карта", m.page == "chart")
	await tap(KEY_ESCAPE); ok("Esc закрывает всё сразу", not m.is_open() and not get_tree().paused)
	# рывок всегда при герое, места среди пяти не занимает
	h.dash_charges = 2.0; await tap(KEY_SPACE); await sec(0.3)
	ok("рывок на своей клавише", h.dash_charges < 2.0 and not Kit.slots.has("dash"))
	# сброс: всё забыто, очки вернулись, учить можно заново
	ReadyTree.set_passive(0, "mana_dash"); h.shield = true
	await tap(KEY_K); t = m._root as TreePage
	t._reset()
	ok("сброс: очки вернулись, щита и мана-рывка нет", ReadyTree.points == 2 and not ReadyTree.grown() and not Kit.slots.has("shield") and ReadyTree.dash() == ReadyTree.Way.OFF and not h.shield and t.made.taken.keys() == [1, 2])
	t._reset(); ok("второй сброс очков не добавляет", ReadyTree.points == 2)
	t._own(3, true); t._own(4, true)
	ok("и выучено заново", ReadyTree.points == 0 and Kit.slots.has("shield") and ReadyTree.dash() == ReadyTree.Way.SAME)
	await tap(KEY_ESCAPE)

## Окно разговора у всех стоит на одном месте, сколько ни говори и ни заходи в лавку.
func _box(duel: Duel, w: OpenWorld) -> void:
	var life := duel.village; var box := life.talk; var off := PackedStringArray()
	for round_ in 2:
		for v: Villager in w.folk:
			if not v.visible: continue
			life.meet(v)
			for id: String in Talks.LINES[v.id]:
				life._say(id)
				for i in 3: await get_tree().process_frame
				var r := box._panel.get_global_rect()
				if absf(r.end.y - (box.size.y - 48.0)) > 1.0 or r.position.y < box.size.y * 0.4 or r.size.y > box._panel.get_combined_minimum_size().y + 1.0: off.append("%s/%s низ %d, высота %d" % [v.id, id, r.end.y, r.size.y])
			life.stop_talk()
	ok("окно разговора на месте: сбилось %d, %s" % [off.size(), ", ".join(off.slice(-4))], off.is_empty())

func _ready() -> void:
	var duel: Duel = (load("res://scenes/duel.tscn") as PackedScene).instantiate()
	add_child(duel)
	await get_tree().process_frame
	duel.play(true)
	duel.journey._finish()
	var w := duel.arena as OpenWorld; var h := duel.hero; var home := BuiltArena.v3(OpenWorld.HOME)
	var folk := w.folk.size(); var walls := w.solids.size()
	ok("сначала разрушена и пуста", not w.hamlet.whole and folk == 1 and w.dummies.is_empty())
	ok("щита нет", not Kit.slots.has("shield"))
	ok("внутрь можно войти", w.reaches(BuiltArena.v3(OpenWorld.GATE), home + Vector3(-3, 0, 2)))
	_field(w)
	await _raid(duel)
	await sec(2.0)
	ok("пока темнеет, герой стоит", duel.homecoming.busy and not h.control)
	await sec(4.5)
	ok("отстроена", w.hamlet.whole and Story.stage == Story.Stage.HOME and w.folk.size() == 7 and w.dummies.size() == 2 and w.hushed)
	ok("лекарь у телеги остался первым", w.folk[0].id == "healer")
	ok("герой перед лекарем", h.global_position.distance_to(duel.homecoming.healer().global_position) < 2.4 and h.control)
	ok("поле пересчитано", w.space(home + BuiltArena.v3(Hamlet.GUEST)) > 0.5 and w.space(home + Vector3(-13, 0, -10.9)) < 0.0)
	ok("до площадки дойти можно", w.reaches(h.global_position, home + Vector3(13, 0, 0)))
	var life := duel.village
	ok("лекарь заговорил сам", life.busy() and life._line == "hello")
	var was := Purse.coins
	life._go(1)
	ok("монеты", Purse.coins == was + Homecoming.COINS)
	life._go(0)
	await sec(1.5)
	ok("камера у манекенов", duel.camera.hold > 0.9 and life._line == "yard")
	life._go(0); life._go(0)
	ok("очко выдано, щита ещё нет", ReadyTree.points == 1 and not Kit.slots.has("shield") and life._line == "shield")
	life._go(0); life._go(0)
	await sec(1.5)
	ok("камера вернулась, разговор окончен", duel.camera.hold == 0.0 and not life.busy())
	await _menu(duel)
	life.meet(duel.homecoming.healer())
	ok("второй раз не дарит", Purse.coins == was + Homecoming.COINS and life._line == "after")
	life.stop_talk()
	await _box(duel, w)
	for id: String in ["trader", "smith"]:
		life.meet(w.folk.filter(func(v: Villager) -> bool: return v.id == id)[0]); life._go(0)
		ok("лавка: " + id, life.shop.visible)
		life.stop_talk()
	ok("магия в деревне спит", w.calm(h.global_position) and life.quiet())
	h.global_position = home + Vector3(13, 0, 0); await sec(0.2)
	ok("а на площадке нет", not life.quiet())
	h.global_position = BuiltArena.v3(OpenWorld.GATE) + Vector3(-8, 0, 0); await sec(0.2)
	ok("и за воротами нет", not life.quiet())
	h.take_hit(Hit.make(Hit.Kind.BOLT, 999.0, null, h.chest())); await sec(0.3); duel.next(); await sec(0.3)
	ok("погиб после победы: у лекаря, деревня цела, щит с ним", h.global_position.distance_to(home + BuiltArena.v3(Hamlet.GUEST)) < 0.6 and w.hamlet.whole and Kit.slots.has("shield") and duel.journey.bands.band("village").foes.is_empty() and not duel.homecoming.busy)
	duel.leave(); duel.play(true); duel.journey._finish()
	ok("новая игра: снова разрушена, щита нет", not w.hamlet.whole and Story.stage != Story.Stage.HOME and not Kit.slots.has("shield") and not ReadyTree.has("shield") and ReadyTree.points == 0 and w.folk.size() == folk and w.solids.size() == walls)
	# вышел на заставку посреди темноты
	h.reset(home + Vector3(-6, 0, 3), home); h.control = true
	duel.homecoming.start(); await sec(2.2); duel.leave(); await sec(4.0)
	ok("вышел посреди сцены: темнота ушла", not duel.homecoming.busy and not duel.homecoming._black.visible and not w.hamlet.whole)
	print("итог: да %d, нет %d" % [n - bad, bad])
	get_tree().quit(bad)
