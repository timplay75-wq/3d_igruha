class_name IceShotsFx
## Лёд, снаряды: сосулька, луч, оковы, град, раскол. Только рисует и звучит, на бой не влияет.

const OFF := GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
const WHITE := Color(0.86, 0.96, 1.0)
const SH_FLOW := preload("res://assets/shaders/ice_flow.gdshader")
const SH_RAY := preload("res://assets/shaders/ice_ray.gdshader")

static func _mesh(m: Mesh, mt: Material) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = m
	n.material_override = mt
	n.cast_shadow = OFF
	return n

## Рука, которой маг колдует сейчас: 0 левая, 1 правая.
static func _lead(v: MageVisual) -> int: return 0 if v._hand > 0.0 else 1
## Рука выбрасывается вперёд, как после мана-снаряда. Звать до spell_cast: потом ведущей станет другая.
static func fling(m: Mage) -> void:
	var v := m.visual()
	if v: v._thrust[_lead(v)] = 1.0

# ================================================================ сосулька
## Острая гранёная сосулька длиной 1 вдоль -Z: остриё впереди, сзади венчик коротких.
static func spike(kind := 0) -> ArrayMesh:
	return Fx.shared("ice_spike%d" % (kind % 3), func() -> ArrayMesh:
		var rng := RandomNumberGenerator.new()
		rng.seed = 7 + kind % 3
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		# way: поворот отростка; rows: насколько далеко от хвоста и какой толщины
		var horn := func(way: Transform3D, n: int, rows: Array, tip: Vector3) -> void:
			var last: Array[Vector3] = []
			for q: Vector2 in rows:
				var now: Array[Vector3] = []
				for i in n:
					var a := TAU * i / n + rng.randf_range(-0.18, 0.18)
					now.append(way * Vector3(cos(a) * q.y * rng.randf_range(0.8, 1.2), sin(a) * q.y * rng.randf_range(0.8, 1.2), -q.x + rng.randf_range(-0.02, 0.02)))
				for i in n:
					if last.is_empty(): break
					var j := (i + 1) % n
					for v: Vector3 in [last[i], now[j], now[i], last[i], last[j], now[j]]: st.add_vertex(v)
				if last.is_empty(): for i in n: for v: Vector3 in [now[i], now[(i + 1) % n], way * Vector3(0, 0, -rows[0].x + 0.05)]: st.add_vertex(v)
				last = now
			for i in n: for v: Vector3 in [last[i], last[(i + 1) % n], way * tip]: st.add_vertex(v)
		var back := Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.5))
		horn.call(back, 6, [Vector2(0.0, 0.045), Vector2(0.16, 0.115), Vector2(0.55, 0.070)], Vector3(rng.randf_range(-0.02, 0.02), rng.randf_range(-0.02, 0.02), -1.0))
		for i in 4:
			var a := TAU * i / 4.0 + 0.4 + rng.randf_range(-0.3, 0.3)
			var out := Vector3(cos(a), sin(a), 0)
			horn.call(back * Transform3D(Basis(out.cross(Vector3.FORWARD).normalized(), -rng.randf_range(0.35, 0.6)), out * 0.05 + Vector3(0, 0, -0.06)), 4, [Vector2(0.0, 0.05), Vector2(0.10, 0.045)], Vector3(0, 0, -rng.randf_range(0.28, 0.42)))
		st.generate_normals()
		return st.commit()) as ArrayMesh

static func icicle(p: Projectile) -> void:
	var way := p.vel.normalized()
	var root := Node3D.new()
	root.basis = Basis.looking_at(way)
	p.add_child(root)
	var body := _mesh(spike(randi() % 3), null)
	body.scale = Vector3(1.35, 1.35, 1.25)
	body.position.z = 0.1
	root.add_child(body)
	body.create_tween().set_loops().tween_property(body, "rotation:z", TAU, 0.7).as_relative()
	var tail := _mesh(Fx.shared("icicle_tail", func() -> PlaneMesh: var q := PlaneMesh.new(); q.size = Vector2(0.42, 1.7); q.center_offset = Vector3(0, 0, 1.0); return q), null)
	root.add_child(tail)
	var g := _mesh(Fx.quad(Vector2.ONE * 1.1), null)
	root.add_child(g)
	var l := OmniLight3D.new()
	l.light_energy = 1.5
	l.omni_range = 3.6
	root.add_child(l)
	var paint := func(c: Color) -> void:
		body.material_override = IceFx.ice_shared(c, 1.9)
		tail.material_override = Fx.shared("ictail%s" % c.to_html(), func() -> ShaderMaterial: return Fx.mat(Fx.SH_BOLT, {color = c, energy = 1.5}))
		g.material_override = Fx.shared("icglow%s" % c.to_html(), func() -> ShaderMaterial: return Fx.mat(Fx.SH_GLOW, {color = c, energy = 0.7}))
		l.light_color = c
	paint.call(IceFx.of(p.source))
	var snow := _snow(IceFx.of(p.source), 22, 0.42, 0.06, 0.8)
	p.add_child(snow)
	p.turned.connect(func() -> void: Fx._turned(p); paint.call(IceFx.of(p.source)))
	p.burst.connect(func(at: Vector3, normal: Vector3, target: Fighter) -> void:
		_leave(snow, 0.6)
		icicle_broke(p, at, normal, target != null)
		if p.burnt or p.eaten: Sfx.play("ice_hiss", at, -4.0, 1.3)
		else: Sfx.play("icicle_hit", at))

