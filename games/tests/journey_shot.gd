extends Node
## Снимает общую карту из настоящей игры. xvfb-run -a godot --fixed-fps 60 --path . --resolution 960x540 res://tests/journey_shot.tscn -- play wake=3,6 fall=1.2 at=4:0,16:-20 out=/tmp/shots
## zone=1 после деревни, zone=mine и аванпост уже взят
## road=1 начать сразу после телеги; fight=x:z:секунды встать и подождать боя
## wake, fall: секунды сцен пробуждения и у обрыва; at: поставить героя в точку x:z и снять; talk=1 отбить лекаря и поговорить; walk=1 снять выход на свет по дороге; home=fight бой в деревне и home=after отстроенную; title=1 заставку; saves=1 опыт и сохранения
var arg := {}; var duel: Duel; var out := "/tmp/shots"
func _ready() -> void:
	for s in OS.get_cmdline_user_args(): if s.contains("="): arg[s.get_slice("=", 0)] = s.get_slice("=", 1)
	out = arg.get("out", out)
	seed(5)
	get_viewport().msaa_3d = Viewport.MSAA_DISABLED if not arg.has("fine") else Viewport.MSAA_4X
	RenderingServer.directional_shadow_atlas_set_size(2048, true); get_viewport().positional_shadow_atlas_size = 1024
	DirAccess.make_dir_recursive_absolute(out)
	Duel.hurry = true
	Purse.keeps = false
	duel = (load("res://scenes/duel.tscn") as PackedScene).instantiate(); add_child(duel)
	while not duel.menu.visible: await get_tree().process_frame
	if arg.has("time"):                              # сколько строится карта
		var t0 := Time.get_ticks_msec(); var w := Maps.build(Maps.WORLD); add_child(w); print("карта: %d мс" % (Time.get_ticks_msec() - t0)); t0 = Time.get_ticks_msec(); w.chart(); print("мини-карта: %d мс" % (Time.get_ticks_msec() - t0)); get_tree().quit(); return
	if arg.has("title"): await _shot("title")
	RenderingServer.render_loop_enabled = false      # пока ждём, кадры не рисуем; нужен --fixed-fps
	duel.menu._play()
	var j := duel.journey
	for q: String in arg.get("wake", "").split(",", false): await _till(func() -> bool: return j.t >= float(q)); await _shot("wake_" + q)
	while j.t < 0.4: await get_tree().process_frame
	j._finish()
	for q: String in arg.get("fall", "").split(",", false):
		if j.scene == Journey.Scene.NONE: _put(OpenWorld.STUMBLE + Vector2(-0.2, 1.0)); await _till(func() -> bool: return j.busy())
		await _till(func() -> bool: return j.t >= float(q)); await _shot("fall_" + q)
	j.stumbled = true
	if arg.has("road"):                              # сразу после телеги: гоблинов пещеры нет, огонёк ведёт
		if j.busy(): j._finish()
		j.bands.done = {camp = true, cart = true}; Story.stage = Story.Stage.ROAD; Story.potions = 1; j.rest = 1
		duel.play(false)
	if arg.has("zone"):                              # деревня отстроена, за южными воротами зелёная зона
		if j.busy(): j._finish()
		for b in OpenWorld.BANDS: if b.id != Fort.ID: j.bands.done[b.id] = true
		if arg.zone == "mine": j.bands.done[Fort.ID] = true; Story.taken[Fort.ID] = true
		Story.stage = Story.Stage.HOME; Story.potions = 1; j.rest = 4; duel.homecoming._build(true)
		duel.play(false)
	if j.busy(): j._finish()
	for q: String in arg.get("at", "").split(",", false):
		_put(Vector2(float(q.get_slice(":", 0)), float(q.get_slice(":", 1))))
		duel.hud.hide(); j.eye = 1.0 if duel.hero.global_position.x > 28.0 else 0.0
		for i in 40: 
			await get_tree().process_frame
		duel.hud.show()
		await _shot("at_" + q.replace(":", "_"))
	if arg.has("home"):                               # бой в деревне и всё, что после него
		var q := j.bands; var o := OpenWorld.HOME
		Story.stage = Story.Stage.ROAD
		for f in q.fire.foes + q.ambush.foes + q.cart.foes + q.camp.foes: f.take_hit(Hit.make(Hit.Kind.BOLT, 999.0, duel.hero, f.chest()))
		j.eye = 1.0
		if arg.home != "after": for p: Array in [["gate", Vector2(-24, 1)], ["in", Vector2(-10.5, 2.0)]]: _put(o + p[1]); j.eye = 1.0; await _wait(100); await _shot("home_" + p[0])
		duel.hero.endless_hp = true
		q.band("village").foes[0].take_hit(Hit.make(Hit.Kind.BOLT, 1.0, duel.hero, duel.hero.chest()))
		if arg.home != "after":
			for i in 3: await _wait(80); await _shot("home_fight%d" % i)
			Settings.leave(); return
		for f in q.band("village").foes + q.band("village_chief").foes: f.take_hit(Hit.make(Hit.Kind.BOLT, 999.0, duel.hero, f.chest()))
		duel.hud.hide(); await _till(func() -> bool: return duel.village.busy()); await _wait(110)
		await _shot("home_hello")
		for w: Array in [[1, "coins"], [0, "yard"], [0, "shops"], [0, "shield"], [0, "how"]]: duel.village._go(w[0]); await _wait(100); await _shot("home_" + w[1])
		duel.village._go(0); await _wait(80); await _shot("home_after")
		duel.village.meet(duel.arena.folk.filter(func(v: Villager) -> bool: return v.id == "smith")[0]); duel.village._go(0); await _wait(20); await _shot("home_smith"); duel.village.stop_talk()
		_put(o + Vector2(2, -6)); await _wait(40); await _shot("home_forge")
		_put(o + Vector2(12, 0)); await _wait(40); await _shot("home_yard")
	for q: String in arg.get("fight", "").split(",", false):   # fight=104:-42:1.5 встать туда и подождать столько секунд боя
		_put(Vector2(float(q.get_slice(":", 0)), float(q.get_slice(":", 1)))); duel.hero.endless_hp = true; j.eye = 1.0
		await _wait(int(60.0 * float(q.get_slice(":", 2))))
		await _shot("fight_" + q.replace(":", "_"))
	if arg.has("talk"):
		var q := j.bands
		_put(OpenWorld.CART + Vector2(1.2, 3.4)); duel.hero.yaw = PI
		for f in q.cart.foes: f.take_hit(Hit.make(Hit.Kind.BOLT, 999.0, duel.hero, f.chest()))
		await _wait(200)
		await _shot("talk_near")
		duel.village.meet(duel.arena.folk[0])
		await _wait(150)
		await _shot("talk_hello")
		duel.village._go(0); duel.village._go(0); duel.village.stop_talk()
		await _wait(40)
		await _shot("talk_potion")
	if arg.has("walk"):
		_put(Vector2(24.0, -41.2)); duel.hero.orders = func(it: Intent, _dt: float) -> bool: it.move = Vector2(1, 0.03); it.aim = duel.hero.global_position + Vector3(9, 1, 0); return true
		for i in 6:
			duel.hud.hide()
			for k in 24: await get_tree().process_frame
			duel.hud.show()
			await _shot("walk_%d" % i)
	if arg.has("saves"):                              # опыт на экране, пауза, список сохранений, заставка
		_put(OpenWorld.CAMP + Vector2(-1.0, 3.0))
		for f in j.bands.camp.foes: f.take_hit(Hit.make(Hit.Kind.BOLT, 999.0, duel.hero, f.chest()))
		await _wait(6); duel.quicksave(); await _shot("xp")
		Purse.keeps = true; duel.quicksave(); duel.autosave(); Purse.keeps = false
		for p: String in ["pause", "saves"]: duel.menu.open(p); await _shot("menu_" + p)
		duel.menu.close(); duel.leave(); await _shot("menu_title")
		duel.menu._load(Save.list()[0]); await _wait(30); duel.deed("outpost"); await _wait(20); await _shot("level")
	Settings.leave()
## Ждёт с убранным экраном: без кадров он рисуется очень долго.
func _wait(n: int) -> void:
	duel.hud.hide()
	for i in n: await get_tree().process_frame
	duel.hud.show()
func _put(p: Vector2) -> void: duel.hero.global_position = BuiltArena.v3(p); duel.hero.reset_physics_interpolation()
func _till(f: Callable) -> void: while not f.call(): await get_tree().process_frame
func _shot(n: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i in 4: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, n])
	RenderingServer.render_loop_enabled = false
