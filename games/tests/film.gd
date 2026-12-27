extends Node
## Снимает игру по сценарию в картинки. Нужен только разработчику.
## godot --path . res://tests/film.tscn -- window do=fireball at=0.5,1.2 out=/tmp/shots
var what := "fight"; var at: Array[float] = []; var out := "/tmp/shots"; var zoom := 1.0; var t := -1.0; var duel: Duel; var shot := 0; var foe_ai := false; var crop := false; var yaw := 0.0; var cam := ""; var tm := -1; var tag := ""; var near := 6.5; var page := "title"; var lv := 2; var school := 0; var fast := false; var knight: Knight; var kn := 0; var kind := "sword"; var who := ""
class Script_ extends Brain:
	var f: Callable
	func think(it: Intent, _dt: float) -> void: f.call(it)
func _ready() -> void:
	for s in OS.get_cmdline_user_args():
		var kv := s.split("=")
		match kv[0]:
			"do": what = kv[1]
			"at": for x in kv[1].split(","): at.append(float(x))
			"out": out = kv[1]
			"zoom": zoom = float(kv[1])
			"cam": cam = kv[1]
			"tm": tm = int(kv[1])
			"tag": tag = kv[1]
			"near": near = float(kv[1])
			"page": page = kv[1]
			"lv": lv = int(kv[1])
			"kn": kn = int(kv[1])
			"kind": kind = kv[1]
			"school": school = int(kv[1])
			"map": Settings.map = kv[1]
			"worn": Wardrobe.worn = {look = "guy"}; for id in kv[1].split(",", false): Wardrobe.worn[Wardrobe.THINGS[id].place] = id
			"who": who = kv[1]   # кто против героя: mage:3:1:2 (сила, стихия, характер), sword, archer…
			"kit": Kit.slots.assign(Kit.READY[int(kv[1])][1])
			"scale": get_viewport().scaling_3d_scale = float(kv[1])     # мир погрубее: страницам меню он почти не нужен
	seed(7)
	# на сборочной машине нет видеокарты: сглаживание и тени попроще
	get_viewport().msaa_3d = Viewport.MSAA_DISABLED
	RenderingServer.directional_shadow_atlas_set_size(1024, true)
	get_viewport().positional_shadow_atlas_size = 1024
	DirAccess.make_dir_recursive_absolute(out)
	process_mode = Node.PROCESS_MODE_ALWAYS
	if Settings.map != "arena" and not Array(OS.get_cmdline_user_args()).any(func(q: String) -> bool: return q.begins_with("map=")): Settings.map = "arena"
	Duel.hurry = true
	duel = (load("res://scenes/duel.tscn") as PackedScene).instantiate()
	add_child(duel)
	while not duel.menu.visible: await get_tree().process_frame
	if what != "hud" and what != "fight" and what != "menu" and what != "death" and what != "lose" and what != "behind" and what != "train": (duel.get_node("Interface") as CanvasLayer).visible = false
	duel.camera.zoom = zoom
	if tm >= 0: (duel.get_node("WorldEnvironment") as WorldEnvironment).environment.tonemap_mode = tm
	Settings.level = lv; Settings.school = school; Settings.knights = kn
	if who != "":
		Roster.list = Roster.clean(Array(who.split(",")).map(func(q: String) -> Dictionary:
			var p := (q + ":0:0:0").split(":"); return {kind = p[0], level = int(p[1]), school = int(p[2]), temper = int(p[3])}))
	if what == "menu":                  # page=title,foes,rules снимает страницы одну за другой, каждую в свой файл; tag=_fight посреди боя
		duel.parade()
		if tag != "": duel.menu.close(); duel.start(); duel.time = 9.0; await get_tree().create_timer(1.0).timeout; get_tree().paused = true
		for p in page.split(","):         # hero:right откроет на странице персонажа вещи для правой руки
			duel.menu.open(p.get_slice(":", 0))
			if p.contains(":"): for n: HeroPage in duel.menu.find_children("*", "HeroPage", true, false): n._open(p.get_slice(":", 1))
			if p.begins_with("rules:"): (load("res://scripts/ui/pages/rules_page.gd") as GDScript).set("_book", int(p.get_slice(":", 1))); duel.menu.open("rules")   # rules:2 третья вкладка
			for i in 4 if not p.begins_with("hero") else 12: await get_tree().process_frame
			if p.ends_with(":down"): for n: ScrollContainer in duel.menu.find_children("*", "ScrollContainer", true, false): n.scroll_vertical = 9999   # foes:down снимает страницу, прокрученную до конца
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/%s%s.png" % [out, p.replace(":", "_"), tag])
		get_tree().quit()
		return
	duel.menu.close()
	if what == "train": duel.train()
	else: duel.start()
	duel.time = 9.0
	# снять сразу после того, как порыв развернул снаряд: заранее этот миг не угадать
	if what == "turned": at = [99.0]; duel.foe.bolt_fired.connect(func(p: Projectile) -> void: p.turned.connect(func() -> void: at[0] = minf(at[0], t + 0.09)))
	var b := Script_.new(); b.f = _act; duel.hero.set_brain(b)
	if what != "fight" and what != "hud" and what != "train":
		var e := Script_.new(); e.f = _foe; duel.foe.set_brain(e)
	elif kn > 0:
		var g := CrowdBot.new(); duel.hero.set_brain(g); g.covers = duel.arena.covers; g.foes = duel.enemies()
	else:
		var a := AIBrain.new(); duel.hero.set_brain(a); a.covers = duel.arena.covers; a.fight(duel.foe, AILevel.get_level(3, AILevel.School.BOTH)); a.restart()
