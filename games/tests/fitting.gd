extends Node3D
## Примерка вблизи: каждый наряд с нескольких сторон, одной картинкой. Нужен только разработчику.
## godot --path . res://tests/fitting.tscn -- window worn=sword,shield/staff,cape views=20,90,180,270 at=full|head|hand|off|torso act=NONE go=0 out=/tmp/fit.png [cell=400x520]
## punch=0,1,2: удары вместо поз, строка на оружие, столбцы: замах, касание, конец каждого удара; сторона одна, первая из views.
## Строка на наряд, столбец на сторону: угол в градусах, 0 лицом к камере, 90 левым боком. С буквой t камера игры сверху: 0t.
const HERO := preload("res://scenes/mage_hero.tscn")
const FOCUS := {full = [Vector3(0, 0.98, 0), 2.35], head = [Vector3(0, 1.66, 0.02), 0.62], torso = [Vector3(0, 1.35, 0), 1.0]}

func _ready() -> void:
	var o := {worn = "", views = "20,90,180,270", at = "full", act = "NONE", go = "0", out = "/tmp/fit.png", cell = "400x520", shield = "0", secs = "0.8", size = "0", play = "1", punch = ""}
	for a in OS.get_cmdline_user_args():
		var kv := (a + "=1").split("=")
		o[kv[0]] = kv[1]
	Fx.world = self
	var cell := Vector2i(int(o.cell.split("x")[0]), int(o.cell.split("x")[1]))
	get_window().size = cell
	get_viewport().msaa_3d = Viewport.MSAA_4X
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.17, 0.20, 0.26)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.70, 0.86)
	env.ambient_light_energy = 0.6
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var cam := Camera3D.new()
	add_child(cam)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 30, 0)
	sun.light_energy = 1.4
	cam.add_child(sun)
	var rows := (o.worn as String).split("/")
	var views := (o.views as String).split(",")
	if o.punch != "": await _punches(o, rows, cam, cell, views[0]); get_tree().quit(); return
	var sheet := Image.create(cell.x * views.size(), cell.y * rows.size(), false, Image.FORMAT_RGB8)
	for r in rows.size():
		Wardrobe.worn = {look = "guy"}
		for id in rows[r].split(",", false): Wardrobe.worn[Wardrobe.THINGS[id].place] = id
		var m := HERO.instantiate() as Mage
		add_child(m)
		m.reset(Vector3.ZERO, Vector3(0, 0, 100))
		m.yaw = 0.0
		m.set_physics_process(false)
		m.control = true
		m.shield = o.shield == "1"
		m.velocity = m.facing() * Balance.SPEED * float(o.go)
		var v := m.visual()
		v.set_process(false)
		v.reset()
		v.rotation.y = 0.0
		if v.cape: v.cape.set_process(false)
		v.tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		var n := int(float(o.secs) * 60.0)
		for i in n:
			if o.act != "NONE" and i == n - 24: m.act = Mage.Act[o.act]
			if m.act != Mage.Act.NONE: m.act_time = (i - n + 24) / 60.0; m.charge = m.act_time
			v.tree.advance(1.0 / 60.0)
			v._process(1.0 / 60.0)
			await get_tree().process_frame                    # позы рук и плащ встают на место в конце кадра
			if v.cape: v.cape._process(1.0 / 60.0)
		v.bubble.visible = false
		for g in v.hand_glow: g.visible = false
		await RenderingServer.frame_post_draw                  # кости встают на место в конце кадра
		var f: Array = FOCUS.get(o.at, [Vector3.ZERO, 0.42])
		if o.at == "hand": f[0] = v.skel.global_transform * v.pose.right.hand
		elif o.at == "off": f[0] = v.skel.global_transform * v.pose.left.hand; f[1] = 0.8
		for c in views.size():
			var top := views[c].ends_with("t")
			var a := deg_to_rad(float(views[c].trim_suffix("t")))
			cam.projection = Camera3D.PROJECTION_ORTHOGONAL
			cam.size = float(o.size) if float(o.size) > 0.0 else f[1]
			var from := Vector3(sin(a), 1.48 if top else 0.18, cos(a)).normalized() * 6.0
			cam.look_at_from_position(f[0] + from, f[0])
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(img, Rect2i(Vector2i.ZERO, cell), Vector2i(c * cell.x, r * cell.y))
		m.queue_free()
		await get_tree().process_frame
	sheet.save_png(o.out)
	get_tree().quit()

## Удары по кадрам: замах, миг касания, чуть позже.
func _punches(o: Dictionary, rows: PackedStringArray, cam: Camera3D, cell: Vector2i, view: String) -> void:
	var which := (o.punch as String).split(",")
	var sheet := Image.create(cell.x * which.size() * 3, cell.y * rows.size(), false, Image.FORMAT_RGB8)
	for r in rows.size():
		Wardrobe.worn = {look = "guy"}
		for id in rows[r].split(",", false): Wardrobe.worn[Wardrobe.THINGS[id].place] = id
		var m := HERO.instantiate() as Mage
		add_child(m)
		m.equip()
		m.reset(Vector3.ZERO, Vector3(0, 0, 100))
		m.yaw = 0.0
		m.set_physics_process(false)
		m.control = true
		var v := m.visual()
		v.set_process(false)
		v.reset()
		v.rotation.y = 0.0
		if v.cape: v.cape.set_process(false)
		v.tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		var tick := func() -> void:
			v.tree.advance(1.0 / 60.0); v._process(1.0 / 60.0)
			await get_tree().process_frame
			if v.cape: v.cape._process(1.0 / 60.0)
		for i in 30: await tick.call()
		v.bubble.visible = false
		var a := deg_to_rad(float(view.trim_suffix("t")))
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = float(o.size) if float(o.size) > 0.0 else 3.0
		var eye := Vector3(sin(a), 1.0 if view.ends_with("t") else 0.18, cos(a)).normalized() * 6.0
		cam.look_at_from_position(Vector3(0, 1.0, 0) + eye, Vector3(0, 1.0, 0))
		for c in which.size():
			var w := m.gear.weapon
			m.punch_index = int(which[c]); m.act = Mage.Act.PUNCH; m.act_time = 0.0
			m.punch_swung.emit(m.punch_index)
			var shots := [w.hit_at * 0.62, w.hit_at, w.hit_at + 0.09]
			for k in 3:
				while m.act_time < shots[k]: m.act_time += 1.0 / 60.0; await tick.call()
				await RenderingServer.frame_post_draw
				await RenderingServer.frame_post_draw
				var img := get_viewport().get_texture().get_image()
				img.convert(Image.FORMAT_RGB8)
				sheet.blit_rect(img, Rect2i(Vector2i.ZERO, cell), Vector2i((c * 3 + k) * cell.x, r * cell.y))
			while m.act_time < w.lasts(m.punch_index): m.act_time += 1.0 / 60.0; await tick.call()
		m.queue_free()
		await get_tree().process_frame
	sheet.save_png(o.out)
