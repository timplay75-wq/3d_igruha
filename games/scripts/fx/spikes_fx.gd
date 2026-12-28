class_name SpikesFx
## Ледяные клыки: метка из инея, взрыв шипов, развал. Только рисует.

const SH_MARK := preload("res://assets/shaders/spike_mark.gdshader")

## Венец клыков радиусом 1.7 м: в середине самый высокий, вокруг кольцо, наклонённое наружу, по краю мелочь.
static func _crown(i: int) -> ArrayMesh:
	return Fx.shared("spikes%d" % i, func() -> ArrayMesh:
		var d := IceGroundFx.Druse.new()
		var g := d.rng
		g.seed = 17 + i
		d.crystal(Vector3(g.randf_range(-0.1, 0.1), 0, g.randf_range(-0.1, 0.1)), 2.35, 0.36, Vector3(g.randf_range(-0.12, 0.12), 0, g.randf_range(-0.12, 0.12)), 0.0, true)
		for q: Array in [[4, 0.46, 1.25, 0.24, 0.22, 0.15], [7, 0.98, 1.62, 0.26, 0.48, 0.45], [9, 1.36, 0.95, 0.17, 0.62, 0.8], [13, 1.55, 0.42, 0.09, 0.75, 1.0]]:   # сколько, где, высота, толщина, наклон, насколько позже
			for k: int in q[0]:
				var a: float = TAU * (k + g.randf_range(-0.28, 0.28)) / q[0] + q[1] * 3.0
				var out := Vector3(cos(a), 0, sin(a))
				var h: float = q[2] * g.randf_range(0.78, 1.16)
				d.crystal(out * (float(q[1]) * g.randf_range(0.90, 1.06)), h, float(q[3]) * g.randf_range(0.85, 1.15), out * h * float(q[4]) + Vector3(g.randf_range(-0.08, 0.08), 0, g.randf_range(-0.08, 0.08)), q[5], h > 0.8)
		return d.mesh()) as ArrayMesh

