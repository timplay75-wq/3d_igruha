extends Node
## Снимает страницу расстановки. Нужен только разработчику.
## xvfb-run -a godot --path . --resolution 1920x1080 res://tests/placement_shot.tscn -- window map=divide foes=sword,sword,archer,mage2 out=/tmp/shots
## page=foes: вместо неё страница «Противники», откуда она открывается
var map := "divide"; var foes := "sword,sword,archer,mage2"; var out := "/tmp/shots"; var tag := ""; var zoom := 1.0; var where := "place"
func _ready() -> void:
	for s in OS.get_cmdline_user_args():
		var kv := s.split("=")
		match kv[0]:
			"map": map = kv[1]
			"foes": foes = kv[1]
			"out": out = kv[1]
			"tag": tag = kv[1]
			"zoom": zoom = float(kv[1])
			"page": where = kv[1]
	DirAccess.make_dir_recursive_absolute(out)
	RenderingServer.render_loop_enabled = false
	Duel.hurry = true
	var duel := (load("res://scenes/duel.tscn") as PackedScene).instantiate() as Duel
	add_child(duel)
	for i in 30: await get_tree().process_frame
	Settings.map = map; duel.parade()
	Roster.list.clear()
	for f in foes.split(",", false):
		if f.begins_with("mage"): Roster.add("mage", int(f[4]), int(f[6]) if f.length() > 6 else randi() % 3)          # mage3-3: третий уровень, лёд
		else: Roster.add(f)
	duel.menu.open(where)
	var page := duel.menu._root as Placement
	if page and zoom != 1.0: page._zoom(zoom, page.screen(page.dolls[0].global_position))
	for i in 20: await get_tree().process_frame
	if page: page.picked = Roster.list.size() - 1; page._fill()
	RenderingServer.render_loop_enabled = true
	for i in 4: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s_%s%s.png" % [out, "placement" if where == "place" else where, map, tag])
	Settings.leave()
