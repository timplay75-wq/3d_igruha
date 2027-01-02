extends Node
## Сохранения, загрузка, опыт. godot --headless --fixed-fps 60 --path . res://tests/save_test.tscn -- play
var bad := 0; var n := 0
func ok(what: String, yes: bool) -> void:
	n += 1
	if not yes: bad += 1; print("НЕТ  ", what)
func sec(s: float) -> void: for i in int(s * Engine.physics_ticks_per_second): await get_tree().physics_frame
func kill(duel: Duel, list: Array) -> void: for f: Fighter in list: f.take_hit(Hit.make(Hit.Kind.BOLT, 999.0, duel.hero, f.chest()))
func put(duel: Duel, p: Vector2) -> void: duel.hero.reset(BuiltArena.v3(p), BuiltArena.v3(p) + Vector3.RIGHT); duel.hero.control = true
func autos() -> int: return Save.AUTO.filter(func(s: String) -> bool: return not Save.read(s).is_empty()).size()
func tap(k: Key) -> void:
	for down: bool in [true, false]:
		var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = down
		Input.parse_input_event(e); await get_tree().process_frame; await get_tree().process_frame
func buttons(m: Menu) -> Array: return m._root.find_children("*", "Button", true, false).map(func(b: Button) -> String: return b.text)

