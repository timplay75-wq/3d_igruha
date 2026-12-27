extends Node3D
## Снимки поломок и следов на аванпосте. Нужен экран:
## godot --path . --fixed-fps 30 --resolution 960x540 res://tests/wreck_film.tscn -- out=/tmp/outpost/w [only=бочка] [zoom=1]
## Каждая сцена: где стоит герой, куда целит, что делает, в какие мгновения снимать.
const HERO := preload("res://scenes/mage_hero.tscn")
const KNIGHT := preload("res://scenes/knight.tscn")
const Hands := preload("res://tests/hands.gd")
var place: Outpost; var hero: Mage; var men: Array[Knight] = []; var o := {"out": "/tmp/wreck", "only": "", "zoom": "1"}; var act := ""; var aim := Vector3.ZERO; var n := 0; var cam: CameraRig
func at(x: float, z: float) -> Vector3: return Vector3(x, 0, z)
func wait(s: float) -> void: for i in maxi(1, roundi(s * 30.0)): await get_tree().process_frame
func shot(what: String) -> void:
	get_viewport().disable_3d = false
	await get_tree().process_frame; await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_%02d_%s.png" % [o.out, n, what]); n += 1
	get_viewport().disable_3d = true
func thing(id: String) -> Things.Thing: return place.things.all.filter(func(t: Things.Thing) -> bool: return t.id == id)[0]
func scene(id: String) -> bool:
	act = ""
	place.restart()
	for k in men:
		k.control = false
		k.appear(false)
	return o.only == "" or o.only == id
func put(p: Vector3, to: Vector3) -> void: hero.reset(p, to); hero.control = true; aim = to + Vector3.UP * Balance.CHEST; await wait(0.5)
func _ready() -> void:
	get_viewport().scaling_3d_scale = 0.6; get_viewport().disable_3d = true
	for a in OS.get_cmdline_user_args(): var kv := (a + "=1").split("="); o[kv[0]] = kv[1]
	Rules.use("new")
	var duel := (load("res://scenes/duel.tscn") as PackedScene).instantiate()
	for id: String in ["WorldEnvironment", "Moon"]: var c := duel.get_node(id); duel.remove_child(c); c.owner = null; add_child(c)
	duel.free()
	var fx := Node3D.new(); add_child(fx); Fx.world = fx
	place = Maps.build("outpost") as Outpost; add_child(place)
	hero = HERO.instantiate() as Mage; add_child(hero); hero.is_player = true; hero.endless_hp = true; hero.endless_mana = true; place.hero = hero
	for i in 3: var k := KNIGHT.instantiate() as Knight; add_child(k); k.set_brain(Brain.new()); men.append(k)
	var b := Hands.new(); b.does = func(it: Intent) -> void: it.aim = aim; it.ground = Place.flat(aim); if act != "": it.set(act, true)
	hero.set_brain(b)
	cam = CameraRig.new(); cam.target = hero; cam.zoom = float(o.zoom); add_child(cam); cam.make_current()
	await wait(0.3)
	if scene("следы"):
		await put(at(-1.0, -15.0), at(-4.3, -18.5)); Projectile.spawn(hero, Projectile.Kind.FIREBALL, 1.0); await wait(0.5); await shot("копоть горячая"); await wait(2.6); await shot("копоть остыла")
		await put(at(2.0, -19.5), at(3.0, -24.0)); for i in 3: aim = at(1.6 + i * 1.1, -24.0) + Vector3.UP; await wait(0.25); Projectile.spawn(hero, Projectile.Kind.BLADE, 1.0); await wait(0.3)
		await shot("разрезы"); await put(at(4.3, -16.3), at(4.3, -18.5)); Projectile.spawn(hero, Projectile.Kind.BLADE, 1.0); await wait(1.4); await shot("разрез на колонне")
		await put(at(-2.6, -19.6), at(-3.0, -24.0)); act = "flame"; await wait(1.6); await shot("струя"); act = ""; await wait(2.6); await shot("после струи")
	if scene("бочка"):
		var t := thing("Boom_5"); for i in 3: men[i].appear(true); men[i].reset(t.at + [Vector3(1.4, 0, -0.4), Vector3(-1.0, 0, 1.5), Vector3(0.6, 0, 2.4)][i], t.at + Vector3(0, 0, 5)); men[i].control = true
		await put(t.at + Vector3(1.0, 0, 6.2), t.at); place.things.light(t, Things.FUSE, hero); await wait(0.35); await shot("фитиль"); await wait(0.2)
		for q: Array in [["взрыв 1", 0.0], ["взрыв 2", 0.12], ["взрыв 3", 0.25], ["летят", 0.35], ["легли", 2.6]]: await wait(q[1]); await shot(q[0])
	if scene("вещи"):
		await put(at(4.2, 3.4), at(8.0, 1.2)); await shot("двор до"); Projectile.spawn(hero, Projectile.Kind.FIREBALL, 1.0); await wait(0.42); await shot("ящики 1"); await wait(0.2); await shot("ящики 2"); await wait(2.8); await shot("ящики легли")
		await put(at(0.0, -15.6), at(0, -20.5)); await shot("зал до"); Projectile.spawn(hero, Projectile.Kind.FIREBALL, 1.0); await wait(0.36); place.things._on_struck(Echo.blow(at(0.3, -20.0) + Vector3.UP, 3.0, 60.0, true, hero)); await wait(0.1); await shot("стол 1"); await wait(0.25); await shot("стол 2"); await wait(2.6); await shot("стол после")
		await put(at(-3.6, -19.0), at(-5.7, -23.6)); Projectile.spawn(hero, Projectile.Kind.FIREBALL, 1.0); await wait(0.5); await shot("полка"); await wait(2.6); await shot("полка после")
	get_tree().quit()
