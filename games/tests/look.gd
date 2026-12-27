extends Node3D
## Снимки карты с игровой камеры, без интерфейса. Запуск (нужен экран): godot --path . --fixed-fps 8 --resolution 960x540 res://tests/look.tscn -- map=outpost out=/tmp/outpost/a at=0.2,17.3 at=0,12 ...
## Герой встаёт в каждую точку, камера смотрит как в игре. knights= и mages= ставят врагов по местам, posts=1 все в зале, sit=0 маг стоит, zoom= приближение, top=1 вид сверху.
## eye=x,y,z,x,y,z своя камера: откуда и куда.

const HERO := preload("res://scenes/mage_hero.tscn")
const FOE := preload("res://scenes/mage_enemy.tscn")
const KNIGHT := preload("res://scenes/knight.tscn")

func _ready() -> void:
	get_viewport().scaling_3d_scale = 0.6
	var o := {"map": "outpost", "out": "/tmp/look", "knights": "4", "mages": "1", "posts": "0", "sit": "1", "zoom": "1", "top": "0", "eye": "", "mine": "0"}
	var spots: Array[Vector3] = []
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		if kv[0] == "at": var p := kv[1].split_floats(","); spots.append(Vector3(p[0], 0, p[1]))
		else: o[kv[0]] = kv[1]
	var duel := (load("res://scenes/duel.tscn") as PackedScene).instantiate()
	for n: String in ["WorldEnvironment", "Moon"]:
		var c := duel.get_node(n)
		duel.remove_child(c); c.owner = null
		add_child(c)
	duel.free()
	var fx := Node3D.new(); add_child(fx); Fx.world = fx
	var place := Maps.build(o.map); add_child(place)
	var hero := HERO.instantiate() as Mage; add_child(hero)
	if place is Outpost: (place as Outpost).hero = hero; (place as Outpost).layout = int(o.posts)
	for i in int(o.mages):
		var m := FOE.instantiate() as Mage; add_child(m)
		var p := place.spot(i, int(o.mages), true)
		m.reset(p, place.watch(p))
		if i == 0 and place.posted: m.seated = float(o.sit); place.chair(m.seated)
	for i in int(o.knights):
		var k := KNIGHT.instantiate() as Knight; add_child(k)
		var p := place.spot(i, int(o.knights), false)
		k.reset(p, place.watch(p))
	if o.mine == "1": place.paint(1.0)
	var cam := CameraRig.new(); cam.target = hero; cam.zoom = float(o.zoom); add_child(cam); cam.make_current()
	for i in spots.size():
		hero.reset(spots[i], spots[i] + Vector3(0, 0, -5))
		for k in 8: await get_tree().process_frame
		if o.top == "1" or o.eye != "":
			var e := (o.eye as String).split_floats(",")
			cam.set_process(false)
			if o.eye != "": cam.look_at_from_position(Vector3(e[0], e[1], e[2]), Vector3(e[3], e[4], e[5]))
			else: cam.look_at_from_position(spots[i] + Vector3(0, 34, 0.1), spots[i])
			for k in 3: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%d.png" % [o.out, i])
	get_tree().quit()
