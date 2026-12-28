class_name BreathFx
## Ледяное дыхание: раструб морозного тумана изо рта, клубы, снежная крошка, иней под струёй. Только рисует.

const SH_PUFF := preload("res://assets/shaders/frost_puff.gdshader")
const SH_BODY := preload("res://assets/shaders/breath.gdshader")
const OFF := GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func puff_mat(c: Color, energy := 1.0, opacity := 0.8) -> ShaderMaterial:
	return Fx.shared("puff%s%.2f_%.2f" % [c.to_html(), energy, opacity], func() -> ShaderMaterial: return Fx.mat(SH_PUFF, {color = c, energy = energy, opacity = opacity})) as ShaderMaterial

## Лист раструба: места вершин считает шейдер.
static func _sheet() -> PlaneMesh:
	return Fx.shared("breath_sheet", func() -> PlaneMesh:
		var q := PlaneMesh.new()
		q.subdivide_width = 23
		q.subdivide_depth = 17
		q.custom_aabb = AABB(Vector3(-5, -2, -1), Vector3(10, 4, 10))
		return q) as PlaneMesh

## Струя. Живёт при голове мага с начала вдоха. Докуда достаёт, говорит скилл.
class Breath extends Node3D:
	const LIFE := 0.52
	var who: Mage
	var see: MageVisual
	var c := Fx.ICE
	var _head := BoneAttachment3D.new()
	var _mouth := Vector3.ZERO        ## где рот относительно кости головы
	var _on := false
	var _over := false
	var _t := 0.0
	var _far := 4.5
	var _deg := 26.0
	var _rays := PackedFloat32Array()
	var _sheets: Array[ShaderMaterial] = []
	var _puffs: GPUParticles3D
	var _snow: GPUParticles3D
	var _rush: GPUParticles3D
	var _low: GPUParticles3D
	var _suck: GPUParticles3D
	var _flare: MeshInstance3D
	var _lights: Array[OmniLight3D] = []
	var _rime: MeshInstance3D
	var _rime_dir := Vector3.ZERO

	static func start(m: Mage) -> Breath:
		var b := Breath.new()
		b.who = m
		b.see = m.visual()
		if b.see == null: return null
		b.c = IceFx.of(m)
		b.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		b._build()
		b.see.add_child(b)
		b._place()
		return b

	func _build() -> void:
		var bone := CastPose._bone(see.skel, "Head")
		var rest := see.skel.get_bone_global_rest(bone)
		_mouth = rest.affine_inverse() * (rest.origin + Vector3(0, 0.07, 0.15))
		_head.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		see.skel.add_child(_head)
		_head.bone_name = see.skel.get_bone_name(bone)
		for q: Array in [[-0.42, 0.62], [0.50, 0.95]]:                 # низ темнее, верх светлый
			var mt := Fx.mat(SH_BODY, {color = c, puff = q[0], energy = q[1], open = 0.0})
			var n := MeshInstance3D.new()
			n.mesh = BreathFx._sheet()
			n.material_override = mt
			n.cast_shadow = OFF
			n.visible = false
			n.sorting_offset = 3.0
			add_child(n)
			_sheets.append(mt)
		_puffs = _stream(120, LIFE, Fx.quad(Vector2.ONE), BreathFx.puff_mat(c, 1.0, 0.66), 0.55, Vector2(0.80, 1.28), Vector2(1.15, 2.0))
		_low = _stream(26, 0.95, Fx.quad(Vector2.ONE), IceFx.mist_mat(c, 0.30), 0.35, Vector2(0.40, 0.62), Vector2(1.1, 1.9))
		_snow = _stream(90, 0.55, IceFx.splinter(), IceFx.ice_shared(c.lerp(Color.WHITE, 0.3), 2.0), 0.55, Vector2(0.65, 1.12), Vector2(0.13, 0.32), true)
		_rush = _stream(50, 0.40, Fx.quad(Vector2(0.045, 0.42)), Fx.spark_mat(c.lerp(Color.WHITE, 0.5), 2.6), 0.55, Vector2(1.0, 1.35), Vector2(0.6, 1.3), true)
		_suck = WindFx.pull(c.lerp(Color.WHITE, 0.3), 0.95, 30, 0.22)
		add_child(_suck)
		_flare = MeshInstance3D.new()
		_flare.mesh = Fx.quad(Vector2.ONE)
		_flare.material_override = Fx.mat(Fx.SH_GLOW, {color = c.lerp(Color.WHITE, 0.4), energy = 0.0})
		_flare.cast_shadow = OFF
		add_child(_flare)
		for i in 2:
			var l := OmniLight3D.new()
			l.light_color = c
			l.light_energy = 0.0
			l.omni_range = [3.6, 5.5][i]
			add_child(l)
			_lights.append(l)

	## Частицы изо рта. speed: доли от скорости, при которой они как раз доходят до конца струи.
	func _stream(n: int, life: float, mesh: Mesh, m: Material, flat: float, speed: Vector2, size: Vector2, points := false) -> GPUParticles3D:
		var pm := ParticleProcessMaterial.new()
		pm.direction = Vector3(0, -0.17, 1)
		pm.flatness = flat
		pm.set_meta("speed", speed)
		pm.set_meta("life", life)
		pm.set_meta("size", size)
		pm.gravity = Vector3(0, -1.0 if not points else -2.5, 0)
		pm.particle_flag_align_y = true                             # клубу это нужно, чтобы знать, куда он летит
		pm.scale_curve = Fx.shared("cv_breath_pt" if points else "cv_breath", func() -> CurveTexture: return Fx.curve([Vector2(0, 0.5), Vector2(0.3, 1), Vector2(0.8, 0.9), Vector2(1, 0)] if points else [Vector2(0, 0.12), Vector2(0.4, 0.62), Vector2(1, 1)])) as CurveTexture
		pm.collision_mode = ParticleProcessMaterial.COLLISION_RIGID
		pm.collision_friction = 0.5
		pm.collision_bounce = 0.05
		var p := Fx.particles(n, life, mesh, m, pm)
		p.emitting = false
		p.sorting_offset = 4.0                                    # поверх инея и холода вокруг мага
		p.fixed_fps = 60
		p.collision_base_size = 0.06 if points else 0.25
		p.visibility_aabb = AABB(Vector3(-6, -3, -3), Vector3(12, 6, 13))
		add_child(p)
		return p

	## Подгоняет частицы под дальность и ширину: в режиме струя длиннее, при двойном льде и шире.
	func _fit() -> void:
		var big := pow(tan(deg_to_rad(_deg)) * _far / (tan(deg_to_rad(Balance.BREATH_ANGLE)) * Balance.BREATH_RANGE), 0.65)
		for p: GPUParticles3D in [_puffs, _low, _snow, _rush]:
			var pm := p.process_material as ParticleProcessMaterial
			var life: float = pm.get_meta("life")
			var speed: Vector2 = pm.get_meta("speed")
			var size: Vector2 = pm.get_meta("size")
			pm.scale_min = size.x * big
			pm.scale_max = size.y * big
			# тормозит до трети скорости: путь за жизнь равен двум третям от скорости на время
			var v := (_far - 0.45) / (life * 0.68)
			pm.initial_velocity_min = v * speed.x
			pm.initial_velocity_max = v * speed.y
			pm.damping_min = v * 0.60 / life
			pm.damping_max = v * 0.68 / life
			pm.spread = _deg * (0.94 if p == _rush else 0.86)

	func reach(k: IceBreath.Cone) -> void:
		_rays = k.rays
		if not is_equal_approx(_far, k.far) or not is_equal_approx(_deg, k.deg) or not _on: _far = k.far; _deg = k.deg; _fit()
		if _on: return
		_on = true
		_t = 0.0
		_suck.emitting = false
		for p: GPUParticles3D in [_puffs, _low, _snow, _rush]: p.emitting = true
		for i in 2: (get_child(i) as Node3D).visible = true
		Fx.glow(global_position + who.facing() * 0.3, c.lerp(Color.WHITE, 0.5), 1.6, 0.16, 2.4)
		Fx.add_shake(0.08)

	func _place() -> void:
		position = see.to_local(_head.global_transform * _mouth) if _head.is_inside_tree() else Vector3(0, 1.55, 0.2)
		position.x *= 0.5

	func _process(dt: float) -> void:
		if _over: return
		_t += dt
		_place()
		_suck.position = Vector3(0, 0, 0.12)
		if not _on: _flare.scale = Vector3.ONE * 0.7; _shine(0.9 * minf(1.0, _t / Balance.BREATH_WINDUP)); return
		var beat := 0.94 + 0.06 * sin(_t * 41.0)
		for m in _sheets:
			m.set_shader_parameter("rays", _rays)
			m.set_shader_parameter("deg", _deg)
			m.set_shader_parameter("high", global_position.y)
			m.set_shader_parameter("open", minf(1.0, _t / 0.20))
		_flare.scale = Vector3.ONE * 0.8 * beat
		_shine(0.7 * beat)
		var mid := _rays[_rays.size() / 2]
		for i in 2:
			_lights[i].position = Vector3(0, -0.1, mid * [0.25, 0.75][i])
			_lights[i].light_energy = [1.6, 2.6][i] * beat * minf(1.0, _t / 0.2)
		_ground()

	func _shine(k: float) -> void: (_flare.material_override as ShaderMaterial).set_shader_parameter("energy", k)

	## Иней под струёй: рисунок лежит на камне, а едет только край. Маг повернулся, и прежний кусок остаётся таять.
	func _ground() -> void:
		var dir := who.facing()
		if _rime and _rime_dir.angle_to(dir) > 0.30: _leave()
		var long := 0.0
		for r in _rays: long += r / _rays.size()
		long = minf(long * 1.05, _t * 9.0)
		if long < 0.6: return
		var half := Vector2(tan(deg_to_rad(_deg)) * long * 0.98 + 0.25, long * 0.5 + 0.2)
		if _rime == null:
			_rime_dir = dir
			_rime = IceGroundFx.rime(half, c, {shape = 1.0, near_k = 0.30, solid = 0.55, rim = 0.5, energy = 0.8, pad = 0.3, fade = 0.90})
			Fx._add(_rime, Vector3.ZERO)
			_rime.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		var from := Field.flat(who.get_global_transform_interpolated().origin)
		_rime.global_transform = Transform3D(Basis.looking_at(dir) * Basis.from_scale(Vector3(half.x, 1, half.y)), from + dir * (0.7 + long * 0.5) + Vector3.UP * (IceGroundFx.LOW + 0.002))
		(_rime.material_override as ShaderMaterial).set_shader_parameter("half", half)

	func _leave() -> void:
		if _rime == null: return
		var was := _rime
		_rime = null
		was.position.y -= 0.003
		var tw := was.create_tween()
		tw.tween_interval(0.25)
		tw.tween_method(IceGroundFx._to(was.material_override as ShaderMaterial, "fade"), 0.90, 0.0, 1.1)
		tw.tween_callback(was.queue_free)

	## Выдохся: раструб пустеет ото рта к концу, клубы долетают сами.
	func end() -> void:
		if _over: return
		_over = true
		for p: GPUParticles3D in [_puffs, _low, _snow, _rush, _suck]: p.emitting = false
		_head.queue_free()
		_leave()
		var out := func(k: float) -> void:
			for m in _sheets: m.set_shader_parameter("gone", k * 1.2); m.set_shader_parameter("fade", 1.0 - k * k)
			_shine(0.9 * (1.0 - k))
			for l in _lights: l.light_energy = 2.0 * (1.0 - k)
		var tw := create_tween()
		tw.tween_method(out, 0.0, 1.0, 0.24)
		tw.tween_callback(func() -> void: for i in 2: (get_child(i) as Node3D).hide())
		tw.tween_interval(0.9)
		tw.tween_callback(queue_free)
