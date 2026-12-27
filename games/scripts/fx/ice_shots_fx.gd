class_name IceShotsFx
## Лёд, снаряды: сосулька, луч, оковы, град, раскол. Только рисует и звучит, на бой не влияет.

const OFF := GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
const WHITE := Color(0.86, 0.96, 1.0)
const SH_FLOW := preload("res://assets/shaders/ice_flow.gdshader")
const SH_RAY := preload("res://assets/shaders/ice_ray.gdshader")
const SH_MARK := preload("res://assets/shaders/hail_mark.gdshader")
const SH_SHADE := preload("res://assets/shaders/hail_shadow.gdshader")
const SH_QUAKE := preload("res://assets/shaders/ice_quake.gdshader")

static func _mesh(m: Mesh, mt: Material) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = m
	n.material_override = mt
	n.cast_shadow = OFF
	return n

## Рука, которой маг колдует сейчас: 0 левая, 1 правая.
static func _lead(v: MageVisual) -> int: return 0 if v._hand > 0.0 else 1
## Рука выбрасывается вперёд, как после мана-снаряда, а если both, то обе. Звать до spell_cast: потом ведущей станет другая.
static func fling(m: Mage, both := false) -> void:
	var v := m.visual()
	if v == null: return
	if both: v._throw = 1.0
	else: v._thrust[_lead(v)] = 1.0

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

## lamp: светит ли сама. Когда их летит сразу много, хватит одной.
static func icicle(p: Projectile, lamp := true) -> void:
	var way := p.vel.normalized()
	Fx.meets(p)
	var root := Node3D.new()
	root.basis = Basis.looking_at(way) * Basis.from_scale(Vector3.ONE * p.radius / Balance.ICICLE_RADIUS)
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
	l.visible = lamp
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
	var p := Fx.particles(n, life, Fx.quad(Vector2(0.13, 0.13)), Fx.shared("snow%s" % c.to_html(), func() -> ShaderMaterial: return Fx.mat(Fx.SH_GLOW, {color = c.lerp(Color.WHITE, 0.45), energy = 1.7, power = 2.4})), pm)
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
		_rime = Fx.particles(60, 0.55, Fx.quad(Vector2(0.12, 0.12)), Fx.shared("snow%s" % c.to_html(), func() -> ShaderMaterial: return Fx.mat(Fx.SH_GLOW, {color = c.lerp(Color.WHITE, 0.45), energy = 1.7, power = 2.4})), pm)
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

# ================================================================ оковы
## Звено кольца: гранёная дужка с шипом наружу. Кольцо радиусом 1 лежит на земле, звено смотрит вдоль +X.
static func _link() -> ArrayMesh:
	return Fx.shared("ice_link", func() -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var half := PI / Ring.LINKS * 0.93
		var rows: Array = []
		for q: Array in [[-1.0, 0.09, 0.08], [-0.45, 0.19, 0.17], [0.45, 0.19, 0.17], [1.0, 0.09, 0.08]]:
			var a: float = q[0] * half
			var out := Vector3(cos(a), 0, sin(a))
			rows.append([out * (1.0 + q[1]), out + Vector3.UP * q[2], out * (1.0 - q[1]), out + Vector3.DOWN * q[2]])
		for i in 3:
			for k in 4:
				var j := (k + 1) % 4
				for v: Vector3 in [rows[i][k], rows[i + 1][k], rows[i + 1][j], rows[i][k], rows[i + 1][j], rows[i][j]]: st.add_vertex(v)
		for r: Array in [rows[0], rows[3]]: for v: Vector3 in [r[0], r[1], r[2], r[0], r[2], r[3]]: st.add_vertex(v)
		# шип наружу и зуб внутрь
		for q: Array in [[1.12, 1.62, 0.13], [0.88, 0.62, 0.09]]:
			var foot: Array[Vector3] = [Vector3(q[0], 0, -q[2]), Vector3(q[0], q[2] * 0.8, 0), Vector3(q[0], 0, q[2]), Vector3(q[0], -q[2] * 0.8, 0)]
			for k in 4: for v: Vector3 in [foot[k], foot[(k + 1) % 4], Vector3(q[1], 0, 0)]: st.add_vertex(v)
		st.generate_normals()
		return st.commit()) as ArrayMesh

