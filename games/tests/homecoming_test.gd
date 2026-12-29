extends Node
## Деревня на общей карте: затемнение, отстройка, лекарь, монеты, щит, лавки. godot --headless --fixed-fps 60 --path . res://tests/homecoming_test.tscn -- play
var bad := 0; var n := 0
func ok(what: String, yes: bool) -> void:
	n += 1
	if not yes: bad += 1; print("НЕТ  ", what)
func sec(s: float) -> void: for i in int(s * Engine.physics_ticks_per_second): await get_tree().physics_frame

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
	h.reset(home + Vector3(-6, 0, 3), home)
	h.control = true
	duel.homecoming.start()
	await sec(2.0)
	ok("пока темнеет, герой стоит", duel.homecoming.busy and not h.control)
	await sec(4.5)
	ok("отстроена", w.hamlet.whole and Story.rebuilt and w.folk.size() == 7 and w.dummies.size() == 2 and w.hushed)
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
	ok("щит выдан", Kit.slots.has("shield") and life._line == "shield")
	life._go(0); life._go(0)
	await sec(1.5)
	ok("камера вернулась, разговор окончен", duel.camera.hold == 0.0 and not life.busy())
	life.meet(duel.homecoming.healer())
	ok("второй раз не дарит", Purse.coins == was + Homecoming.COINS and life._line == "after")
	life.stop_talk()
	for id: String in ["trader", "smith"]:
		life.meet(w.folk.filter(func(v: Villager) -> bool: return v.id == id)[0]); life._go(0)
		ok("лавка: " + id, life.shop.visible)
		life.stop_talk()
	ok("магия в деревне спит", w.calm(h.global_position) and life.quiet())
	h.global_position = home + Vector3(13, 0, 0); await sec(0.2)
	ok("а на площадке нет", not life.quiet())
	h.global_position = BuiltArena.v3(OpenWorld.GATE) + Vector3(-8, 0, 0); await sec(0.2)
	ok("и за воротами нет", not life.quiet())
	duel.leave(); duel.play(true); duel.journey._finish()
	ok("новая игра: снова разрушена, щита нет", not w.hamlet.whole and not Story.rebuilt and not Kit.slots.has("shield") and w.folk.size() == folk and w.solids.size() == walls)
	# вышел на заставку посреди темноты
	h.reset(home + Vector3(-6, 0, 3), home); h.control = true
	duel.homecoming.start(); await sec(2.2); duel.leave(); await sec(4.0)
	ok("вышел посреди сцены: темнота ушла", not duel.homecoming.busy and not duel.homecoming._black.visible and not w.hamlet.whole)
	print("итог: да %d, нет %d" % [n - bad, bad])
	get_tree().quit(bad)