func _knight(it: Intent) -> void:
	it.aim = duel.hero.chest() if near < 5.5 else knight.chest() + Vector3(0.6, 0, 1.0)
	it.swing = what == "k_swing" and t > 0.1 and knight.act != Knight.Act.STAGGER
	it.chop = what == "k_chop" and t > 0.1 and t < 0.3
	it.lunge = what == "k_lunge" and t > 0.1 and t < 0.3
	it.bash = what == "k_bash" and t > 0.1 and t < 0.3
	it.shot = what == "k_shot" and t > 0.1 and t < 0.3
	if what == "k_walk": it.move = Vector2(0.4, 0.9)
	if what == "k_hop" and t > 0.1: it.move = Vector2(1, 0); it.hop = t < 0.3
func _act(it: Intent) -> void:
	var c := duel.hero
	var foe := duel.foe.chest()
	it.aim = foe; it.ground = Vector3(foe.x, 0, foe.z)
	match what:
		"bolt": it.bolt = true; it.move = Vector2(sin(t * 2.0), 0)
		"fireball": it.fireball = t < 2.0
		"fireball_side": it.aim = c.chest() + Vector3(5, 0, 1); it.fireball = t < 2.0
		"flame": it.flame = t < 1.6 and t > 0.1; it.aim = c.chest() + Vector3(5, 0, -3).rotated(Vector3.UP, t * 0.5)
		"flame_wall": it.flame = t > 0.1; it.aim = Vector3(duel.arena.covers[0].x, 0, duel.arena.covers[0].z) if duel.arena.covers.size() > 0 else foe; it.aim.y = 1.15
		"pillar": it.pillar = t < 0.2
		"blade": it.blade = true; it.move = Vector2(sin(t * 2.0), 0)
		"gust": it.gust = t > 0.4 and t < 0.5
		"sweep": it.sweep = t > 0.4 and t < 0.5
		"rift": it.rift = t > 0.4 and t < 0.5
		"serp": it.wave = t > 0.4 and t < 0.5
		"drill": it.drill = t > 0.1 and t < 1.95
		"slam": it.gust = t > 0.3 and t < 0.4
		"brace": it.gust = t > 0.3 and t < 0.4 or t > 1.6 and t < 1.7
		"vortex": it.vortex = t < 0.2
		"firestorm": it.vortex = t < 0.2; it.flame = t > 0.6 and t < 2.0; if t > 0.5: for v in Combat.vortexes(c): it.aim = v.global_position + Vector3.UP
		"boom": pass
		"two_vortexes": it.vortex = t < 0.2
		"turned": it.gust = fmod(t, 1.4) > 0.7 and fmod(t, 1.4) < 0.8
		"wave": it.pillar = t < 0.2; it.gust = t > 2.2 and t < 2.3
		"litblade": it.pillar = t < 0.2; it.blade = t > 1.8
		"shield", "break": if t > 0.1 and not c.shield and t < 0.5: it.shield = true
		"punch": it.punch = t > 0.05; it.move = Vector2(0, -1) if t < 0.0 else Vector2.ZERO
		"south": it.move = Vector2(0.15, 1) if t < 2.2 else Vector2.ZERO
		"west": it.move = Vector2(-1, 0.25) if t < 3.0 else Vector2.ZERO
		"dash": it.dash = t > 0.1 and t < 0.12 or t > 0.5 and t < 0.52; it.move = Vector2(1, 0) if t < 0.45 else Vector2(-1, -1).normalized()
		"drink": it.potion = t > 0.05 and t < 0.1
		"run": it.move = Vector2(1, 0) if t < 0.6 else (Vector2(0, -1) if t < 1.2 else (Vector2(-1, 0) if t < 1.8 else Vector2(0, 1)))
func _foe(it: Intent) -> void:
	it.aim = duel.hero.chest(); it.ground = duel.hero.global_position
	match what:
		"shield": it.bolt = t > 0.3
		"break": it.fireball = t < 1.7
		"two_vortexes": it.vortex = t < 0.2
		"turned": it.bolt = true