## Ледяное кольцо из восьми звеньев: собирается в руках, летит, смыкается на ногах.
class Ring extends Node3D:
	const LINKS := 8
	var c := Fx.ICE
	var see: MageVisual
	var size := 0.4                   ## радиус, м
	var spin := 5.0
	var built := 0.0
	var _links: Array[MeshInstance3D] = []
	var _turn := Node3D.new()
	var _glow: MeshInstance3D
	var _light := OmniLight3D.new()
	var _pull: GPUParticles3D

	static func make(color: Color) -> Ring:
		var r := Ring.new()
		r.c = color
		r.add_child(r._turn)
		r._turn.rotation.x = 0.16
		for i in LINKS:
			var hub := Node3D.new()
			hub.rotation.y = TAU * i / LINKS
			r._turn.add_child(hub)
			var l := IceShotsFx._mesh(IceShotsFx._link(), IceFx.ice_shared(color, 1.9))
			hub.add_child(l)
			r._links.append(l)
		r._glow = IceShotsFx._mesh(Fx.quad(Vector2.ONE), Fx.mat(Fx.SH_GLOW, {color = color, energy = 0.7}))
		r.add_child(r._glow)
		r._light.light_color = color
		r._light.omni_range = 4.0
		r.add_child(r._light)
		return r

	## Собирается между ладонями мага.
	static func in_hands(m: Mage) -> Ring:
		var v := m.visual()
		if v == null: return null
		var r := make(IceFx.of(m))
		r.see = v
		r.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		var pm := ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE_SURFACE
		pm.emission_sphere_radius = 1.0
		pm.radial_velocity_min = -3.0
		pm.radial_velocity_max = -2.0
		pm.gravity = Vector3.ZERO
		pm.particle_flag_align_y = true
		pm.scale_min = 0.08
		pm.scale_max = 0.22
		pm.scale_curve = Fx.curve([Vector2(0, 0), Vector2(0.4, 1), Vector2(1, 0.2)])
		r._pull = Fx.particles(26, 0.38, IceFx.splinter(), IceFx.ice_shared(r.c, 1.6), pm)
		r._pull.local_coords = true
		r.add_child(r._pull)
		r.build(0.0)
		v.add_child(r)
		return r

	func hold(mid: Vector3, k: float, _dt: float) -> void:
		build(k)
		position = see.to_local(mid) + Vector3(0, 0.05, 0.14 + size * 0.7)
		_pull.emitting = k < 0.999
		spin = lerpf(3.0, 11.0, k)

	## k: какая доля кольца собрана. Каждое следующее звено прилетает снаружи и встаёт на место.
	func build(k: float) -> void:
		built = k
		size = lerpf(0.20, Balance.SHACKLES_RADIUS.y * 1.05, k)
		for i in LINKS:
			var on := clampf(k * (LINKS + 0.5) - i, 0.0, 1.0) if k > 0.0 else 0.0
			on = 1.0 - pow(1.0 - on, 3.0)
			_links[i].visible = on > 0.0
			_links[i].position = Vector3((1.0 - on) * 1.6, (1.0 - on) * 0.8, 0)
			_links[i].scale = Vector3.ONE * lerpf(0.3, 1.0, on)
		_shine(k)

	func _shine(k: float) -> void:
		_turn.scale = Vector3.ONE * size
		_glow.scale = Vector3.ONE * size * 4.0
		(_glow.material_override as ShaderMaterial).set_shader_parameter("energy", lerpf(0.22, 0.48, k))
		_light.light_energy = lerpf(0.4, 2.4, k)

	func _process(dt: float) -> void: _turn.rotate_object_local(Vector3.UP, spin * dt)

	## Собрано целиком: вспышка и круг по земле.
	func ping() -> void:
		Fx.glow(global_position, c.lerp(Color.WHITE, 0.4), 2.2, 0.2, 2.6)
		Fx.ring(see.who.global_position, 1.8, c, 0.35, 2.4)

	func paint(color: Color) -> void:
		c = color
		for l in _links: l.material_override = IceFx.ice_shared(color, 1.9)
		(_glow.material_override as ShaderMaterial).set_shader_parameter("color", color)
		_light.light_color = color

	func smash() -> void:
		IceFx.shards(global_position, Vector3.UP, c, int(8 + 14 * built), 5.0, 90.0, 0.34, 0.6)
		IceFx.mist(global_position, 0.5, 6, 0.7, c, 0.2)
		Sfx.play("icicle_hit", global_position, -2.0, 0.85)

