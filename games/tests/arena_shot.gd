extends Node
## Снимает арену без боя: сверху целиком и с камеры игры из нескольких мест. Нужен только разработчику.
## xvfb-run -a godot --path . --resolution 1280x720 res://tests/arena_shot.tscn -- window map=divide out=/tmp/shots from=hero,-6:2,8:-3 t=1.0
## from: откуда смотрит камера игры (hero это место героя, иначе x:z); top=0 не снимать сверху; men=0 без фигур; t: сколько секунд боя прошло (ловушки едут); zoom=0.5 вдвое ближе
var map := "divide"; var out := "/tmp/shots"; var from := "hero"; var top := true; var men := true; var t := 1.0; var tag := ""; var zoom := 1.0; var day := 0.0; var step := 1; var look := 0
var arena: Place; var cam := Camera3D.new()
func _ready() -> void:
	for s in OS.get_cmdline_user_args():
		var kv := s.split("=")
		match kv[0]:
			"map": map = kv[1]
			"out": out = kv[1]
			"from": from = kv[1]
			"top": top = kv[1] == "1"
			"men": men = kv[1] == "1"
			"t": t = float(kv[1])
			"tag": tag = kv[1]
			"zoom": zoom = float(kv[1])
			"step": step = int(kv[1])          # лагерь гоблинов: сложность состава и вариант формы
			"look": look = int(kv[1])
			"day": day = float(kv[1])          # общая карта: 0 свет пещеры, 1 день
	DirAccess.make_dir_recursive_absolute(out)
	# на сборочной машине нет видеокарты: сглаживание и тени попроще
	get_viewport().msaa_3d = Viewport.MSAA_4X if OS.get_cmdline_user_args().has("aa=1") else Viewport.MSAA_DISABLED
	RenderingServer.directional_shadow_atlas_set_size(2048, true)
	get_viewport().positional_shadow_atlas_size = 1024
	var world := Node3D.new(); add_child(world); Fx.world = world
	var duel := (load("res://scenes/duel.tscn") as PackedScene).instantiate()
	var env := duel.get_node("WorldEnvironment") as WorldEnvironment; var moon := duel.get_node("Moon") as DirectionalLight3D
	for n: Node in [env, moon]: duel.remove_child(n); n.owner = null; add_child(n)
	duel.free()
	var was := Time.get_ticks_msec()
	Camps.look = look
	arena = Maps.build(map); add_child(arena)
	print("построена за %d мс" % (Time.get_ticks_msec() - was))
	arena.light_up(env.environment, moon)
	if arena is OpenWorld: (arena as OpenWorld).shine(day, env.environment, moon)
	var tris := 0
	for m in arena.find_children("*", "MeshInstance3D", true, false): tris += (m as MeshInstance3D).mesh.get_faces().size() / 3
	print("треугольников ", tris, ", ламп ", arena.find_children("*", "OmniLight3D", true, false).size())
	if men and arena is GoblinCamp: _gang()
	elif men:
		_man("res://scenes/mage_hero.tscn", arena.hero_at, arena.foe_at)
		var foes := arena.places(4); if foes.is_empty(): foes = [arena.foe_at]
		for i in foes.size(): _man("res://scenes/knight.tscn" if i > 0 else "res://scenes/mage_enemy.tscn", foes[i], arena.hero_at)
	add_child(cam); cam.current = true
	arena.restart()
	# ловушки доезжают до нужной секунды без картинки
	RenderingServer.render_loop_enabled = false
	var stop := Engine.get_physics_frames() + int(t * 120.0)
	while Engine.get_physics_frames() < stop: await get_tree().physics_frame
	Engine.time_scale = 0.02          # пока снимаем, время почти стоит: на сборочной машине кадр рисуется долго
	RenderingServer.render_loop_enabled = true
	if top:
		var box := Rect2(Vector2(-14, -14), Vector2(28, 28))
		if arena is BuiltArena: box = (arena as BuiltArena)._box
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = maxf(box.size.y, box.size.x * 9.0 / 16.0) + 2.0
		cam.look_at_from_position(Vector3(box.get_center().x, 40, box.get_center().y + 0.01), Vector3(box.get_center().x, 0, box.get_center().y), Vector3.FORWARD)
		cam.far = 120.0
		await _shot("%s%s_top" % [map, tag])
		cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	# весь лагерь под углом игры
	if arena is GoblinCamp:
		var box := (arena as BuiltArena)._box; var mid := Vector3(box.get_center().x, 0, box.get_center().y - 0.5)
		cam.fov = 42.0; cam.far = 200.0
		cam.look_at_from_position(mid + CameraRig.OFFSET * maxf(box.size.x / 19.5, box.size.y / 14.5), mid)
		await _shot("%s%s_all" % [map, tag])
	var i := 0
	for q in from.split(",", false):
		var p := arena.hero_at if q == "hero" else arena.foe_at if q == "foe" else Vector3(float(q.split(":")[0]), 0, float(q.split(":")[1]))
		var at := Vector3(p.x, 0.9, p.z + 1.0)
		cam.fov = 42.0
		cam.look_at_from_position(at + CameraRig.OFFSET * zoom, at)
		await _shot("%s%s_%d" % [map, tag, i])
		i += 1
	Settings.leave()
## Гоблины по правилам лагеря, у костров сидят.
func _gang() -> void:
	var size: String = Maps.CAMPS[map].size
	var rng := RandomNumberGenerator.new(); rng.seed = look + 7
	var kinds := Camps.roll(size, step, rng)
	print(kinds, " ", Camps.words(Camps.sum(kinds)))
	var crew := Camps.crew(kinds); var at := arena.posts(crew); var pale := (arena as GoblinCamp).where != GoblinCamp.Where.CAVE
	_man("res://scenes/mage_hero.tscn", arena.hero_at, arena.foe_at)
	for i in crew.size():
		var f: Fighter = Foes.caster(crew[i].kind) if crew[i].kind == "goblin_shaman" else Foes.make(crew[i].kind)
		add_child(f); f.set_brain(Brain.new()); f.endless_hp = true
		f.reset(at[i], arena.watch(at[i])); f.visual().reset(); f.control = true
		if f is Goblin and arena.seat_at(at[i]): (f as Goblin).seated = 1.0
		if pale: f.visual()._paint_all("lift", 0.62); f.visual()._paint_all("rim", 0.05)
func _man(scene: String, at: Vector3, look: Vector3) -> void:
	var f := (load(scene) as PackedScene).instantiate() as Fighter
	add_child(f); f.set_brain(Brain.new()); f.endless_hp = true
	if f is Mage and not f.is_player: (f as Mage).visual().dress(AILevel.get_level(2, AILevel.School.FIRE))
	f.reset(at, look); f.visual().reset(); f.control = true
func _shot(name_: String) -> void:
	for i in 3: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, name_])