func _physics_process(dt: float) -> void:
	if duel.state == Duel.State.FIGHT and t < 0.0:
		t = 0.0
		if not what in ["fight", "hud", "train", "menu"]: duel.foe.global_position = duel.hero.global_position + Vector3(1.2, 0, -near); duel.foe.reset_physics_interpolation()
		if what.begins_with("k_"):
			duel.foe.global_position = Vector3(-7, 0, -7)
			knight = Foes.make(kind)
			duel.add_child(knight)
			var kb := Script_.new(); kb.f = _knight; knight.set_brain(kb); knight.control = true
			knight.reset(duel.hero.global_position + Vector3(0.5, 0, -near), duel.hero.global_position)
			if what == "k_death": knight.take_hit(Hit.make(Hit.Kind.FIREBALL, 500.0, duel.hero, knight.chest()))
		if what == "punch": duel.foe.global_position = duel.hero.global_position + Vector3(0.5, 0, -1.3); duel.foe.reset_physics_interpolation()
		if what == "flame_wall": duel.hero.global_position = Vector3(duel.arena.covers[0].x, 0, duel.arena.covers[0].z) * 0.45; duel.hero.reset_physics_interpolation()
		if what == "drink": duel.hero.hp = 40.0
		if what == "boom": _boom()
		if what in ["slam", "brace"]:
			var c: Vector3 = duel.arena.covers[1]; var way := Vector3(c.x, 0, c.z).normalized()
			duel.foe.global_position = Vector3(c.x, 0, c.z) - way * (c.y + 1.3); duel.hero.global_position = duel.foe.global_position - way * 2.0
			for m: Mage in [duel.foe, duel.hero]: m.reset_physics_interpolation()
		if what == "behind": duel.hero.global_position = Vector3(1, 0, -3); duel.hero.reset_physics_interpolation(); duel.foe.global_position = Vector3(2.0, 0, 2.2); duel.foe.reset_physics_interpolation()
		if what == "lose": duel.hero.take_hit(Hit.make(Hit.Kind.FIREBALL, 500.0, duel.foe, duel.hero.chest()))
		if what == "death": duel.foe.take_hit(Hit.make(Hit.Kind.FIREBALL, 500.0, duel.hero, duel.foe.chest()))
	elif t >= 0.0: t += dt
## Полный фаербол в вихрь между героем и врагом. Время съёмки считается от мига, когда вихрь начал втягивать.
func _boom() -> void:
	var c := duel.hero; var v := Vortex.spawn(c, Vector3(0, 0, -1)); v.global_position = c.global_position + Vector3(0.6, 0, -near + 1.5); v.vel = Vector3.ZERO; Fx.vortex(v)
	var plan := at.duplicate(); at.assign([99.0]); v.armed.connect(func() -> void: at.assign(plan.map(func(x: float) -> float: return x + t)))
	await get_tree().create_timer(0.35).timeout
	c.fireball_thrown.emit(Projectile.spawn(c, Projectile.Kind.FIREBALL, 1.0))
func _process(_dt: float) -> void:
	# до далёкого момента время идёт быстрее: на машине без видеокарты каждый кадр дорогой. На близком так можно проскочить сам каст
	var early := duel != null and shot < at.size() and at[shot] > 2.5 and t >= 0.0 and t < at[shot] - 0.5 and what != "turned" and what != "boom"
	# сам бой между кадрами можно и пробежать: каждый кадр не дольше четверти секунды боя
	var run := what in ["hud", "fight", "train"] and shot < at.size() and t >= 0.0 and t < at[shot] - 0.3
	if early or run: Engine.time_scale = 6.0; Engine.max_physics_steps_per_frame = 100 if early else 30
	elif fast: Engine.time_scale = 1.0
	fast = early or run
	# сверло пролетает арену за несколько кадров: чтобы снять полёт, время замедляем
	if what == "drill" and t > 1.93: Engine.time_scale = 0.08
	if what.begins_with("k_") and what != "k_walk" and what != "k_death" and at.size() > 0: Engine.time_scale = 0.35 if t > at[0] - 0.15 else 1.0
	if shot < at.size() and t >= at[shot]:
		var i := shot
		shot += 1
		if cam != "": _close()
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s%s%s_%02d.png" % [out, what, cam, tag, i])
		if i == at.size() - 1: print("кадров/с ", Engine.get_frames_per_second(), " узлов ", get_tree().get_node_count()); get_tree().quit()
	elif cam != "": _close()
## Камера рядом с героем, чтобы рассмотреть позу.
func _close() -> void:
	duel.camera.set_process(false)
	var m: Fighter = knight if knight and cam.begins_with("kn") else duel.foe if cam.begins_with("foe") else duel.hero
	var p := m.global_position + Vector3.UP * 1.1
	var f := m.facing()
	var side := f.cross(Vector3.UP)
	duel.camera.look_at_from_position(p + (f * 2.6 + side * 2.0 + Vector3.UP * 0.9 if not cam.ends_with("back") else -f * 2.8 + side * 1.8 + Vector3.UP * 1.3), p)