static func shackles(p: Projectile) -> void:
	Fx.meets(p)
	var r := Ring.make(IceFx.of(p.source))
	r.build(1.0)
	r.size = p.radius * 1.12
	r.spin = 13.0
	r._shine(1.0)
	p.add_child(r)
	var tail := _mesh(Fx.shared("shackles_tail", func() -> PlaneMesh: var q := PlaneMesh.new(); q.size = Vector2(1.0, 1.9); q.center_offset = Vector3(0, 0, 0.9); return q), null)
	tail.basis = Basis.looking_at(p.vel.normalized()) * Basis.from_scale(Vector3(p.radius * 1.9, 1, 1))
	p.add_child(tail)
	var paint := func() -> void:
		var c := IceFx.of(p.source)
		r.paint(c)
		tail.material_override = Fx.shared("ictail%s" % c.to_html(), func() -> ShaderMaterial: return Fx.mat(Fx.SH_BOLT, {color = c, energy = 1.5}))
	paint.call()
	var snow := _snow(IceFx.of(p.source), 34, 0.5, p.radius, 0.9)
	p.add_child(snow)
	p.turned.connect(func() -> void: Fx._turned(p); paint.call())
	p.burst.connect(func(at: Vector3, normal: Vector3, target: Fighter) -> void:
		_leave(snow, 0.7)
		var c := IceFx.of(p.source)
		if p.burnt or p.eaten: IceFx.mist(at, 0.8, 10, 0.9, WHITE, 0.26); Sfx.play("ice_hiss", at); return
		if target and not target.shielded(): _clasp(target, p.radius, c); Sfx.play("shackles_hit", at, lerpf(-3.0, 1.0, p.charge)); return
		IceFx.shards(at, normal, c, int(12 + 10 * p.charge), 7.5, 70.0, 0.42, 0.65)
		IceFx.mist(at, 0.6, 6, 0.7, c, 0.2)
		Fx.glow(at, c, 1.8, 0.16, 2.4)
		Sfx.play("icicle_hit", at, 1.0, 0.8))

## Кольцо падает к ногам, раскрывается и смыкается. Стоит, пока держат оковы, потом лопается.
static func _clasp(m: Fighter, r: float, c: Color) -> void:
	var v := m.visual()
	if v == null: return
	var old := v.get_node_or_null("Shackles")             # попали ещё раз: кольцо на ногах одно
	if old: v.remove_child(old); old.queue_free()
	var k := Ring.make(c)
	k.name = "Shackles"
	k.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	k.build(1.0)
	k.size = r * 1.12
	k._shine(1.0)
	k.spin = 16.0
	k.position = Vector3(0, Balance.CHEST, 0)
	v.add_child(k)
	Fx.glow(m.chest(), c, 1.9, 0.14, 2.4)
	Fx.add_shake(0.14)
	var grow := func(x: float) -> void: k.size = x; k._shine(1.0)
	var tw := k.create_tween()
	tw.set_parallel()
	tw.tween_property(k, "position:y", 0.24, 0.13).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_method(grow, k.size, 0.95, 0.13)
	tw.chain().tween_method(grow, 0.95, 0.46, 0.09).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_BACK)
	tw.chain().tween_callback(func() -> void:
		k.spin = 0.0
		k._light.light_energy = 1.0
		Fx.ring(m.global_position, 1.5, c, 0.26, 2.6)
		IceFx.shards(m.global_position + Vector3.UP * 0.25, Vector3.UP, c, 12, 5.0, 85.0, 0.28, 0.5))
	var tick := Fx.Ticker.new()
	k.add_child(tick)
	var age := [0.0, 0.0]                                 # сколько живёт кольцо и сколько ещё держать, каким видели в прошлый раз
	tick.each = func(dt: float) -> void:
		age[0] += dt
		if m.bound_left > 0.0: age[1] = m.bound_left; return
		if age[0] < 0.05: return
		# кончилось само, а не потому, что начался новый бой или ноги подожгли
		if age[1] < 0.1 and m.alive(): IceFx.shards(k.global_position, Vector3.UP, c, 16, 5.5, 90.0, 0.34, 0.6)
		k.queue_free()