static func icicle_broke(p: Projectile, at: Vector3, normal: Vector3, struck: bool) -> void:
	var c := IceFx.of(p.source)
	if p.burnt or p.eaten: IceFx.mist(at, 0.6, 8, 0.8, WHITE, 0.26); return
	IceFx.shards(at, normal, c, 14 if struck else 10, 7.5, 62.0, 0.34, 0.55)
	IceFx.mist(at, 0.45, 5, 0.6, c, 0.18)
	Fx.glow(at, c.lerp(Color.WHITE, 0.4), 1.5 if struck else 1.1, 0.15, 2.6)
	Fx.light(at, c, 2.6, 4.0, 0.2)

## Снежная пыль, которая сыплется следом. r: насколько широко.
static func _snow(c: Color, n: int, life: float, r: float, size: float) -> GPUParticles3D:
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.DOWN
	pm.spread = 180.0
	pm.initial_velocity_min = 0.1
	pm.initial_velocity_max = 0.9
	pm.gravity = Vector3(0, -1.6, 0)
	pm.scale_min = size * 0.35
	pm.scale_max = size
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = r
	pm.scale_curve = Fx.shared("cv_spark", func() -> CurveTexture: return Fx.curve([Vector2(0, 1), Vector2(0.6, 0.7), Vector2(1, 0)])) as CurveTexture
	var p := Fx.particles(n, life, Fx.quad(Vector2(0.13, 0.13)), Fx.shared("snow%s" % c.to_html(), func() -> ShaderMaterial: return Fx.mat(Fx.SH_GLOW, {color = c.lerp(Color.WHITE, 0.45), energy = 3.0, power = 2.6})), pm)
	p.visibility_aabb = AABB(Vector3(-30, -3, -30), Vector3(60, 9, 60))
	return p

## Снаряда уже нет, а его след дотаивает в мире.
static func _leave(q: GPUParticles3D, time: float) -> void:
	var was := q.global_position
	q.get_parent().remove_child(q)
	Fx._add(q, was)
	q.emitting = false
	Fx._die(q, time)

## Сосулька, которая вырастает в руке перед броском.
static func held_spike(m: Mage) -> Node3D:
	var v := m.visual()
	if v == null: return null
	var n := _mesh(spike(randi() % 3), IceFx.ice_shared(IceFx.of(m), 1.9))
	n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	n.scale = Vector3.ONE * 0.01
	v.add_child(n)
	return n

static func hold_spike(n: Node3D, m: Mage, k: float) -> void:
	if n == null: return
	var v := m.visual()
	n.position = v.hand_glow[_lead(v)].position + Vector3(0, 0.02, 0.16)
	n.basis = Basis.looking_at(Vector3(0, 0.06, 1)) * Basis.from_scale(Vector3.ONE * lerpf(0.25, 1.0, clampf(k, 0.0, 1.0)))

# ================================================================ ледяной луч
## Кристаллы, летящие вдоль луча: форма одна, место и поворот каждого считает шейдер.
static func _flow_mesh() -> ArrayMesh:
	return Fx.shared("ice_flow", func() -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 24:
			var mid: Array[Vector3] = []
			for q in 5: mid.append(Vector3(cos(TAU * q / 5.0) * 0.115, sin(TAU * q / 5.0) * 0.115, -0.08))
			for q in 5:
				var a := mid[q]
				var b := mid[(q + 1) % 5]
				for v: Vector3 in [a, b, Vector3(0, 0, 0.42), b, a, Vector3(0, 0, -0.26)]:
					st.set_uv2(Vector2(i, 0))
					st.add_vertex(v)
		var m := st.commit()
		m.custom_aabb = AABB(Vector3(-1, -1, -0.5), Vector3(2, 2, 12))
		return m) as ArrayMesh

static func _ray_mesh() -> PlaneMesh:
	return Fx.shared("ice_ray", func() -> PlaneMesh:
		var q := PlaneMesh.new()
		q.size = Vector2(0.95, 1.0)
		q.center_offset = Vector3(0, 0, 0.5)
		q.subdivide_depth = 6
		q.custom_aabb = AABB(Vector3(-1, -1, -0.5), Vector3(2, 2, 12))
		return q) as PlaneMesh

