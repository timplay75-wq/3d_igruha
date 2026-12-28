extends Node3D
## Позы врагов рядком на одном снимке: по одному на каждый миг удара. Нужен только разработчику, без самой арены это намного быстрее, чем film.
## godot --path . res://tests/poses.tscn -- window kind=heavy act=SWING at=0.1,0.4,0.58,0.64,0.72,1.0 out=/tmp/heavy.png [view=front|side|back|top] [flip=1] [go=1]
var kind := "sword"; var acts: Array[String] = ["NONE"]; var at: Array[float] = [0.0]; var out := "/tmp/poses.png"; var view := "front"; var flip := false; var go := 0.0; var gap := 2.4; var tall := 3.0
var line := false                     ## все виды в один ряд, каждый по разу
func _ready() -> void:
	for s in OS.get_cmdline_user_args():
		var kv := s.split("=")
		match kv[0]:
			"kind": kind = kv[1]
			"act": acts.assign(Array(kv[1].split(",")))
			"at": at.clear(); for x in kv[1].split(","): at.append(float(x))
			"out": out = kv[1]
			"view": view = kv[1]
			"flip": flip = kv[1] == "1"
			"go": go = float(kv[1])
			"gap": gap = float(kv[1])
			"line": line = kv[1] == "1"
			"tall": tall = float(kv[1])
	Fx.world = self
	get_viewport().msaa_3d = Viewport.MSAA_4X
	var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.20, 0.23, 0.29); env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.62, 0.70, 0.86); env.ambient_light_energy = 0.55
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-48, 35, 0); sun.light_energy = 1.5; add_child(sun)
	var floor_ := MeshInstance3D.new(); var pl := PlaneMesh.new(); pl.size = Vector2(60, 60); floor_.mesh = pl; var fm := StandardMaterial3D.new(); fm.albedo_color = Color(0.26, 0.28, 0.32); floor_.material_override = fm; add_child(floor_)
	var kinds := kind.split(","); var n := 0; var rows := 1 if line else kinds.size() * acts.size(); var men: Array[Knight] = []
	for q in kinds:
		for a in acts:
			for i in at.size():
				var k := Foes.make(q); add_child(k); men.append(k)
				k.reset(Vector3((n - (kinds.size() - 1) * 0.5) * gap, 0, 0) if line else Vector3((i - (at.size() - 1) * 0.5) * gap, 0, -(n - (rows - 1) * 0.5) * -3.2), Vector3(0, 0, 100)); k.yaw = {side = PI * 0.5, back = PI}.get(view, 0.35); k.rotation = Vector3.ZERO
				k.set_physics_process(false); k.backhand = flip; k.visual().set_process(false); k.visual().reset(); k.visual().rotation.y = k.yaw
				if go > 0.0: k.velocity = k.facing() * Balance.SPEED * go
				for j in 40: k.visual()._process(1.0 / 60.0)
				if a != "NONE": k._set_act(Knight.Act[a])
				var t := 0.0
				while t < at[i]:
					t = minf(t + 1.0 / 120.0, at[i]); k.act_time = t
					if k.striking() and t >= k._blow.windup: k._fell = true
					k.visual()._process(1.0 / 120.0)
			n += 1
	var cam := Camera3D.new(); add_child(cam)
	var wide := (kinds.size() if line else at.size()) * gap
	if view == "top": cam.fov = 42; cam.look_at_from_position(Vector3(0, 13.6, 9.2) * maxf(wide / 17.0, 0.5) + Vector3(0, 0.9, 0), Vector3(0, 0.9, 0))
	else:
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = maxf(tall * rows, wide * get_viewport().get_visible_rect().size.y / get_viewport().get_visible_rect().size.x)
		cam.look_at_from_position(Vector3(0, 6.0, 20.0), Vector3(0, 1.05, 0))
	for i in 3: await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image()
	if view != "top":
		var px := im.get_height() / cam.size
		var high := mini(im.get_height(), int((rows * 3.2 + 0.6) * px))
		im = im.get_region(Rect2i(0, clampi((im.get_height() - high) / 2 - int(0.35 * px), 0, im.get_height() - high), im.get_width(), high))
	im.save_png(out)
	get_tree().quit()
