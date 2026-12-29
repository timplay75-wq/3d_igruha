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
	b.to = BuiltArena.v3(OpenWorld.CART + Vector2(-3.0, 1.5))
	var glare := 0.0
	for i in 120 * 40:
		await get_tree().physics_frame
		glare = maxf(glare, j.day - j.eye)
		if h.global_position.distance_to(b.to) < 0.8: break
	ok("вышел к телеге", h.global_position.distance_to(b.to) < 0.8)
	ok("на выходе слепит, потом проходит", glare > 0.5 and j.eye > 0.99 and j.day > 0.99)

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
	var j := duel.journey
	ok("сцена пробуждения", duel.state == Duel.State.FIGHT and j.scene == Journey.Scene.WAKE and not h.control and not duel.hud.visible)
	for i in 60: await get_tree().process_frame
	var key := InputEventKey.new(); key.keycode = KEY_SPACE; key.pressed = true
	get_viewport().push_input(key)
	await get_tree().physics_frame
	ok("клавиша её пропускает", h.control and not j.busy() and duel.hud.visible and duel.camera.hold == 0.0)
	ok("маны 100", h.mana_max() == 100.0)
	ok("зелий нет", h.potions == 0)
	ok("один скилл", Kit.slots.filter(func(q: String) -> bool: return q != "") == ["bolt"])
	for a: String in ["fireball", "flame", "pillar"]:
		Input.action_press(a)
		for i in 20: await get_tree().physics_frame
		Input.action_release(a)
	ok("пустые места молчат", h.mana == 100.0 and h.act == Mage.Act.NONE)
	Input.action_press("bolt")
	for i in 40: await get_tree().physics_frame
	Input.action_release("bolt")
	ok("мана-снаряд", h.mana < 100.0)
	await _walk(duel)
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
