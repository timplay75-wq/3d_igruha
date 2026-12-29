extends Node
## Снимки деревни с настоящим экраном: виды, бой с манекенами, разговор, лавка, страницы меню. Нужен только разработчику.
## xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --fixed-fps 60 --resolution 1920x1080 res://tests/village_shot.tscn -- window out=/tmp/v only=walk,yard,shield,talk,shop,menu,kill
var o := {out = "/tmp/v", only = "walk,yard,shield,talk,shop,menu,kill"}
var duel: Duel; var h: Mage; var act := ""; var look := Vector3.ZERO; var go := Vector2.ZERO
func quick(f: int) -> void:                                             # ждём без картинки: рисовать на процессоре долго
	RenderingServer.render_loop_enabled = false
	for i in f: await get_tree().physics_frame
	RenderingServer.render_loop_enabled = true
func snap(n: String) -> void:
	for i in 3: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [o.out, n]); print("снято ", n)
func put(x: float, z: float, at: Vector3) -> void: h.reset(Vector3(x, 0, z), at); h.control = true; look = at; duel.camera.zoom = 1.0
func _ready() -> void:
	Purse.keeps = false; Purse.coins = 340; Purse.owned = {hat = true, mana_rings = true, sword = true}; Purse.flasks = 0; Duel.hurry = true
	for s in OS.get_cmdline_user_args(): if s.contains("="): o[s.get_slice("=", 0)] = s.get_slice("=", 1)
	Settings.reset_keys(false); Settings.map = "arena"; Kit.slots.assign(["bolt", "fireball", "flame", "gust", "shield"])
	Wardrobe.worn = {look = "guy", wrists = "mana_rings"}; Settings.shake = 0.0
	get_viewport().msaa_3d = Viewport.MSAA_DISABLED; RenderingServer.directional_shadow_atlas_set_size(2048, true)
	Roster.list = Roster.clean([{kind = "sword"}])
	duel = (load("res://scenes/duel.tscn") as PackedScene).instantiate(); add_child(duel)
	while not duel.menu.visible: await get_tree().process_frame
	h = duel.hero; var on: PackedStringArray = o.only.split(",")
	if "menu" in on: await quick(60); await snap("title")
	duel.menu.close()
	var hands: Brain = preload("res://tests/hands.gd").new(); hands.does = func(it: Intent) -> void:
		it.aim = look + Vector3.UP * Balance.CHEST; it.ground = look; it.move = go
		if act != "": it.set(act, true)
	h.set_brain(hands)
	if "kill" in on:
		duel.start(); await quick(230); var f := duel.enemies()[0]; look = f.global_position; f.take_hit(Hit.make(Hit.Kind.SLAM, 999.0, h, f.chest())); await quick(14); await snap("kill")
	duel.visit(); await quick(80)
	if "walk" in on:
		await quick(300); put(0, 5.6, Vector3(3, 0, 5)); go = Vector2(0, -1); await quick(10); await snap("walk1"); go = Vector2.ZERO
		put(-3.2, -5.6, Vector3(3, 0, -5)); await quick(20); await snap("walk2")
	if "yard" in on:
		put(11.0, -1.6, Vector3(15.2, 0, -2.9)); act = "bolt"; await quick(70); act = "fireball"; await quick(110); act = ""; await quick(30); await snap("yard1"); await quick(25); await snap("yard2")
		act = "flame"; put(12.3, -2.2, Vector3(15.2, 0, -2.9)); await quick(60); await snap("yard3"); act = ""
	if "shield" in on:
		await quick(200); put(11.4, 2.6, Vector3(15.2, 0, 2.9)); act = "bolt"; await quick(60); act = ""; await quick(8); await snap("shield1")
		put(13.0, 2.6, Vector3(15.2, 0, 2.9)); act = "gust"; await quick(18); act = ""; await quick(14); await snap("shield2")
	if "talk" in on:
		put(-9.0, -1.35, Vector3(-9.6, 0, -3.3)); await quick(20); await snap("near"); duel.village.meet(duel.village.near); await quick(140); await snap("talk")
		if "shop" in on:
			duel.village.talk.chose.emit(0); await quick(10); await snap("shop1"); duel.village.shop._choose("right", "greatsword"); await quick(20); await snap("shop2")
			duel.village.shop._choose("back", "cape_red"); await quick(5); await snap("shop3"); duel.village.shop.left_now()
		duel.village.stop_talk()
	if "smith" in on:                                                    # долгий разговор и лавка: окно должно остаться внизу
		for v: Villager in Place.now.folk:
			duel.village.meet(v)
			for id: String in Talks.LINES[v.id]: duel.village._say(id); await quick(3)
			duel.village.stop_talk()
		put(3.8, -8.0, Vector3(3.8, 0, -10)); await quick(20); await snap("smith1"); duel.village.meet(duel.village.near); await quick(100); await snap("smith2")
	if "menu" in on: duel.pause(); await quick(5); await snap("pause"); duel.menu.open("keys"); await quick(5); await snap("keys")
	Settings.leave()
