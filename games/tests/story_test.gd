extends Node
## Обычная игра и мастерская не мешают друг другу. godot --headless --fixed-fps 120 --path . res://tests/story_test.tscn -- play
var bad := 0; var n := 0
func ok(what: String, yes: bool) -> void:
	n += 1
	if not yes: bad += 1; print("НЕТ  ", what)
func _ready() -> void:
	ok("обычная игра", Story.on)
	ok("свои файлы", Story.file("purse") == "user://story_purse.cfg")
	ok("монет нет", Purse.coins == 0)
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
	ok("идёт игра", duel.state == Duel.State.FIGHT and h.control)
	ok("маны 100", h.mana_max() == 100.0)
	ok("зелий нет", h.potions == 0)
	ok("два скилла", Kit.slots.filter(func(q: String) -> bool: return q != "") == ["bolt", "shield"])
	for a: String in ["fireball", "flame", "pillar"]:
		Input.action_press(a)
		for i in 20: await get_tree().physics_frame
		Input.action_release(a)
	ok("пустые места молчат", h.mana == 100.0 and h.act == Mage.Act.NONE)
	Input.action_press("bolt")
	for i in 40: await get_tree().physics_frame
	Input.action_release("bolt")
	ok("мана-снаряд", h.mana < 100.0)
	for a: String in ["tree", "hero", "rules"]:
		var e := InputEventAction.new(); e.action = a; e.pressed = true
		duel._unhandled_input(e)
	ok("лишние страницы закрыты", not duel.menu.is_open())
	duel.pause()
	ok("пауза", duel.menu.page == "pause")
	duel.menu._quit_to_title()
	await get_tree().process_frame
	ok("снова заставка", duel.state == Duel.State.TITLE and duel.menu.page == "title" and not get_tree().paused)
	print("итог: %d из %d" % [n - bad, n])
	get_tree().quit()
