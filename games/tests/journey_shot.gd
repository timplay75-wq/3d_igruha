extends Node
## Снимает общую карту из настоящей игры. xvfb-run -a godot --fixed-fps 60 --path . --resolution 960x540 res://tests/journey_shot.tscn -- play wake=3,6 fall=1.2 at=4:0,16:-20 out=/tmp/shots
## road=1 начать сразу после телеги; fight=x:z:секунды встать и подождать боя
## wake, fall: секунды сцен пробуждения и у обрыва; at: поставить героя в точку x:z и снять; talk=1 отбить лекаря и поговорить; walk=1 снять выход на свет по дороге; title=1 заставку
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
	if j.busy(): j._finish()
	for q: String in arg.get("at", "").split(",", false):
		_put(Vector2(float(q.get_slice(":", 0)), float(q.get_slice(":", 1))))
		duel.hud.hide(); j.eye = 1.0 if duel.hero.global_position.x > 28.0 else 0.0
		for i in 40: 
			await get_tree().process_frame
		duel.hud.show()
		await _shot("at_" + q.replace(":", "_"))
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
