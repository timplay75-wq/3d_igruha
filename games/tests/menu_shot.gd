extends Node
## Снимки меню персонажа. godot --path . res://tests/menu_shot.tscn -- window out=/tmp [play]. С play: обычная игра, после деревни.
var out := "/tmp"
func snap(n: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i in 5: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, n])
	RenderingServer.render_loop_enabled = false
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	RenderingServer.render_loop_enabled = false                            # лишних кадров без видеокарты не рисуем
	for a in OS.get_cmdline_user_args(): if a.begins_with("out="): out = a.substr(4)
	Purse.keeps = false; Duel.hurry = true
	var tag := "story_" if Story.on else "work_"
	var duel := (load("res://scenes/duel.tscn") as PackedScene).instantiate() as Duel
	add_child(duel)
	while not duel.menu.visible: await get_tree().process_frame
	duel.menu.close()
	if Story.on:
		duel.play(true); duel.journey._finish(); ReadyTree.points = 1
		for id: String in ["sword", "hat_blue", "cape_red", "bracers"]: Purse.owned[id] = true
		Wardrobe.worn = {look = "guy", right = "sword", back = "cape_red"}
	else:
		duel.start(); ReadyTree._read = true; ReadyTree._taken = ["mana_dash"]; ReadyTree.passives[0] = "mana_dash"
		Wardrobe.worn = {look = "guy", right = "staff", body = "plate", head = "helmet"}
	duel.hero.equip()
	for i in 20: await get_tree().physics_frame
	await snap(tag + "hud")
	duel.pause("tree")
	for i in 3: await get_tree().process_frame
	(duel.menu._root as TreePage)._tap(3); await snap(tag + "tree")
	if Story.on: (duel.menu._root as TreePage)._own(3, true); ReadyTree.points = 1; (duel.menu._root as TreePage)._own(4, true)
	duel.menu.open("chart"); await snap(tag + "chart")
	duel.menu.open("hero"); await snap(tag + "skills")
	var p := duel.menu._root as HeroPage
	HeroPage._part = "passives"; p._refresh(); await snap(tag + "passives")
	HeroPage._part = "stats"; p._refresh(); await snap(tag + "stats")
	p._open("right"); await snap(tag + "weapon")
	p._open("feet"); await snap(tag + "empty")
	duel.menu.back(); await snap(tag + "after")
	get_tree().quit()
