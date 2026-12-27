extends Node3D
## Герой и маги рядком: одежда, вещи и позы рук. Нужен только разработчику.
## godot --path . res://tests/dress.tscn -- window worn=sword,shield/staff,cape act=NONE,BOLT,CHARGE at=0.0 out=/tmp/dress.png [view=front|side|back|top] [go=1] [foes=1:0,2:1] [old=1] [show=1]
## worn: наряды через «/», вещи через запятую. Каждому наряду свой ряд, по столбцу на действие. foes: маги врага, сила:стихия.
const HERO := preload("res://scenes/mage_hero.tscn")
const FOE := preload("res://scenes/mage_enemy.tscn")

func _ready() -> void:
	var o := {worn = "", act = "NONE", at = "", out = "/tmp/dress.png", view = "front", go = "0", foes = "", old = "0", gap = "2.0", tall = "2.6", shield = "0", scale = "0.8", show = "0"}
	for a in OS.get_cmdline_user_args():
		var kv := (a + "=1").split("=")
		o[kv[0]] = kv[1]
	Fx.world = self
	Balance.MAGE_MEN = o.old != "1"
	get_viewport().msaa_3d = Viewport.MSAA_2X
	get_viewport().scaling_3d_scale = float(o.scale)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.17, 0.20, 0.26)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.70, 0.86)
	env.ambient_light_energy = 0.55
	env.glow_enabled = true
	env.glow_hdr_threshold = 1.1
	env.glow_intensity = 0.5
	var stage: bool = o.show == "1"      # show=1: тёмный фон, свет и подставки, как на странице персонажа
	if stage:
		env.background_color = Color(0.045, 0.06, 0.09)
		env.ambient_light_color = Color(0.55, 0.63, 0.80)
		env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		env.glow_intensity = 0.6
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, 35, 0)
	sun.light_energy = 1.4
	sun.shadow_enabled = true
	add_child(sun)
	if stage:
		sun.rotation_degrees = Vector3(-32, 34, 0)
		sun.light_color = Color(1.0, 0.94, 0.86)
		sun.light_energy = 1.15
		var rim := DirectionalLight3D.new()
		rim.rotation_degrees = Vector3(-18, -140, 0)
		rim.light_color = Color(0.45, 0.65, 1.0)
		rim.light_energy = 1.1
		add_child(rim)
	var floor_ := MeshInstance3D.new()
	var pl := PlaneMesh.new()
	pl.size = Vector2(60, 60)
	floor_.mesh = pl
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.24, 0.26, 0.30)
	floor_.material_override = fm
	add_child(floor_)
	floor_.visible = not stage
	var disk := CylinderMesh.new()
	disk.top_radius = 0.60
	disk.bottom_radius = 0.64
	disk.height = 0.08
	disk.radial_segments = 48
	fm.albedo_color = Color(0.20, 0.24, 0.31) if stage else fm.albedo_color
	var acts := (o.act as String).split(",")
	var rows: Array = []
	if o.foes != "": rows.append_array(Array((o.foes as String).split("/")))
	else: rows.append_array(Array((o.worn as String).split("/")))
	var deep := 3.0
	var line: bool = o.foes == "" and acts.size() == 1          # одно действие: наряды в один ряд, иначе стоят друг за другом
	for r in rows.size():
		var cells: Array = Array((rows[r] as String).split(",")) if o.foes != "" else Array(acts)
		for i in cells.size():
			Wardrobe.worn = {look = "guy"}
			if o.foes == "":
				for id in (rows[r] as String).split(",", false): Wardrobe.worn[Wardrobe.THINGS[id].place] = id
			var m := (FOE if o.foes != "" else HERO).instantiate() as Mage
			add_child(m)
			var place := Vector3((i - (cells.size() - 1) * 0.5) * float(o.gap), 0, (r - (rows.size() - 1) * 0.5) * deep)
			if line: place = Vector3((r - (rows.size() - 1) * 0.5) * float(o.gap), 0, 0)
			m.reset(place, Vector3(0, 0, 100))
			if stage:
				var under := MeshInstance3D.new()
				under.mesh = disk
				under.material_override = fm
				under.position = place + Vector3.DOWN * 0.04
				add_child(under)
			m.yaw = {side = PI * 0.5, back = PI, back2 = PI - 0.5}.get(o.view, 0.35)
			m.rotation = Vector3.ZERO
			m.set_physics_process(false)
			m.control = true
			var v := m.visual()
			v.set_process(false)
			if o.foes != "":
				var p: PackedStringArray = (str(cells[i]) + ":0").split(":")
				v.dress(AILevel.get_level(int(p[0]), int(p[1]) as AILevel.School))
			v.reset()
			v.rotation.y = m.yaw
			if float(o.go) > 0.0: m.velocity = m.facing() * Balance.SPEED * float(o.go)
			for j in 40: v._process(1.0 / 60.0)
			if v.cape: v.cape.snap()
			var name_: String = acts[mini(i, acts.size() - 1)] if o.foes == "" else acts[0]
			m.shield = o.shield == "1"
			if name_ == "THRUST": v._thrust = [1.0, 1.0]
			elif name_ == "THROW": v._throw = 1.0
			elif name_ == "SLAM": v._slam = 1.0
			elif name_ != "NONE": m.act = Mage.Act[name_]
			var long: float = float(o.at) if o.at != "" else {BOLT = 0.12, CHARGE = 1.2, FLAME = 0.6, DRINK = 0.6, DRILL = 1.0, PILLAR = 0.3, VORTEX = 0.3, GUST = 0.08, BLADE = 0.1, THRUST = 0.05, THROW = 0.05, SLAM = 0.05}.get(name_, 0.2)
			var t := 0.0
			while t < long:
				t += 1.0 / 120.0
				m.act_time = t
				m.charge = clampf(t / 1.2, 0.0, 1.0) if name_ in ["CHARGE", "DRILL"] else 0.0
				v._process(1.0 / 120.0)
	var cam := Camera3D.new()
	add_child(cam)
	var size_ := get_viewport().get_visible_rect().size
	if o.view == "top":
		cam.fov = 26
		cam.look_at_from_position(Vector3(0, 13.6, 9.2) + Vector3(0, 0.9, 0), Vector3(0, 0.9, 0))
	else:
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = maxf(float(o.tall) * (1 if line else rows.size()), float(o.gap) * (rows.size() if line else acts.size()) * size_.y / size_.x)
		cam.look_at_from_position(Vector3(0, 7.0, 20.0), Vector3(0, 0.95, 0))
	for i in 3: await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(o.out)
	get_tree().quit()
