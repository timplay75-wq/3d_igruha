class_name SwarmFx
## Рой искр: пляшущие над ладонями угольки, их полёт и хлопок. Только рисует.

const OFF := GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## Один уголёк: раскалённое ядро и свет вокруг.
static func _mote(size: float) -> Node3D:
	var g := Node3D.new()
	var orb := MeshInstance3D.new()
	orb.mesh = Fx.orb_mesh()
	orb.material_override = Fx.shared("mote", func() -> ShaderMaterial: return Fx.mat(Fx.SH_ORB, {power = 0.85, hot = Color(1.0, 0.92, 0.62), mid = Color(1.0, 0.50, 0.10), cool = Color(0.9, 0.16, 0.0)})) as Material
	orb.scale = Vector3.ONE * size
	orb.cast_shadow = OFF
	g.add_child(orb)
	var halo := MeshInstance3D.new()
	halo.mesh = Fx.quad(Vector2.ONE)
	halo.material_override = Fx.shared("mote_glow", func() -> ShaderMaterial: return Fx.mat(Fx.SH_GLOW, {color = Color(1.0, 0.50, 0.14), energy = 1.5})) as Material
	halo.scale = Vector3.ONE * size * 8.0
	halo.cast_shadow = OFF
	g.add_child(halo)
	return g

static func _flames(n: int, life: float, size: Vector2) -> GPUParticles3D:
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 40.0
	pm.initial_velocity_min = 0.2
	pm.initial_velocity_max = 0.9
	pm.gravity = Vector3(0, 1.5, 0)
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	pm.scale_min = size.x
	pm.scale_max = size.y
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.04
	pm.scale_curve = Fx.shared("cv_mote", func() -> CurveTexture: return Fx.curve([Vector2(0, 1), Vector2(1, 0.25)])) as CurveTexture
	var p := Fx.particles(n, life, Fx.quad(Vector2.ONE), Fx.fire_mat(1.9, 0.15), pm)
	p.visibility_aabb = AABB(Vector3(-20, -3, -20), Vector3(40, 9, 40))
	return p

## Искры над ладонями: зажигаются одна за другой, кружат всё быстрее и ждут своей очереди.
class Halo extends Node3D:
	var _motes: Array[Node3D] = []
	var _t := 0.0
	var _light := OmniLight3D.new()

	static func start(m: Mage) -> Halo:
		var v := m.visual()
		if v == null: return null
		var h := Halo.new()
		h.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		h.position = Vector3(0, 1.66, 0.64)
		for i in Balance.SWARM_COUNT:
			var q := SwarmFx._mote(0.085)
			q.add_child(SwarmFx._flames(8, 0.22, Vector2(0.16, 0.30)))
			q.scale = Vector3.ONE * 0.01
			h.add_child(q)
			h._motes.append(q)
		h._light.light_color = Color(1.0, 0.55, 0.22)
		h._light.light_energy = 0.0
		h._light.omni_range = 4.0
		h.add_child(h._light)
		v.add_child(h)
		h._process(0.0)
		return h

	func _process(dt: float) -> void:
		_t += dt
		var left := 0
		for i in _motes.size():
			var q := _motes[i]
			if q == null: continue
			left += 1
			var born := smoothstep(0.0, 0.12, _t - Balance.SWARM_WINDUP * 0.6 * i / _motes.size())
			var a := TAU * i / _motes.size() + _t * 9.0 + _t * _t * 9.0
			var wide := 0.36 * smoothstep(0.0, Balance.SWARM_WINDUP, _t) + 0.08
			q.position = Vector3(cos(a) * wide, sin(a * 1.0 + i) * 0.07, sin(a) * wide * 0.8)
			q.scale = Vector3.ONE * maxf(0.01, born)
		_light.light_energy = 0.6 * left * minf(1.0, _t / 0.3)

	## Очередная сорвалась с круга: где она была. Гаснет здесь, а дальше летит снаряд.
	func take(i: int) -> Vector3:
		var q := _motes[i] if i < _motes.size() else null
		if q == null: return global_position
		var at := q.global_position
		_motes[i] = null
		q.queue_free()
		if _motes.count(null) == _motes.size(): _leave(0.1)
		return at

	func _leave(sec: float) -> void:
		var tw := create_tween()
		tw.tween_property(_light, "light_energy", 0.0, sec)
		tw.tween_callback(queue_free)

	## Каст сорван: оставшиеся разлетаются и гаснут.
	func scatter() -> void:
		if is_queued_for_deletion(): return
		for i in _motes.size():
			if _motes[i] == null: continue
			Fx.sparks(_motes[i].global_position, Vector3.UP, Fx.FIRE, 5, 3.0, 80.0, 0.7, 0.35)
			_motes[i].queue_free()
			_motes[i] = null
		_leave(0.1)

