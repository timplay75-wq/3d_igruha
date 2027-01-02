extends Node3D
## Ноги на бегу в восемь сторон: ступни идут вдоль движения, достают до земли и не сталкиваются. Запускать и после замены модели героя.
## godot --headless --path . res://tests/strides.tscn -- [model=res://assets/models/hero.glb или вид врага: sword, goblin]
## С картинкой: -- window out=/tmp/strides.png [dirs=0,45,90,135,180] [from=45]. Ряд на направление, в ряду миги одного шага. from: первые миги после смены направления с этого.
const HERO := preload("res://scenes/mage_hero.tscn")
const DT := 1.0 / 60.0
var _bad := 0
var _n := 0
var _probe: Probe

class Probe extends SkeletonModifier3D:
	var look: Callable
	func _process_modification_with_delta(_d: float) -> void: look.call()

func _say(ok: bool, what: String) -> void:
	_n += 1
	if not ok: _bad += 1
	print(("да   " if ok else "НЕТ  ") + what)

func _ready() -> void:
	var o := {out = "", model = "", dirs = "45,90,135,-45", from = ""}
	for a in OS.get_cmdline_user_args():
		var kv := (a + "=1").split("=")
		o[kv[0]] = kv[1]
	Fx.world = self
	if o.out != "": await _picture(o)
	else: await _measure(o.model)
	get_tree().quit()

func _make(model: String, at: Vector3) -> Fighter:
	var m: Fighter = Foes.make(model) if Foes.LIST.has(model) and not Foes.MAGIC.has(model) else HERO.instantiate()
	add_child(m)
	m.reset(at, at + Vector3(0, 0, 50))
	m.set_physics_process(false)
	m.yaw = 0.0
	var v := m.get_node("Visual") as BodyVisual
	v.set_process(false)
	v.set_physics_process(false)
	v.rotation.y = 0.0
	if model.begins_with("res:"): v._put_model(load(model))
	v.tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	v.skel.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL
	return m

func _run(m: Fighter, deg: float, n: int, speed := 1.0) -> void:
	var v := m.get_node("Visual") as BodyVisual
	m.velocity = Vector3(sin(deg_to_rad(deg)), 0, cos(deg_to_rad(deg))) * Balance.SPEED * speed
	for i in n:
		v._process(DT)
		v.tree.advance(DT)
		v.skel.advance(DT)
		if is_instance_valid(_probe): await get_tree().process_frame     # позы считаются в конце кадра

func _measure(model: String) -> void:
	var m := _make(model, Vector3.ZERO)
	var v := m.get_node("Visual") as BodyVisual
	var s := v.skel
	var at := {}                          # кости на деле: после поз, а не только после анимации
	_probe = Probe.new()              # последним после всех поз: так видно то же, что и на экране
	s.add_child(_probe)
	_probe.look = func() -> void:
		for b: String in ["Foot.L", "Foot.R", "UpperArm.L", "UpperArm.R", "UpperLeg.L", "UpperLeg.R", "Head"]: at[b] = s.get_bone_global_pose(CastPose._bone(s, b))
	await _run(m, 0.0, 60)
	var head0 := (at["Head"] as Transform3D).basis.orthonormalized()
	for deg in range(0, 360, 45):
		await _run(m, deg, 60)
		var go := Vector3(sin(deg_to_rad(deg)), 0, cos(deg_to_rad(deg)))
		var side := go.cross(Vector3.UP)
		var along := [INF, -INF]; var off := 0.0; var low := [INF, INF]; var near := INF; var chest := 0.0; var head := 0.0
		for i in 60:
			await _run(m, deg, 1)
			var f: Array[Vector3] = [(at["Foot.L"] as Transform3D).origin, (at["Foot.R"] as Transform3D).origin]
			for q in 2:
				along = [minf(along[0], f[q].dot(go)), maxf(along[1], f[q].dot(go))]
				off = maxf(off, absf(f[q].dot(side)))
				low[q] = minf(low[q], f[q].y)
			near = minf(near, Vector2(f[0].x - f[1].x, f[0].z - f[1].z).length())
			var c: Vector3 = (at["UpperArm.L"] as Transform3D).origin - (at["UpperArm.R"] as Transform3D).origin
			chest += rad_to_deg(atan2(-c.z, c.x)) / 60.0
			head = maxf(head, rad_to_deg(((at["Head"] as Transform3D).basis.orthonormalized() * head0.inverse()).get_rotation_quaternion().get_angle()))
		var d := "%d°: шаг %.2f м, вбок от хода до %.2f, низ %.2f и %.2f, между ступнями от %.2f, грудь %.0f°, голова до %.0f°" % [deg, along[1] - along[0], off, low[0], low[1], near, chest, head]
		_say(along[1] - along[0] > 0.8 and off < 0.2 and maxf(low[0], low[1]) < 0.08 and near > 0.12 and absf(chest) < 50.0, d)
	# на границе бега вперёд и назад ноги не мечутся
	var flips := 0; var was := 0.0
	for i in 120:
		await _run(m, 106.0 + 8.0 * sin(i * 0.5), 1)
		var g: float = v.get("_gait") if "_gait" in v else 0.0
		if signf(g) != signf(was) and i > 20: flips += 1
		was = g
	_say(flips == 0, "прицел дрожит у границы: смен бега %d" % flips)
	# остановился: таз вернулся
	await _run(m, 0.0, 60, 0.0)
	var h: Vector3 = (at["UpperLeg.L"] as Transform3D).origin - (at["UpperLeg.R"] as Transform3D).origin
	_say(absf(atan2(-h.z, h.x)) < 0.45, "стоит: таз %.0f°" % rad_to_deg(atan2(-h.z, h.x)))
	print("итог: %d из %d" % [_n - _bad, _n])

func _picture(o: Dictionary) -> void:
	get_viewport().msaa_3d = Viewport.MSAA_4X
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.20, 0.23, 0.29)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.70, 0.86)
	env.ambient_light_energy = 0.6
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-48, 35, 0); sun.light_energy = 1.5; sun.shadow_enabled = true; add_child(sun)
	var fl := MeshInstance3D.new(); var pl := PlaneMesh.new(); pl.size = Vector2(60, 60); fl.mesh = pl; add_child(fl)
	var fm := StandardMaterial3D.new(); fm.albedo_color = Color(0.30, 0.33, 0.37); fl.material_override = fm
	var dirs: PackedStringArray = o.dirs.split(",")
	for r in dirs.size():
		for c in 6:
			var m := _make(o.model, Vector3((c - 2.5) * 1.7, 0, (r - (dirs.size() - 1) * 0.5) * 3.0))
			if o.from != "": _run(m, float(o.from), 60)
			_run(m, float(dirs[r]), 1 + c * 3 if o.from != "" else 60 + c * 5)
	var cam := Camera3D.new(); add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = dirs.size() * 2.35 + 0.6
	cam.look_at_from_position(Vector3(0, 20.0, 20.0), Vector3(0, 0.8, 0))
	for i in 4: await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(o.out)
	print("снято")