# ================================================================ град
static func _plane() -> PlaneMesh: return Fx.shared("plane2", func() -> PlaneMesh: var q := PlaneMesh.new(); q.size = Vector2(2, 2); return q) as PlaneMesh

## Глыба: неровный гранёный камень изо льда, размером около 1.
static func boulder(kind := 0) -> ArrayMesh:
	return Fx.shared("ice_boulder%d" % (kind % 4), func() -> ArrayMesh:
		var rng := RandomNumberGenerator.new()
		rng.seed = 20 + kind % 4
		var rows: Array = []
		for q: Vector3 in [Vector3(-0.42, 0.20, 5), Vector3(-0.16, 0.46, 5), Vector3(0.20, 0.42, 5), Vector3(0.44, 0.17, 5)]:
			var row: Array[Vector3] = []
			for i in 5:
				var a := TAU * (i + 0.5 * rows.size()) / 5.0 + rng.randf_range(-0.2, 0.2)
				row.append(Vector3(cos(a) * q.y * rng.randf_range(0.82, 1.18), q.x + rng.randf_range(-0.06, 0.06), sin(a) * q.y * rng.randf_range(0.82, 1.18)))
			rows.append(row)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for k in 3:
			for i in 5:
				var j := (i + 1) % 5
				for v: Vector3 in [rows[k][i], rows[k + 1][i], rows[k][j], rows[k][j], rows[k + 1][i], rows[k + 1][j]]: st.add_vertex(v)
		for i in range(1, 4):
			for v: Vector3 in [rows[0][0], rows[0][i], rows[0][i + 1], rows[3][0], rows[3][i], rows[3][i + 1]]: st.add_vertex(v)
		st.generate_normals()
		return st.commit()) as ArrayMesh

## Ледышки, которые уходят из поднятых рук в небо.
static func rising(m: Mage) -> GPUParticles3D:
	var v := m.visual()
	if v == null: return null
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 14.0
	pm.initial_velocity_min = 3.0
	pm.initial_velocity_max = 8.0
	pm.gravity = Vector3(0, 5.0, 0)
	pm.particle_flag_align_y = true
	pm.scale_min = 0.12
	pm.scale_max = 0.30
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_axis = Vector3.UP
	pm.emission_ring_radius = 0.42
	pm.emission_ring_inner_radius = 0.2
	pm.emission_ring_height = 0.4
	pm.scale_curve = Fx.shared("cv_rise", func() -> CurveTexture: return Fx.curve([Vector2(0, 0), Vector2(0.2, 1), Vector2(1, 0.1)])) as CurveTexture
	var p := Fx.particles(34, 0.5, IceFx.splinter(), IceFx.ice_shared(IceFx.of(m), 1.7), pm)
	p.position = Vector3(0, 1.4, 0.15)
	v.add_child(p)
	return p