static func show(s: IceSpikes) -> void:
	var c := IceFx.of(s.source)
	var k := s.radius / 1.7
	var at := s.global_position
	var solid := Place.now == null or not Place.now.chasm(at) and Place.now.over(at) <= 0.0
	var crust := IceGroundFx.rime(Vector2.ONE * (s.radius + 0.35), c, {grow = 0.0, solid = 0.85, energy = 1.6})
	crust.position.y = IceGroundFx.LOW
	crust.visible = solid
	s.add_child(crust)
	var cm := crust.material_override as ShaderMaterial
	var mark := IceGroundFx._node(IceGroundFx._plane(), Fx.mat(SH_MARK, {color = c, radius = s.radius}))
	mark.scale = Vector3(s.radius * 1.12, 1.0, s.radius * 1.12)
	mark.position.y = IceGroundFx.LOW + 0.03
	s.add_child(mark)
	var mm := mark.material_override as ShaderMaterial
	var ice := Fx.mat(IceGroundFx.SH_WALL, {color = c, deep = IceFx.DEEP.lerp(c, 0.10), high = 1.9, grow = 0.0, wave = 0.55, over = 0.95})
	var body := IceGroundFx._node(_crown(randi() % 3), ice, true)
	body.scale = Vector3.ONE * k
	body.rotation.y = randf() * TAU
	body.extra_cull_margin = 3.0
	body.visible = false
	s.add_child(body)
	var l := OmniLight3D.new()
	l.light_color = c
	l.light_energy = 0.0
	l.omni_range = 4.5 * k
	l.position.y = 0.6
	s.add_child(l)
	var frost := _creep(s, c)
	Sfx.play("ice_spikes_mark", at + Vector3.UP * 0.3)
	var grown := [0.0, 0.0]                # сколько шипы уже растут, вспышка
	var tick := Fx.Ticker.new()
	tick.each = func(dt: float) -> void:
		if not s.up:
			var f := clampf(s.age / Balance.SPIKES_DELAY, 0.0, 1.0)
			cm.set_shader_parameter("grow", 0.25 + 0.75 * smoothstep(0.0, 0.8, f))
			mm.set_shader_parameter("t", f)
			l.light_energy = 1.8 * f
			return
		grown[0] += dt
		grown[1] = maxf(0.0, grown[1] - dt * 4.0)
		ice.set_shader_parameter("grow", minf(1.0, grown[0] / 0.13))
		ice.set_shader_parameter("flash", grown[1])
		# перед концом тускнеют и трещат: видно, что сейчас осыплются
		ice.set_shader_parameter("cracks", smoothstep(0.7, 0.0, s.left) * 0.9)
		l.light_energy = 1.4 + 6.0 * grown[1]
		ice.set_shader_parameter("peek", _inside(s) if grown[0] > 0.3 else Vector4.ZERO)
	tick.each.call(0.0)
	s.add_child(tick)
	s.erupted.connect(func() -> void:
		frost.emitting = false
		body.visible = solid
		grown[1] = 0.65
		mark.create_tween().tween_method(IceGroundFx._to(mm, "fade"), 1.0, 0.0, 0.22)
		IceFx.shards(at + Vector3.UP * 0.5, Vector3.UP, c, 34, 9.5, 42.0, 0.34, 0.85)
		for i in 5:
			var p := at + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 5.0) * s.radius * 0.8
			IceFx.shards(p + Vector3.UP * 0.2, (p - at).normalized() * 0.7 + Vector3.UP, c, 7, 6.5, 35.0, 0.2, 0.55)
			IceFx.mist(p + Vector3.UP * 0.25, 0.7, 4, 0.9, c, 0.20)
		Fx.glow(at + Vector3.UP * 0.7, c, 3.2 * k, 0.14, 1.1)
		Fx.ring(at, s.radius * 1.5, c, 0.3, 2.2)
		Fx.add_shake(0.32)
		Sfx.play("ice_spikes", at + Vector3.UP * 0.6))
	s.bitten.connect(func(m: Fighter, held: bool) -> void:
		if held: return
		_toss(m)
		IceFx.shards(m.chest(), Vector3.UP, c, 16, 7.0, 55.0, 0.28, 0.6)
		Fx.glow(m.chest(), c.lerp(Color.WHITE, 0.4), 1.7, 0.14, 2.8)
		Fx.hit_stop(0.05))
	s.ended.connect(func(cracked: bool) -> void:
		tick.queue_free()
		ice.set_shader_parameter("grow", 1.0)
		ice.set_shader_parameter("blow", Vector3(0, 2.2 if cracked else 0.2, 0))
		var tw := s.create_tween().set_parallel()
		tw.tween_method(IceGroundFx._to(ice, "burst"), 0.0, 0.95, 0.95)
		tw.tween_method(IceGroundFx._to(cm, "fade"), 1.0, 0.0, 1.2)
		tw.tween_property(l, "light_energy", 0.0, 0.4)
		if not solid: return
		IceFx.shards(at + Vector3.UP * 0.8, Vector3.UP, c, 26 if cracked else 14, 7.0 if cracked else 3.5, 75.0, 0.28, 0.8)
		IceFx.mist(at + Vector3.UP * 0.3, s.radius * 0.7, 9, 1.0, c, 0.18)
		Sfx.play("ice_smash" if cracked else "ice_fall", at + Vector3.UP * 0.5, 0.0, 1.0 if cracked else 0.85))

## Кто застрял среди клыков: просвечивает сквозь них, как за ледяной стеной.
static func _inside(s: IceSpikes) -> Vector4:
	for m in Combat.fighters(s):
		var p := m.global_position
		if m.alive() and Field.flat(p - s.global_position).length() < s.radius: return Vector4(p.x, p.y + 1.0, p.z, 0.9)
	return Vector4.ZERO

## Пока метка растёт, из неё вверх тянет холодом: круг видно и сквозь дым.
static func _creep(s: IceSpikes, c: Color) -> GPUParticles3D:
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_axis = Vector3.UP
	pm.emission_ring_radius = s.radius
	pm.emission_ring_inner_radius = s.radius * 0.3
	pm.emission_ring_height = 0.05
	pm.direction = Vector3.UP
	pm.spread = 12.0
	pm.initial_velocity_min = 0.8
	pm.initial_velocity_max = 2.4
	pm.gravity = Vector3.ZERO
	pm.scale_min = 0.35
	pm.scale_max = 0.8
	pm.particle_flag_align_y = true
	var p := Fx.particles(26, 0.4, Fx.quad(Vector2(0.045, 0.42)), Fx.spark_mat(c.lerp(Color.WHITE, 0.3), 2.4), pm)
	p.position.y = 0.1
	s.add_child(p)
	return p

## Подбросило: тело взлетает и падает, в правилах он всё это время оглушён на месте.
static func _toss(m: Fighter) -> void:
	var v := m.visual()
	if v == null: return
	var tw := v.create_tween()
	tw.tween_property(v, "position:y", 0.95, 0.15).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(v, "position:y", 0.0, 0.19).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(func() -> void: Fx.dust(m.global_position + Vector3.UP * 0.1, Vector3.UP, 7, 2.5, 0.8, 0.5))