## Искра в полёте. Свет через одну: пять ламп на один бросок это много.
static func spark(p: Projectile, i: int) -> void:
	Fx.meets(p)
	p.turned.connect(func() -> void: Fx._turned(p))
	var root := Node3D.new()
	root.basis = Basis.looking_at(p.vel.normalized())
	p.add_child(root)
	var mote := _mote(maxf(0.10, p.radius * 0.95))
	root.add_child(mote)
	var tail := MeshInstance3D.new()
	tail.mesh = Fx.shared("bolt_tail", func() -> PlaneMesh: var q := PlaneMesh.new(); q.size = Vector2(0.34, 2.2); q.center_offset = Vector3(0, 0, 0.92); return q) as Mesh
	tail.material_override = Fx.shared("mote_tail", func() -> ShaderMaterial: return Fx.mat(Fx.SH_BOLT, {color = Color(1.0, 0.42, 0.08), energy = 3.6})) as Material
	tail.scale = Vector3(1.15, 1.0, 0.05)
	tail.create_tween().tween_property(tail, "scale:z", 0.95, 0.16)     # только сорвалась: хвоста ещё нет
	tail.cast_shadow = OFF
	root.add_child(tail)
	var fire := _flames(20, 0.30, Vector2(0.20, 0.42))
	p.add_child(fire)
	var em := ParticleProcessMaterial.new()
	em.spread = 180.0
	em.initial_velocity_min = 0.4
	em.initial_velocity_max = 1.8
	em.gravity = Vector3(0, -2.5, 0)
	em.scale_min = 0.3
	em.scale_max = 0.7
	em.particle_flag_align_y = true
	var emb := Fx.particles(9, 0.45, Fx.quad(Vector2(0.045, 0.22)), Fx.spark_mat(Fx.FIRE, 5.0), em)
	emb.visibility_aabb = fire.visibility_aabb
	p.add_child(emb)
	if i % 2 == 0:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.5, 0.2)
		l.light_energy = 1.7
		l.omni_range = 3.4
		p.add_child(l)
	p.burst.connect(func(at: Vector3, normal: Vector3, target: Fighter) -> void:
		for q: GPUParticles3D in [fire, emb]:
			var was := q.global_position
			p.remove_child(q)
			Fx._add(q, was)
			q.emitting = false
			Fx._die(q, 0.6)
		pop(at, normal, target != null))

static func pop(at: Vector3, normal: Vector3, struck: bool) -> void:
	Fx.fire_burst(at, 0.22, 7 if struck else 4, 2.6, 0.34)
	Fx.glow(at, Color(1.0, 0.55, 0.18), 1.5 if struck else 1.0, 0.14, 2.6)
	Fx.sparks(at, normal, Fx.FIRE, 9 if struck else 6, 6.5, 65.0, 0.8, 0.35)
	if struck: Fx.light(at, Fx.FIRE, 2.4, 3.5, 0.16)
	Sfx.play("spark_pop", at, 0.0 if struck else -5.0)