## s: сам град (Hail.Storm). Метка под ним едет вместе с ним, глыбы падают наискосок с дальней от камеры стороны, чтобы не заслонять бойцов.
static func hail(s: Field) -> void:
	var c := IceFx.of(s.source)
	var radius: float = s.radius
	var mark := _mesh(_plane(), Fx.mat(SH_MARK, {color = c}))
	mark.scale = Vector3(radius, 1, radius)
	mark.position.y = 0.05
	s.add_child(mark)
	var mt := mark.material_override as ShaderMaterial
	var set_fill := func(k: float) -> void: mt.set_shader_parameter("fill", k)
	var set_alpha := func(k: float) -> void: mt.set_shader_parameter("alpha", k)
	var tw := mark.create_tween()
	tw.tween_method(set_alpha, 0.0, 1.0, 0.10)
	tw.parallel().tween_method(set_fill, 0.0, 1.0, Balance.HAIL_DELAY)
	tw.tween_method(set_alpha, 1.0, 0.55, 0.4)
	var cold := _cold_air(c, radius)
	s.add_child(cold)
	s.connect("dropping", func(at: Vector3, time: float) -> void: _hailstone(at, time, c))
	s.connect("landed", func(at: Vector3, stone: bool) -> void: _hail_broke(at, c, stone))
	s.connect("ended", func() -> void:
		cold.emitting = false
		mark.create_tween().tween_method(set_alpha, 0.55, 0.0, 0.5))

static func hail_noise(s: Field) -> void:
	var hum := Sfx.loop("hail_loop", s)
	hum.create_tween().tween_property(hum, "volume_linear", 0.9, 0.6)
	Sfx.play("hail_mark", s.global_position)
	s.connect("landed", func(at: Vector3, _stone: bool) -> void: Sfx.play("hail_hit", at, randf_range(-4.0, 0.0), randf_range(0.85, 1.15)))
	s.connect("ended", func() -> void: hum.create_tween().tween_property(hum, "volume_linear", 0.0, 0.5))

## Снег, который метёт по кругу у самой земли.
static func _cold_air(c: Color, radius: float) -> GPUParticles3D:
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(-0.35, -1, 0.5)
	pm.spread = 12.0
	pm.initial_velocity_min = 5.0
	pm.initial_velocity_max = 9.0
	pm.gravity = Vector3.ZERO
	pm.particle_flag_align_y = true
	pm.scale_min = 0.4
	pm.scale_max = 0.9
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(radius * 0.75, 0.5, radius * 0.75)
	var p := Fx.particles(50, 0.42, Fx.quad(Vector2(0.03, 0.42)), Fx.spark_mat(c, 1.5), pm)
	p.position = Vector3(0.6, 3.0, -0.8)
	return p

static func _hailstone(at: Vector3, time: float, c: Color) -> void:
	var shade := _mesh(_plane(), Fx.mat(SH_SHADE, {color = c}))
	shade.scale = Vector3(Balance.HAIL_BITE, 1, Balance.HAIL_BITE)
	Fx._add(shade, Vector3(at.x, 0.06, at.z))
	var mt := shade.material_override as ShaderMaterial
	var tw := shade.create_tween()
	tw.tween_method(func(k: float) -> void: mt.set_shader_parameter("k", k), 0.0, 1.0, time)
	tw.tween_callback(shade.queue_free)
	var from := at + Vector3(randf_range(1.2, 2.0), 7.0, -2.6)
	var way := (at - from).normalized()
	var stone := _mesh(boulder(randi() % 4), IceFx.ice_shared(c, 1.6))
	stone.scale = Vector3.ONE * randf_range(0.55, 0.80)
	stone.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	stone.rotation = Vector3(randf(), randf(), randf()) * TAU
	Fx._add(stone, from)
	var tail := _mesh(Fx.shared("hail_tail", func() -> PlaneMesh: var q := PlaneMesh.new(); q.size = Vector2(0.42, 2.2); q.center_offset = Vector3(0, 0, 1.1); return q), Fx.shared("ictail%s" % c.to_html(), func() -> ShaderMaterial: return Fx.mat(Fx.SH_BOLT, {color = c, energy = 1.5})))
	tail.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	tail.basis = Basis.looking_at(way)
	Fx._add(tail, from)
	var fall := stone.create_tween().set_parallel()
	fall.tween_property(stone, "position", at + Vector3.UP * 0.15, time).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_SINE)
	fall.tween_property(stone, "rotation", stone.rotation + Vector3(3, 4, 2), time)
	fall.tween_property(tail, "position", at + Vector3.UP * 0.15, time).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_SINE)
	fall.chain().tween_callback(func() -> void: stone.queue_free(); tail.queue_free())

