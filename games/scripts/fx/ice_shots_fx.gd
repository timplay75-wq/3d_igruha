class_name IceShotsFx
## Лёд, снаряды: сосулька, луч, оковы, град, раскол. Только рисует и звучит, на бой не влияет.

const OFF := GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
const WHITE := Color(0.86, 0.96, 1.0)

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
	var p := Fx.particles(n, life, Fx.quad(Vector2(0.13, 0.13)), Fx.shared("snow%s" % c.to_html(), func() -> ShaderMaterial: return Fx.mat(Fx.SH_GLOW, {color = c.lerp(Color.WHITE, 0.45), energy = 2.2, power = 1.2})), pm)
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
