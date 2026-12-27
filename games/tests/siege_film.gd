extends Node
## Настоящая игра на аванпосте по сценарию, снимки в нужные мгновения. Нужен экран:
## godot --path . --fixed-fps 10 --resolution 960x540 res://tests/siege_film.tscn -- out=/tmp/outpost/s [only=зал] [knights=4] [mage=2] [posts=0] [who=3:1,sword,archer] [worn=staff,cape] [scale=1]
## Между снимками трёхмерная картинка выключена, поэтому быстро.
const Hands := preload("res://tests/hands.gd")
var duel: Duel; var h: Mage; var o := {"out": "/tmp/siege", "only": "", "knights": "4", "mage": "2", "posts": "0"}; var way: Array[Vector3] = []; var act := ""; var aim := Vector3.INF; var n := 0
func at(x: float, z: float) -> Vector3: return Vector3(x, 0, z)
func frames(k: int) -> void: for i in k: await get_tree().process_frame
func wait(s: float) -> void: await frames(maxi(1, roundi(s * 10.0)))
func shot(what: String) -> void:
	get_viewport().disable_3d = false
	await frames(3)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_%02d_%s.png" % [o.out, n, what]); n += 1
	print("%s: %s, герой %.1f %.1f, стража %s" % [what, Duel.State.keys()[duel.state], h.global_position.x, h.global_position.z, " ".join(duel.siege.garrison.guards.map(func(g: Garrison.Guard) -> String: return Garrison.Mood.keys()[g.mood]))])
	get_viewport().disable_3d = true
func go(to: Array, limit := 25.0) -> void:
	way.assign(to); var t := 0.0
	while not way.is_empty() and t < limit: await get_tree().process_frame; t += 0.1
func until(what: Callable, limit := 15.0) -> void:
	var t := 0.0
	while not what.call() and t < limit: await get_tree().process_frame; t += 0.1
func _ready() -> void:
	for a in OS.get_cmdline_user_args(): var kv := (a + "=1").split("="); o[kv[0]] = kv[1]
	Settings.map = "outpost"; Settings.posts = int(o.posts); Settings.knights = int(o.knights); Settings.level = int(o.mage)
	if o.has("who"):                     # who=3:1,sword,archer: маг с силой и стихией, остальные по ключам Foes
		Roster.list = []
		for q in (o.who as String).split(","): Roster.add("mage" if q.contains(":") else q, int(q.get_slice(":", 0)), int(q.get_slice(":", 1)) if q.contains(":") else 0)
	Kit.slots.assign(["bolt", "fireball", "flame", "vortex", "shield"]); Rules.use("new")
	Duel.hurry = true; get_viewport().scaling_3d_scale = float(o.get("scale", "0.6"))
	if o.has("worn"):
		Wardrobe.worn = {look = "guy"}
		for id in (o.worn as String).split(",", false): Wardrobe.worn[Wardrobe.THINGS[id].place] = id
	duel = (load("res://scenes/duel.tscn") as PackedScene).instantiate(); add_child(duel)
	while not duel.menu.visible: await get_tree().process_frame
	h = duel.hero
	duel.parade(); await frames(4); duel.menu.hide(); await shot("заставка"); duel.menu.show(); await shot("меню")
	duel.menu.close(); duel.start()
	var b := Hands.new(); b.does = func(it: Intent) -> void:
		var p := Place.flat(h.global_position)
		it.aim = aim if aim != Vector3.INF else h.chest() + Vector3.FORWARD * 3.0; it.ground = Place.flat(it.aim)
		if act != "": it.set(act, true)
		if way.is_empty(): return
		var to := Place.now.toward(p, way[0], Balance.BODY_RADIUS, 1.0) - p
		if p.distance_to(way[0]) < 0.4: way.pop_front()
		it.move = Vector2(to.x, to.z).limit_length(1.0)
	h.set_brain(b); h.endless_hp = true
	var gar := duel.siege.garrison
	await wait(1.0); await shot("старт")
	if o.only == "стол":                 # маг за столом крупно, спереди и сбоку
		var cam := Camera3D.new(); cam.fov = 32.0; cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; add_child(cam); cam.make_current(); Place.now.open_up(true); duel.hud.hide()
		var m := duel.foe.global_position + Vector3.UP * 0.95
		for q: Array in [["за столом", Vector3(1.3, 2.1, 3.6)], ["за столом сбоку", Vector3(-3.4, 0.9, 0.9)]]: cam.look_at_from_position(m + q[1], m); await shot(q[0])
	if o.only == "" or o.only == "двор":
		way.assign([at(0, 10.8)]); await until(func() -> bool: return gar.guards.any(func(g: Garrison.Guard) -> bool: return g.doubt > 0.3)); await shot("присматривается")
		await until(func() -> bool: return gar.guards.any(func(g: Garrison.Guard) -> bool: return g.shout > 0.0)); await wait(1.0); await shot("заметил")
		await until(func() -> bool: return gar.alarm); await wait(0.3); await shot("тревога")
		await wait(3.0); await shot("бой")
		await go([at(0.5, 20.5)]); await until(func() -> bool: return gar.guards.any(func(g: Garrison.Guard) -> bool: return g.mood == Garrison.Mood.HOME)); await wait(0.5); await shot("отстали")
	if o.only == "" or o.only == "зал":
		for k in duel.knights: k.take_hit(Hit.make(Hit.Kind.PILLAR, 999.0, h, k.chest()))
		await go([at(0, 2.0)]); await shot("дверь"); await go([at(0, -6.5)]); await shot("коридор"); way.assign([at(0, -14.6)]); await until(func() -> bool: return h.global_position.z < -12.4); await shot("сидит")
		await until(func() -> bool: return gar.mood_of(duel.foe) != Garrison.Mood.CALM); await wait(0.4); await shot("встаёт"); await wait(2.5); await shot("маг дерётся")
		duel.foe.take_hit(Hit.make(Hit.Kind.PILLAR, 999.0, h, duel.foe.chest())); await wait(1.0); await shot("победа")
		await go([at(-3.0, -20.5), Place.now.banner_at + Vector3(-1.5, 0, 0.2)]); await wait(0.7); await shot("знамя"); await wait(2.4); await shot("знамя моё")
		h.endless_hp = false; h.hp = 30.0; h.mana = 10.0; h.potions = 0; await go([at(-2.6, -19.0), Place.now.rest_at]); await wait(1.0); await shot("отдых")
	if o.only == "знамя":                # только конец: мага нет, знамя рядом
		h.global_position = at(0, -15.0); for f in duel.enemies(): f.take_hit(Hit.make(Hit.Kind.PILLAR, 999.0, h, f.chest()))
		await wait(1.0); await shot("победа"); await go([at(-3.0, -20.5), Place.now.banner_at + Vector3(-1.5, 0, 0.2)]); await wait(0.7); await shot("знамя"); await wait(2.4); await shot("знамя моё")
		h.endless_hp = false; h.hp = 30.0; h.mana = 10.0; h.potions = 0; await go([at(-2.6, -19.0), Place.now.rest_at]); await wait(1.0); await shot("отдых")
	if o.only == "" or o.only == "смерть":
		if duel.state != Duel.State.FIGHT: duel.next(); await wait(0.5)
		h.endless_hp = false; await go([at(0, 12.5)]); h.take_hit(Hit.make(Hit.Kind.PILLAR, 999.0, duel.foe, h.chest())); await wait(1.2); await shot("погиб"); await wait(2.0); await shot("снова у костра")
	get_tree().quit()