## Луч. Живёт при маге, пока тот держит клавишу. Докуда достал и во что упёрся, говорит скилл.
class Beam extends Node3D:
	var who: Mage
	var see: MageVisual
	var c := Fx.ICE
	var _far := 0.4                   ## докуда нарисован сейчас
	var _want := 0.4
	var _body: Fighter
	var _normal := Vector3.ZERO
	var _core: MeshInstance3D
	var _ray: MeshInstance3D
	var _rime: GPUParticles3D         ## иней сыплется вдоль луча
	var _chips: GPUParticles3D        ## крошка там, где луч упёрся
	var _cold: GPUParticles3D         ## пар с ладоней
	var _lights: Array[OmniLight3D] = []
	var _flare: MeshInstance3D
	var _sprout := 0.0
	var _over := false
	var _thick := 0.0

	static func start(m: Mage) -> Beam:
		var b := Beam.new()
		b.who = m
		b.see = m.visual()
		if b.see == null: return null
		b.c = IceFx.of(m)
		b.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		b._build()
		b.see.add_child(b)
		b._place()
		Fx.glow(b.global_position, b.c, 1.6, 0.16, 2.6)
		Fx.add_shake(0.10)
		return b

	func _build() -> void:
		_core = IceShotsFx._mesh(IceShotsFx._flow_mesh(), Fx.mat(SH_FLOW, {color = c, far = _far}))
		add_child(_core)
		_ray = IceShotsFx._mesh(IceShotsFx._ray_mesh(), Fx.mat(SH_RAY, {color = c, far = _far}))
		add_child(_ray)
		_flare = IceShotsFx._mesh(Fx.quad(Vector2.ONE), Fx.mat(Fx.SH_GLOW, {color = c, energy = 0.9}))
		add_child(_flare)
		var pm := ParticleProcessMaterial.new()
		pm.direction = Vector3(0, -0.4, 1)
		pm.spread = 60.0
		pm.initial_velocity_min = 0.3
		pm.initial_velocity_max = 1.8
		pm.gravity = Vector3(0, -2.2, 0)
		pm.scale_min = 0.25
		pm.scale_max = 0.8
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.emission_box_extents = Vector3(0.10, 0.10, 1.0)
		pm.scale_curve = Fx.shared("cv_spark", func() -> CurveTexture: return Fx.curve([Vector2(0, 1), Vector2(0.6, 0.7), Vector2(1, 0)])) as CurveTexture
		_rime = Fx.particles(60, 0.55, Fx.quad(Vector2(0.12, 0.12)), Fx.shared("snow%s" % c.to_html(), func() -> ShaderMaterial: return Fx.mat(Fx.SH_GLOW, {color = c.lerp(Color.WHITE, 0.45), energy = 3.0, power = 2.6})), pm)
		add_child(_rime)
		var cm := ParticleProcessMaterial.new()
		cm.direction = Vector3(0, 0.35, -1)
		cm.spread = 55.0
		cm.initial_velocity_min = 2.0
		cm.initial_velocity_max = 6.5
		cm.gravity = Vector3(0, -13.0, 0)
		cm.scale_min = 0.08
		cm.scale_max = 0.26
		cm.particle_flag_align_y = true
		cm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		cm.emission_sphere_radius = 0.12
		_chips = Fx.particles(26, 0.42, IceFx.splinter(), IceFx.ice_shared(c, 1.6), cm)
		_chips.emitting = false
		add_child(_chips)
		var fm := ParticleProcessMaterial.new()
		fm.direction = Vector3(0, -1, 0.2)
		fm.spread = 45.0
		fm.initial_velocity_min = 0.2
		fm.initial_velocity_max = 0.9
		fm.gravity = Vector3(0, -1.1, 0)
		fm.angle_min = -180.0
		fm.angle_max = 180.0
		fm.scale_min = 0.25
		fm.scale_max = 0.6
		fm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		fm.emission_sphere_radius = 0.12
		fm.scale_curve = Fx.shared("cv_dust", func() -> CurveTexture: return Fx.curve([Vector2(0, 0.35), Vector2(1, 1)])) as CurveTexture
		_cold = Fx.particles(14, 0.75, Fx.quad(Vector2.ONE), IceFx.mist_mat(c, 0.30), fm)
		add_child(_cold)
		for i in 2:
			var l := OmniLight3D.new()
			l.light_color = c
			l.light_energy = 0.0
			l.omni_range = 4.5
			add_child(l)
			_lights.append(l)

	func reach(far: float, body: Fighter, normal: Vector3) -> void:
		_want = far
		_body = body
		_normal = normal

	## Начало луча между ладонями, направление всегда вперёд от мага.
	func _place() -> void:
		var l := see.tilt.transform * see.pose.left.hand
		var r := see.tilt.transform * see.pose.right.hand
		position = Vector3(0, (l.y + r.y) * 0.5 + 0.02, maxf(l.z, r.z) + 0.10)

	func _process(dt: float) -> void:
		if _over: return
		_place()
		var want := maxf(0.2, _want - position.z)
		_far = minf(want, _far + 70.0 * dt)
		var there := _far >= want - 0.05
		var met := there and (_body != null or _normal != Vector3.ZERO)
		_thick = move_toward(_thick, 1.0, dt * 9.0)
		_span(met)
		_chips.emitting = met
		if not met: return
		_sprout -= dt
		if _sprout > 0.0: return
		_sprout = randf_range(0.05, 0.09)
		_grow()

	func _span(met: bool) -> void:
		var beat := 0.93 + 0.07 * sin(Time.get_ticks_msec() * 0.037)
		for m: MeshInstance3D in [_core, _ray]: (m.material_override as ShaderMaterial).set_shader_parameter("far", _far)
		(_core.material_override as ShaderMaterial).set_shader_parameter("thick", _thick * beat)
		(_ray.material_override as ShaderMaterial).set_shader_parameter("open", 0.0 if met else 1.0)
		(_ray.material_override as ShaderMaterial).set_shader_parameter("energy", 1.25 * _thick * beat)
		_flare.position.z = _far if met else 0.0
		_flare.scale = Vector3.ONE * (1.5 if met else 0.8) * beat
		_chips.position.z = _far - 0.05
		_rime.position.z = _far * 0.5
		(_rime.process_material as ParticleProcessMaterial).emission_box_extents.z = _far * 0.5
		_rime.amount_ratio = clampf(_far / 9.0, 0.2, 1.0)
		for i in 2:
			_lights[i].position.z = [_far * 0.25, _far * 0.9][i]
			_lights[i].light_energy = [1.4, 2.2][i] * _thick * beat

	## Там, где луч упёрся, нарастают кристаллы: на камне держатся дольше, на бойце едут вместе с ним.
	func _grow() -> void:
		var at := to_global(Vector3(randf_range(-0.1, 0.1), randf_range(-0.12, 0.12), _far))
		var back := -global_basis.z.normalized()
		var side := (Vector3(randf_range(-1, 1), randf_range(-0.6, 1), randf_range(-1, 1)) + back * 0.9 + _normal).normalized()
		if _normal != Vector3.ZERO and side.dot(_normal) < 0.15: side = (side + _normal).normalized()
		var k := IceShotsFx._mesh(IceFx.crystal(randi() % 6), IceFx.ice_shared(c, 1.5))
		var size := randf_range(0.22, 0.42) * (0.8 if _body else 1.25)
		var home: Node3D = _body.visual() if _body else Fx.world
		if home == null: return
		k.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		home.add_child(k)
		k.global_position = at - side * 0.08
		var way := Basis(Quaternion(Vector3.UP, side)) * Basis(Vector3.UP, randf() * TAU)
		k.global_basis = way * Basis.from_scale(Vector3.ONE * 0.02)
		var full := k.basis.orthonormalized() * Basis.from_scale(Vector3(size * 0.8, size, size * 0.8))
		var tw := k.create_tween()
		tw.tween_property(k, "basis", full, 0.09).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		tw.tween_interval(randf_range(0.25, 0.45) if _body else randf_range(0.7, 1.2))
		tw.tween_property(k, "basis", full.scaled_local(Vector3(0.05, 0.05, 0.05)), 0.16).set_ease(Tween.EASE_IN)
		tw.tween_callback(k.queue_free)

	## Клавишу отпустили: луч тоньшает и осыпается.
	func end() -> void:
		if _over: return
		_over = true
		for p: GPUParticles3D in [_rime, _chips, _cold]: p.emitting = false
		for i in 3: IceFx.shards(to_global(Vector3(0, 0, _far * (0.2 + 0.3 * i))), Vector3.DOWN, c, 4, 2.2, 90.0, 0.24, 0.45)
		var thin := func(k: float) -> void:
			(_core.material_override as ShaderMaterial).set_shader_parameter("thick", k)
			(_ray.material_override as ShaderMaterial).set_shader_parameter("energy", 1.25 * k)
			_flare.scale = Vector3.ONE * k
			for l in _lights: l.light_energy = 1.6 * k
		var tw := create_tween()
		tw.tween_method(thin, 1.0, 0.0, 0.14)
		tw.tween_callback(func() -> void: for m: Node3D in [_core, _ray, _flare]: m.hide())
		tw.tween_interval(0.8)
		tw.tween_callback(queue_free)
