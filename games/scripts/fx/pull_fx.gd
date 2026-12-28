class_name PullFx
## Рывок на себя: дуги, струи и пыль сбегаются со всего конуса к магу. Только рисует.

static func yank(who: Mage) -> void:
	var with := who.gale(true)
	var c := WindFx.tint(who, with)
	var dir := who.facing()
	var at := who.global_position + Vector3.UP * 1.05
	var far := Balance.PULL_RANGE
	var wide := tan(deg_to_rad(Balance.PULL_ANGLE))
	# дуги идут от дальнего края и сжимаются к ладоням: сразу видно, что тянет сюда
	for i in 5:
		var m := WindFx.arc(c, 4.6 - 0.5 * i)
		var mt := m.material_override as ShaderMaterial
		var from := far - 1.15 * i
		m.basis = Basis.looking_at(-dir) * Basis(Vector3.BACK, [0.05, -0.08, 0.10, -0.04, 0.07][i])
		var time := 0.13 + 0.028 * (from - 0.8)
		var go := func(k: float) -> void:
			var d := lerpf(from, 0.75, k)
			m.position = at + dir * d + Vector3.UP * [0.0, 0.35, -0.35, 0.2, -0.2][i] * (1.0 - k)
			m.scale = Vector3(maxf(0.30, d * wide * 0.92), 1.0, maxf(0.5, d * 0.36))
			mt.set_shader_parameter("fade", smoothstep(-0.12, 0.10, k) * (1.0 - smoothstep(0.82, 1.0, k)))
		Fx._add(m, at + dir * from)
		go.call(0.0)
		var tw := m.create_tween()
		tw.tween_interval(0.022 * i)
		tw.tween_method(go, 0.0, 1.0, time).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_SINE)
		tw.tween_callback(m.queue_free)
	for s: float in [-0.62, 0.0, 0.62]:
		var way := dir.rotated(Vector3.UP, deg_to_rad(Balance.PULL_ANGLE) * s)
		strand(at + way * far * 0.96, at + way * 0.5, c, 0.26, 0.24)
	_haul(at, dir, Fx.quad(Vector2(0.05, 0.62)), Fx.spark_mat(c, 3.4), 46, Vector2(0.6, 1.3), true)
	_haul(at - Vector3.UP * 0.75, dir, Fx.quad(Vector2.ONE), IceFx.mist_mat(Color(0.74, 0.80, 0.82), 0.22), 30, Vector2(0.45, 1.0))
	if with > 0:
		_haul(at, dir, Fx.quad(Vector2.ONE), Fx.fire_mat(1.7, 0.2), 62, Vector2(0.40, 0.95))
		_haul(at, dir, Fx.quad(Vector2(0.045, 0.30)), Fx.spark_mat(Fx.FIRE, 5.0), 24, Vector2(0.6, 1.2), true)
	elif with < 0:
		_haul(at, dir, Fx.quad(Vector2.ONE), BreathFx.puff_mat(c, 1.0, 0.5), 34, Vector2(0.45, 0.95))
		_haul(at, dir, IceFx.splinter(), IceFx.ice_shared(c, 1.8), 44, Vector2(0.10, 0.26), true)
	Fx.light(at + dir * 1.6, c, 4.0, 6.0, 0.35)
	Fx.add_shake(0.16)

## Частицы лежат по всему конусу и разом бросаются к магу: чем дальше, тем быстрее, доходят вместе.
static func _haul(at: Vector3, dir: Vector3, mesh: Mesh, m: Material, n: int, size: Vector2, points := false) -> void:
	var life := 0.36
	for i in 3:
		var d: float = [5.4, 3.7, 2.1][i]
		var pm := ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.emission_box_extents = Vector3(d * tan(deg_to_rad(Balance.PULL_ANGLE)) * 0.86, 0.38 if points else 0.22, 0.85)
		pm.emission_shape_offset = Vector3(0, 0, -d)
		pm.radial_velocity_min = -d / life * 1.05
		pm.radial_velocity_max = -d / life * 0.80
		pm.velocity_pivot = Vector3.ZERO
		pm.gravity = Vector3.ZERO
		pm.scale_min = size.x
		pm.scale_max = size.y
		pm.particle_flag_align_y = points
		if not points: pm.angle_min = -180.0; pm.angle_max = 180.0
		pm.scale_curve = Fx.shared("cv_haul", func() -> CurveTexture: return Fx.curve([Vector2(0, 0.2), Vector2(0.25, 1), Vector2(1, 0.25)])) as CurveTexture
		var p := Fx.particles(maxi(3, int(n * [0.45, 0.33, 0.22][i])), life, mesh, m, pm)
		p.one_shot = true
		p.explosiveness = 0.86
		p.basis = Basis.looking_at(dir)
		Fx._add(p, at)
		p.emitting = true
		Fx._die(p, life + 0.2)

## Витая струя от одной точки к другой: тает с дальнего конца, будто её втянули.
static func strand(from: Vector3, to: Vector3, c: Color, wide: float, time: float) -> void:
	var far := from.distance_to(to)
	if far < 0.3: return
	var m := WindFx.wisps({color = c, far = far, wide = wide, thin = 0.022, turns = 0.20, spin = 2.2, energy = 1.6, gone = -0.3})
	m.basis = Basis.looking_at((to - from).normalized())
	Fx._add(m, from)
	var tw := m.create_tween()
	tw.tween_method(func(k: float) -> void: (m.material_override as ShaderMaterial).set_shader_parameter("gone", k), -0.3, 1.0, time).set_ease(Tween.EASE_IN)
	tw.tween_callback(m.queue_free)

## Кого подхватило: струи обвивают его и волокут, из-под ног летит пыль.
static func grab(who: Mage, m: Fighter) -> void:
	var with := who.gale(true)
	var c := WindFx.tint(who, with)
	var way := Field.flat(who.global_position - m.global_position)
	way = way.normalized() if way.length() > 0.1 else -who.facing()
	strand(m.chest(), who.chest() + who.facing() * 0.4, c, 0.5, 0.30)
	WindFx.shed(m.chest(), way, who, with, 9)
	Fx.sparks(m.chest(), way, c, 14, 11.0, 26.0, 1.1, 0.3, 0.0)
	Fx.hit_stop(0.04)
	var id := m.get_instance_id()
	for i in 4:
		m.get_tree().create_timer(0.05 * i, false).timeout.connect(func() -> void:
			var b := instance_from_id(id) as Fighter
			if b and Fx.world: Fx.dust(b.global_position + Vector3.UP * 0.08, -way + Vector3.UP * 0.4, 4, 3.0, 0.9, 0.5))