func _ready() -> void:
	for s: String in [Save.QUICK] + Save.AUTO: if FileAccess.file_exists(Save.path(s)): DirAccess.remove_absolute(Save.path(s))
	var duel: Duel = (load("res://scenes/duel.tscn") as PackedScene).instantiate()
	add_child(duel)
	while not duel.menu.visible: await get_tree().process_frame
	ok("сохранений нет: просто «Играть»", buttons(duel.menu)[0] == "Играть" and not buttons(duel.menu).has("Загрузить"))
	duel.menu._play()
	var h := duel.hero; var j := duel.journey; var q := j.bands
	ok("в сцене сохранить нельзя", Save.blocked(duel) != "")
	j._finish(); j.stumbled = true
	await sec(0.5)
	ok("на берегу само не сохраняет", autos() == 0)
	put(duel, Vector2(1, -2)); await tap(KEY_F5)
	ok("F5 сохраняет", Save.read(Save.QUICK).get("place") == "Пещера")
	# лагерь: место возрождения и бой рядом, одно сохранение
	put(duel, OpenWorld.CHECK); await sec(0.3)
	ok("у лагеря само, один раз", autos() == 1 and Save.list()[0].rest == 0 and duel.hud._note == "Игра сохранена")
	kill(duel, [q.camp.foes[0]]); await sec(0.2)
	q.camp.garrison.wake(); await sec(0.1)
	var was: float = Save.read(Save.QUICK).time
	await tap(KEY_F5)
	ok("в бою нельзя", Save.read(Save.QUICK).time == was and duel.hud._note.begins_with("В бою"))
	h.take_hit(Hit.make(Hit.Kind.BOLT, 999.0, null, h.chest())); await sec(0.2); duel.next(); await sec(0.2)
	ok("погиб: гоблин вернулся, опыт остался", q.camp.foes.size() == 4 and q.camp.foes.all(func(f: Fighter) -> bool: return f.alive()) and Level.xp == 1)
	kill(duel, [q.camp.foes[0]]); await sec(0.1)
	ok("второй раз за него опыта нет", Level.xp == 1)
	# часть шайки убита, остальные успокоились
	put(duel, Vector2(6, -2)); await sec(9.0); h.hp = 41.0
	ok("успокоились", Save.blocked(duel) == "")
	await tap(KEY_F5)
	var coins := Purse.coins; var at := h.global_position
	kill(duel, q.camp.foes.slice(1)); await sec(0.3)
	ok("лагерь: 6 опыта", Level.xp == 6)
	duel.menu.open("pause"); duel.menu.open("saves")
	ok("в списке есть что загрузить", buttons(duel.menu).size() >= 3)
	duel.menu._load(Save.read(Save.QUICK)); await sec(0.3)
	ok("загрузка: место, здоровье, монеты, опыт", h.global_position.distance_to(at) < 0.3 and absf(h.hp - 41.0) < 1.0 and Purse.coins == coins and Level.xp == 1 and h.control and not get_tree().paused)
	ok("убитого нет, трое живы", q.camp.foes.size() == 3 and q.camp.who == ([1, 2, 3] as Array[int]) and q.camp.foes.all(func(f: Fighter) -> bool: return f.alive() and q.calm(f)))
	kill(duel, q.camp.foes); await sec(0.2)
	put(duel, OpenWorld.CAMP + Vector2(-1, 1.2)); await sec(0.3)
	await tap(KEY_F5); duel.menu._load(Save.read(Save.QUICK)); await sec(0.5)
	ok("весь лагерь перебит: пуст и после загрузки, костёр греет", q.camp.foes.is_empty() and Level.xp == 6 and h.hp > 41.0)
	# телега
	put(duel, Vector2(43, -40)); Save.part(); var some := autos(); await sec(0.4)
	ok("перед телегой само", autos() == some + 1 and Save.list()[0].place == "Луг у телеги")
	kill(duel, q.cart.foes); await sec(0.3)
	ok("телега и лекарь: %d" % Level.xp, Level.xp == 6 + 6 + 18)
	ok("после боя место возрождения сохранено", Save.list()[0].rest == 1 and Save.list()[0].done.has("cart"))
	put(duel, OpenWorld.CART_FRIEND + Vector2(-2, 1)); q._give(); q._depart()
	put(duel, Vector2(92.6, -42.0)); Save.part(); await sec(0.3)
	ok("камень: зелье и огонёк в сохранении", Save.list()[0].rest == 2 and Save.list()[0].flask == 1 and Save.list()[0].stage == Story.Stage.ROAD)
	kill(duel, q.ambush.foes); await sec(0.2); kill(duel, q.fire.foes); await sec(0.2)
	ok("дорога: %d" % Level.xp, Level.xp == 30 + 9 + 8)
	put(duel, Vector2(177.5, -42)); await sec(0.3)
	ok("перед деревней", Save.list()[0].rest == 4 and Save.list()[0].place == "Деревня")
	# убиты все, кроме двоих последних, герой отошёл
	var town := q.band("village"); var chief := q.band("village_chief")
	kill(duel, chief.foes); await sec(0.1)
	var s := Save.take(duel); duel.resume(s); await sec(0.3)
	ok("рыцаря нет, четверо на местах", chief.foes.is_empty() and town.foes.size() == 4 and not q.done.has("village"))
	kill(duel, town.foes.slice(0, 3)); await sec(0.1); s = Save.take(duel); duel.resume(s); await sec(1.0)
	ok("остался последний лучник", town.foes.size() == 1 and town.who == ([3] as Array[int]))
	h.reset(BuiltArena.v3(OpenWorld.HOME + Vector2(-6, 3)), Vector3.ZERO); h.control = true
	kill(duel, town.foes)
	ok("деревня: 47 + 13 + 40, первый уровень и очко", Level.level == 1 and Level.xp == 0 and ReadyTree.points == 1)
	ok("здоровья и маны больше", h.hp_max == Balance.HP + Level.HP and h.mana_max() == Balance.MANA + Level.MANA and duel.foe.mana_max() == Balance.MANA)
	await sec(0.3); ok("в темноте не сохраняет", Save.blocked(duel) != "")
	await sec(7.0)
	var life := duel.village
	ok("лекарь говорит", life.busy())
	Save.part(); var pts := ReadyTree.points
	life.stop_talk(); await sec(0.3)
	ok("лекарь второго очка не даёт", ReadyTree.points == 1 and pts == 1)
	duel.deed("outpost"); duel.deed("outpost")
	ok("аванпост платит раз", Level.level == 1 and Level.xp == 20)
	# сохранение прежней версии: 60 опыта, уровня нет, очко от лекаря уже потрачено
	var old := Save.take(duel); old.level = 0; old.xp = 60; old.points = 0; old.taken = ["shield"]
	var now := Save.take(duel); duel.resume(old); await sec(0.2)
	ok("прежнее сохранение получает уровень без второго очка", Level.level == 1 and ReadyTree.points == 0 and h.hp_max == Balance.HP + Level.HP)
	duel.resume(now); await sec(0.2)
	ok("после разговора сохранено", Save.list()[0].stage == Story.Stage.HOME and Save.list()[0].given.has("point"))
	# мирная зона: вышел и вернулся
	h.global_position = BuiltArena.v3(OpenWorld.GATE + Vector2(-8, 0)); await sec(0.3)
	Save.part(); was = Save.list()[0].time; await sec(0.3)
	h.global_position = BuiltArena.v3(OpenWorld.HOME + Vector2(-6, 3)); await sec(0.3)
	ok("вход в деревню сохраняет", Save.list()[0].time > was)
	# вещи, щит; новая игра всё забывает, загрузка возвращает
	Purse.coins = 500; Purse.buy("sword"); Wardrobe.put("sword")
	ReadyTree._taken.assign(["shield"]); ReadyTree.points = 0; Kit.learn("shield", 4)
	await tap(KEY_F5)
	var slots := Kit.slots.duplicate()
	duel.leave()
	ok("на заставке «Продолжить» первым", buttons(duel.menu).slice(0, 3) == ["Продолжить", "Новая игра", "Загрузить"])
	duel.menu._play(); j._finish()
	ok("новая игра с нуля", Level.level == 0 and not ReadyTree.has("shield") and not Purse.has("sword") and not Wardrobe.worn.has("right") and not (duel.arena as OpenWorld).hamlet.whole and q.camp.foes.size() == 4)
	duel.menu._load(Save.read(Save.QUICK)); await sec(0.4)
	var w := duel.arena as OpenWorld
	ok("загрузка: деревня цела, врагов нет", w.hamlet.whole and duel.enemies().size() == Fort.KINDS.size() and Story.stage == Story.Stage.HOME and life.quiet())
	ok("меч, щит, уровень на месте", Wardrobe.worn.get("right") == "sword" and Purse.coins == 420 and ReadyTree.has("shield") and Kit.slots == slots and Level.level == 1)
	life.meet(duel.homecoming.healer()); ok("лекарь помнит, что дарил", life._line == "after" and Purse.coins == 420); life.stop_talk()
	h.take_hit(Hit.make(Hit.Kind.BOLT, 999.0, null, h.chest())); await sec(0.2); duel.next(); await sec(0.2)
	ok("погиб после загрузки: у лекаря", h.global_position.distance_to(BuiltArena.v3(OpenWorld.HOME + Hamlet.GUEST)) < 0.6)
	ok("автосохранений не больше трёх", autos() == 3)
	FileAccess.open(Save.path(Save.QUICK), FileAccess.WRITE).store_string("[save]\nlevel=\"много\"\n")
	ok("испорченный файл не виден", Save.read(Save.QUICK).is_empty() and Save.list().size() == 3)
	print("итог: да %d, нет %d" % [n - bad, bad])
	get_tree().quit(bad)