static func _hail_broke(at: Vector3, c: Color, stone: bool) -> void:
	IceFx.shards(at + Vector3.UP * 0.1, Vector3.UP, c, 10, 6.0, 68.0, 0.34, 0.5)
	Fx.glow(at + Vector3.UP * 0.25, c, 1.0, 0.12, 1.8)
	Fx.add_shake(0.06)
	if stone: return
	Fx.ring(at, Balance.HAIL_BITE * 1.25, c, 0.24, 1.6)
	IceFx.mist(at + Vector3.UP * 0.1, 0.45, 4, 0.6, c, 0.16)
	IceFx.thicket(at, 0.32, 3, 0.42, c, 0.05, 0.45)

# ================================================================ раскол
## Клин, который вырастает в сведённых руках остриём вниз.
static func wedge(m: Mage) -> Node3D:
	var v := m.visual()
	if v == null: return null
	var n := _mesh(spike(randi() % 3), IceFx.ice_shared(IceFx.of(m), 1.3))
	n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	n.scale = Vector3.ONE * 0.02
	v.add_child(n)
	return n

const DOWN := Basis(Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0))      ## остриё спереди (-Z) теперь смотрит вниз

static func hold_wedge(n: Node3D, mid: Vector3, k: float) -> void:
	if n == null: return
	var big := smoothstep(0.0, 0.75, k)
	n.global_transform = Transform3D(DOWN * Basis.from_scale(Vector3(1.8, 1.8, 1.15) * maxf(0.02, big)), mid + Vector3.DOWN * 0.30 * big)

## w: сама волна (Shatter.Wave). Трещины рисует один лист на земле, вдоль них за валом встают кристаллы.
static func quake(w: Field) -> void:
	var c := IceFx.of(w.source)
	var far: float = w.far
	var at := w.global_position
	var time := far / Balance.SHATTER_SPEED
	var lanes := PackedFloat32Array()
	for i in 48:
		var to := Vector3.RIGHT.rotated(Vector3.DOWN, TAU * i / 48.0 - PI)
		var r := Combat.ray(w, at + Vector3.UP * 0.4, at + Vector3.UP * 0.4 + to * far)
		# ледяную стену волна снесёт и побежит дальше
		var stone := not r.is_empty() and not (r.collider.get_parent() is Field and (r.collider.get_parent() as Field).cold())
		var ground := Place.now.land(at, to, far)
		lanes.append(minf(Vector2(r.position.x - at.x, r.position.z - at.z).length() + 0.1 if stone else far + 2.2, ground if ground < far else INF))
	var sheet := _mesh(_plane(), Fx.mat(SH_QUAKE, {color = c, far = far, size = far + 2.0, luck = randf()}))
	var mt := sheet.material_override as ShaderMaterial
	mt.set_shader_parameter("lanes", lanes)
	sheet.scale = Vector3(far + 2.0, 1, far + 2.0)
	Fx._add(sheet, at + Vector3.UP * 0.045)
	var tw := sheet.create_tween()
	# добежала до края, а трещины ещё остывают
	tw.tween_method(func(k: float) -> void: mt.set_shader_parameter("front", k), 0.0, far * 3.0, time * 3.0)
	tw.parallel().tween_method(func(k: float) -> void: mt.set_shader_parameter("fade", k), 1.0, 0.0, 0.8).set_delay(time + 0.15)
	tw.tween_callback(sheet.queue_free)
	# клин остаётся торчать из земли и рассыпается
	var stuck := _mesh(spike(randi() % 3), IceFx.ice_shared(c, 1.3))
	stuck.basis = Basis(Vector3.RIGHT, randf_range(-0.12, 0.12)) * DOWN * Basis.from_scale(Vector3(2.2, 2.2, 1.25))
	Fx._add(stuck, at + Vector3.UP * 0.42)
	var gone := stuck.create_tween()
	gone.tween_interval(0.42)
	gone.tween_callback(func() -> void: IceFx.shards(at + Vector3.UP * 0.4, Vector3.UP, c, 12, 4.0, 85.0, 0.28, 0.5); stuck.queue_free())
	for i in 11:
		var a := TAU * (i + randf_range(-0.25, 0.25)) / 11.0
		var to := Vector3.RIGHT.rotated(Vector3.DOWN, a - PI)
		var free := minf(far, lanes[int(fposmod(a / TAU, 1.0) * 48.0) % 48]) - 0.35
		var d := randf_range(1.2, 1.9)
		while d < free:
			_tooth(at + to * d + Vector3(randf_range(-0.2, 0.2), 0, randf_range(-0.2, 0.2)), to, c, d / Balance.SHATTER_SPEED)
			d += randf_range(1.5, 2.3)
	IceFx.shards(at + Vector3.UP * 0.15, Vector3.UP, c, 20, 8.5, 72.0, 0.40, 0.6)
	IceFx.mist(at + Vector3.UP * 0.1, 0.9, 8, 0.8, c, 0.18)
	Fx.glow(at + Vector3.UP * 0.3, c.lerp(Color.WHITE, 0.4), 2.6, 0.16, 2.6)
	Fx.light(at + Vector3.UP * 1.0, c, 6.0, 8.5, 0.45)
	Fx.add_shake(0.34)
	w.connect("met", func(m: Fighter, cold: float) -> void: _break_cold(m, at, c, cold))
	w.connect("scattered", func(where: Vector3) -> void:
		IceFx.shards(where, Vector3.UP, c, 26, 9.0, 95.0, 0.50, 0.8)
		IceFx.mist(where, 1.1, 10, 0.8, c, 0.20)
		Fx.glow(where, c.lerp(Color.WHITE, 0.4), 2.6, 0.15, 2.4)
		Fx.ring(where - Vector3.UP * Balance.CHEST, 2.6, c, 0.3, 2.4)
		Sfx.play("ice_smash", where, -1.0, 1.15))

## Кристалл, который выбивает из земли, когда мимо проходит вал: вырос, постоял миг и ушёл.
static func _tooth(at: Vector3, out: Vector3, c: Color, wait: float) -> void:
	var k := _mesh(IceFx.crystal(randi() % 6), IceFx.ice_shared(c, 1.3))
	var h := randf_range(0.45, 0.95)
	var lean := Basis(Vector3.UP.cross(out).normalized(), randf_range(0.15, 0.55)) * Basis(Vector3.UP, randf() * TAU)
	var full := lean * Basis.from_scale(Vector3(h * 0.75, h, h * 0.75))
	k.basis = full.scaled_local(Vector3(0.6, 0.02, 0.6))
	k.visible = false
	Fx._add(k, at)
	var tw := k.create_tween()
	tw.tween_interval(maxf(0.001, wait))
	tw.tween_callback(k.show)
	tw.tween_property(k, "basis", full, 0.07).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tw.tween_interval(randf_range(0.20, 0.45))
	tw.tween_property(k, "position", at + Vector3.DOWN * h, 0.20).set_ease(Tween.EASE_IN)
	tw.tween_callback(k.queue_free)

## Волна дошла до бойца: сколько на нём было холода, столько и вылетит льда. Замёрзшего ещё и сам лёд разнесёт (FrostBody).
static func _break_cold(m: Fighter, from: Vector3, c: Color, cold: float) -> void:
	var to := Field.flat(m.global_position - from).normalized()
	IceFx.shards(m.global_position + Vector3.UP * lerpf(0.3, 0.9, cold), to + Vector3.UP, c, int(lerpf(8.0, 24.0, cold)), lerpf(5.0, 10.0, cold), 62.0, lerpf(0.24, 0.44, cold), 0.65)
	Fx.glow(m.chest(), c.lerp(Color.WHITE, 0.4), lerpf(1.0, 2.2, cold), 0.14, 2.2)
	Fx.ring(m.global_position, lerpf(0.9, 2.0, cold), c, 0.26, 2.0)
	if cold <= 0.0 or m.frozen(): return
	FrostBody.shed(m)
	Sfx.play("ice_smash", m.chest(), lerpf(-9.0, -2.0, cold), 1.25)
	if cold > 0.5: Fx.hit_stop(0.04)
