extends Node
## Автозагрузка Fx. Эффекты в мире: искры, вспышки, взрывы, копоть, тряска камеры, стоп-кадр.
## Ничего не решает в бою, только рисует.

const MANA_HERO := Color(0.20, 0.62, 1.0)
const MANA_FOE := Color(0.66, 0.30, 1.0)
const FIRE := Color(1.0, 0.42, 0.10)
const HEAL := Color(0.55, 1.0, 0.45)

const NOISE := preload("res://assets/textures/noise.png")
const SCORCH := preload("res://assets/textures/scorch.png")
const SH_FIRE := preload("res://assets/shaders/fire_sprite.gdshader")
const SH_SPARK := preload("res://assets/shaders/spark.gdshader")
const SH_GLOW := preload("res://assets/shaders/glow.gdshader")
const SH_ORB := preload("res://assets/shaders/orb.gdshader")
const SH_BOLT := preload("res://assets/shaders/bolt.gdshader")
const SH_BLAST := preload("res://assets/shaders/blast.gdshader")
const SH_RING := preload("res://assets/shaders/ring.gdshader")
const SH_RUNE := preload("res://assets/shaders/rune.gdshader")
const SH_PILLAR := preload("res://assets/shaders/pillar.gdshader")
const SH_DUST := preload("res://assets/shaders/dust.gdshader")
const SH_GHOST := preload("res://assets/shaders/ghost.gdshader")

var world: Node3D                     ## куда складывать эффекты; ставит сцена дуэли
var shake := 0.0                      ## сейчас трясёт, 0..1; читает камера
var _cache := {}
var _stop_until := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func _process(dt: float) -> void:
	shake = maxf(0.0, shake - dt * (1.2 + shake * 3.0))
	if _stop_until > 0 and Time.get_ticks_msec() >= _stop_until:
		_stop_until = 0
		Engine.time_scale = 1.0

# ------------------------------------------------------------ общие кирпичики
func mat(sh: Shader, params := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("noise_tex", NOISE)
	for k: String in params: m.set_shader_parameter(k, params[k])
	return m

## Одинаковые материалы и сетки держим в одном экземпляре.
func shared(key: String, make: Callable) -> Resource:
	if not _cache.has(key): _cache[key] = make.call()
	return _cache[key]

func quad(size: Vector2) -> QuadMesh:
	return shared("quad%s" % size, func() -> QuadMesh: var q := QuadMesh.new(); q.size = size; return q)

func fire_mat(energy := 3.2, smoke := 0.3) -> ShaderMaterial:
	return shared("fire%.2f_%.2f" % [energy, smoke], func() -> ShaderMaterial: return mat(SH_FIRE, {energy = energy, smoke = smoke}))

func spark_mat(c: Color, energy := 6.0) -> ShaderMaterial:
	return shared("spark%s%.1f" % [c.to_html(), energy], func() -> ShaderMaterial: return mat(SH_SPARK, {color = c, energy = energy}))

static func curve(pts: Array) -> CurveTexture:
	var c := Curve.new()
	for p: Vector2 in pts: c.add_point(p)
	var t := CurveTexture.new()
	t.width = 64
	t.curve = c
	return t

static func ramp(pts: Dictionary) -> GradientTexture1D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(pts.keys())
	g.colors = PackedColorArray(pts.values())
	var t := GradientTexture1D.new()
	t.width = 64
	t.gradient = g
	return t

func particles(amount: int, life: float, mesh: Mesh, m: Material, pm: ParticleProcessMaterial) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.process_material = pm
	p.draw_pass_1 = mesh
	p.material_override = m
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-9, -3, -9), Vector3(18, 12, 18))
	return p

func _add(n: Node3D, at: Vector3) -> void:
	n.position = at
	world.add_child(n)
	n.reset_physics_interpolation()

func _die(n: Node, after: float) -> void:
	var id := n.get_instance_id()     # сам узел в лямбду не кладём: к этому времени его могли убрать
	get_tree().create_timer(after, false).timeout.connect(func() -> void:
		var o := instance_from_id(id) as Node
		if o: o.queue_free())

func clear() -> void:
	if world == null: return
	for c in world.get_children(): c.queue_free()
	shake = 0.0

func add_shake(k: float) -> void:
	shake = clampf(maxf(shake, k) + minf(shake, k) * 0.3, 0.0, 1.0)

## Короткий стоп-кадр в момент сильного удара.
func hit_stop(sec: float) -> void:
	if DisplayServer.get_name() == "headless": return
	_stop_until = maxi(_stop_until, Time.get_ticks_msec() + int(sec * 1000.0))
	Engine.time_scale = 0.06

# ------------------------------------------------------------ вспышка света
func light(at: Vector3, c: Color, energy: float, reach: float, time: float, shadow := false) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = c
	l.light_energy = energy
	l.omni_range = reach
	l.omni_attenuation = 1.3
	l.shadow_enabled = shadow
	_add(l, at)
	var tw := l.create_tween()
	tw.tween_property(l, "light_energy", 0.0, time).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(l.queue_free)
	return l

func glow(at: Vector3, c: Color, size: float, time: float, energy := 3.0) -> void:
	var m := MeshInstance3D.new()
	m.mesh = quad(Vector2.ONE)
	var mt := mat(SH_GLOW, {color = c, energy = energy})
	m.material_override = mt
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.scale = Vector3.ONE * size * 0.5
	_add(m, at)
	var tw := m.create_tween().set_parallel()
	tw.tween_property(m, "scale", Vector3.ONE * size, time).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_method(func(v: float) -> void: mt.set_shader_parameter("energy", v), energy, 0.0, time)
	tw.chain().tween_callback(m.queue_free)

# ------------------------------------------------------------ искры, пыль, волна
func sparks(at: Vector3, dir: Vector3, c: Color, n := 14, speed := 7.0, spread := 60.0, size := 1.0, life := 0.45, gravity := 9.0) -> void:
	var pm := ParticleProcessMaterial.new()
	pm.direction = dir if dir.length() > 0.01 else Vector3.UP
	pm.spread = spread
	pm.initial_velocity_min = speed * 0.35
	pm.initial_velocity_max = speed
	pm.gravity = Vector3(0, -gravity, 0)
	pm.damping_min = speed * 0.5
	pm.damping_max = speed * 1.2
	pm.scale_min = size * 0.5
	pm.scale_max = size * 1.2
	pm.particle_flag_align_y = true
	pm.scale_curve = shared("cv_spark", func() -> CurveTexture: return curve([Vector2(0, 1), Vector2(0.6, 0.7), Vector2(1, 0)])) as CurveTexture
	var p := particles(n, life, quad(Vector2(0.05, 0.34)), spark_mat(c), pm)
	p.one_shot = true
	p.explosiveness = 1.0
	p.randomness = 0.6
	_add(p, at)
	p.emitting = true
	_die(p, life + 0.3)

func dust(at: Vector3, dir: Vector3, n := 8, speed := 2.5, size := 0.9, life := 0.6, dark := false) -> void:
	var pm := ParticleProcessMaterial.new()
	pm.direction = (dir + Vector3.UP * 0.35).normalized()
	pm.spread = 55.0
	pm.initial_velocity_min = speed * 0.3
	pm.initial_velocity_max = speed
	pm.gravity = Vector3(0, 0.4, 0)
	pm.damping_min = speed * 1.2
	pm.damping_max = speed * 1.8
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	pm.scale_min = size * 0.5
	pm.scale_max = size
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.18
	pm.scale_curve = shared("cv_dust", func() -> CurveTexture: return curve([Vector2(0, 0.35), Vector2(1, 1)])) as CurveTexture
	var m: ShaderMaterial = shared("dust_dark" if dark else "dust", func() -> ShaderMaterial: return mat(SH_DUST, {color = Color(0.05, 0.045, 0.045) if dark else Color(0.36, 0.35, 0.34), opacity = 0.55 if dark else 0.30}))
	var p := particles(n, life, quad(Vector2.ONE), m, pm)
	p.one_shot = true
	p.explosiveness = 0.95
	_add(p, at)
	p.emitting = true
	_die(p, life + 0.3)

## Клубок огня: разовый выброс языков пламени.
func fire_burst(at: Vector3, radius: float, n: int, speed: float, life := 0.55, up := 1.5, energy := 1.8) -> void:
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 95.0
	pm.initial_velocity_min = speed * 0.25
	pm.initial_velocity_max = speed
	pm.gravity = Vector3(0, up, 0)
	pm.damping_min = speed * 1.5
	pm.damping_max = speed * 2.2
	pm.scale_min = radius * 0.55
	pm.scale_max = radius * 1.15
	pm.angle_min = -40.0
	pm.angle_max = 40.0
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = radius * 0.35
	pm.scale_curve = shared("cv_burst", func() -> CurveTexture: return curve([Vector2(0, 0.45), Vector2(0.25, 1), Vector2(1, 1.25)])) as CurveTexture
	var p := particles(n, life, quad(Vector2.ONE), fire_mat(energy, 0.45), pm)
	p.one_shot = true
	p.explosiveness = 0.92
	p.randomness = 0.5
	_add(p, at)
	p.emitting = true
	_die(p, life + 0.3)

func ring(at: Vector3, radius: float, c: Color, time: float, energy := 3.0) -> void:
	var m := MeshInstance3D.new()
	var pl: PlaneMesh = shared("plane2", func() -> PlaneMesh: var q := PlaneMesh.new(); q.size = Vector2(2, 2); return q)
	m.mesh = pl
	var mt := mat(SH_RING, {color = c, energy = energy, t = 0.0})
	m.material_override = mt
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.scale = Vector3(radius, 1, radius)
	_add(m, Vector3(at.x, 0.05, at.z))
	var tw := m.create_tween()
	tw.tween_method(func(v: float) -> void: mt.set_shader_parameter("t", v), 0.0, 1.0, time)
	tw.tween_callback(m.queue_free)

func scorch(at: Vector3, radius: float, stay := 9.0) -> void:
	var d := Decal.new()
	d.texture_albedo = SCORCH
	d.size = Vector3(radius * 2.0, 0.8, radius * 2.0)
	d.rotation.y = randf() * TAU
	d.upper_fade = 0.02
	d.lower_fade = 0.02
	d.cull_mask = 1
	_add(d, Vector3(at.x, 0.0, at.z))
	var tw := d.create_tween()
	tw.tween_interval(stay)
	tw.tween_property(d, "albedo_mix", 0.0, 3.0)
	tw.tween_callback(d.queue_free)

# ------------------------------------------------------------ снаряды
func bolt(p: Projectile, c: Color) -> void:
	var root := Node3D.new()
	root.basis = Basis.looking_at(p.vel.normalized())
	p.add_child(root)
	var tail := MeshInstance3D.new()
	tail.mesh = shared("bolt_tail", func() -> PlaneMesh: var q := PlaneMesh.new(); q.size = Vector2(0.34, 2.2); q.center_offset = Vector3(0, 0, 0.92); return q)
	tail.material_override = shared("bolt%s" % c.to_html(), func() -> ShaderMaterial: return mat(SH_BOLT, {color = c, energy = 3.0}))
	tail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(tail)
	var core := MeshInstance3D.new()
	core.mesh = shared("bolt_core", _crystal)
	core.material_override = shared("core%s" % c.to_html(), func() -> StandardMaterial3D: return _bright(c.lerp(Color.WHITE, 0.45), 2.6))
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(core)
	var g := MeshInstance3D.new()
	g.mesh = quad(Vector2(0.95, 0.95))
	g.material_override = shared("bglow%s" % c.to_html(), func() -> ShaderMaterial: return mat(SH_GLOW, {color = c, energy = 0.75}))
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(g)
	var l := OmniLight3D.new()
	l.light_color = c
	l.light_energy = 1.6
	l.omni_range = 3.6
	root.add_child(l)
	p.burst.connect(func(at: Vector3, normal: Vector3, target: Mage) -> void:
		if p.burnt: fire_burst(at, 0.35, 7, 2.4, 0.45); glow(at, FIRE, 1.6, 0.2, 2.4)
		glow(at, c, 1.5 if target else 1.0, 0.18, 3.5)
		sparks(at, normal, c, 14 if target else 9, 7.0, 65.0)
		light(at, c, 3.0, 4.0, 0.2))

func _crystal() -> Mesh:
	var s := SphereMesh.new()
	s.radial_segments = 6
	s.rings = 1
	s.radius = 0.11
	s.height = 0.22
	var st := SurfaceTool.new()
	st.append_from(s, 0, Transform3D(Basis.from_scale(Vector3(1, 1, 2.6)), Vector3.ZERO))
	return st.commit()

func _bright(c: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(c.r * energy, c.g * energy, c.b * energy)
	return m

func orb_mesh() -> SphereMesh:
	return shared("orb", func() -> SphereMesh: var s := SphereMesh.new(); s.radius = 1.0; s.height = 2.0; s.radial_segments = 28; s.rings = 14; return s)

func fireball(p: Projectile) -> void:
	var r := p.radius
	var orb := MeshInstance3D.new()
	orb.mesh = orb_mesh()
	orb.material_override = mat(SH_ORB, {power = p.charge})
	orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	orb.scale = Vector3.ONE * r
	p.add_child(orb)
	var g := MeshInstance3D.new()
	g.mesh = quad(Vector2.ONE)
	g.scale = Vector3.ONE * r * 7.0
	g.material_override = mat(SH_GLOW, {color = FIRE, energy = lerpf(0.9, 1.5, p.charge)})
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.add_child(g)
	var pm := ParticleProcessMaterial.new()
	pm.direction = -p.vel.normalized()
	pm.spread = 14.0
	pm.initial_velocity_min = 0.5
	pm.initial_velocity_max = 2.5
	pm.gravity = Vector3(0, 1.6, 0)
	pm.scale_min = r * 2.0
	pm.scale_max = r * 3.4
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = r * 0.5
	pm.scale_curve = curve([Vector2(0, 1), Vector2(1, 0.35)])
	var trail := particles(int(lerpf(26, 60, p.charge)), lerpf(0.28, 0.5, p.charge), quad(Vector2.ONE), fire_mat(1.6, 0.25), pm)
	trail.visibility_aabb = AABB(Vector3(-30, -3, -30), Vector3(60, 9, 60))
	p.add_child(trail)
	var em := ParticleProcessMaterial.new()
	em.direction = -p.vel.normalized()
	em.spread = 50.0
	em.initial_velocity_min = 1.0
	em.initial_velocity_max = 4.0
	em.gravity = Vector3(0, -3, 0)
	em.scale_min = 0.4
	em.scale_max = 0.9
	em.particle_flag_align_y = true
	em.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	em.emission_sphere_radius = r
	var emb := particles(int(lerpf(8, 26, p.charge)), 0.5, quad(Vector2(0.05, 0.34)), spark_mat(FIRE), em)
	emb.visibility_aabb = trail.visibility_aabb
	p.add_child(emb)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.5, 0.2)
	l.light_energy = lerpf(2.0, 5.0, p.charge)
	l.omni_range = lerpf(4.5, 9.0, p.charge)
	l.shadow_enabled = p.charge > 0.5
	p.add_child(l)
	p.burst.connect(func(at: Vector3, _n: Vector3, target: Mage) -> void:
		# хвост догорает сам, без шара
		for q: GPUParticles3D in [trail, emb]:
			var was := q.global_position
			p.remove_child(q)
			_add(q, was)
			q.emitting = false
			_die(q, 0.8)
		explosion(at, Balance.fireball_blast(p.charge), p.charge, target != null))

func explosion(at: Vector3, radius: float, power: float, direct := false) -> void:
	var m := MeshInstance3D.new()
	m.mesh = orb_mesh()
	var mt := mat(SH_BLAST, {t = 0.0, energy = 2.3})
	m.material_override = mt
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.scale = Vector3.ONE * radius * 0.25
	m.rotation = Vector3(randf() * TAU, randf() * TAU, 0)
	_add(m, at)
	var time := lerpf(0.30, 0.48, power)
	var tw := m.create_tween().set_parallel()
	tw.tween_property(m, "scale", Vector3.ONE * radius * 0.92, time).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUINT)
	tw.tween_method(func(v: float) -> void: mt.set_shader_parameter("t", v), 0.0, 1.0, time)
	tw.chain().tween_callback(m.queue_free)
	fire_burst(at, radius * 0.75, int(lerpf(10, 24, power)), radius * 3.4, lerpf(0.45, 0.8, power))
	sparks(at, Vector3.UP, FIRE, int(lerpf(16, 60, power)), lerpf(7, 14, power), 90.0, lerpf(0.9, 1.5, power), lerpf(0.5, 0.9, power))
	ring(at, radius * 1.35, FIRE, lerpf(0.3, 0.45, power), 3.5)
	glow(at, Color(1.0, 0.75, 0.4), radius * 3.2, 0.16, 3.0)
	light(at + Vector3.UP * 0.6, Color(1.0, 0.55, 0.22), lerpf(7, 18, power), radius * 4.5, lerpf(0.35, 0.6, power), true)
	scorch(at, radius * 0.95)
	if power > 0.4: dust(Vector3(at.x, 0.3, at.z), Vector3.UP, 12, radius * 2.0, radius * 0.9, 1.1, true)
	add_shake(lerpf(0.18, 0.75, power) + (0.12 if direct else 0.0))

# ------------------------------------------------------------ столб огня
func pillar(p: FirePillar) -> void:
	var rune := MeshInstance3D.new()
	var half := Balance.PILLAR_RADIUS / 0.94
	rune.mesh = shared("plane2", func() -> PlaneMesh: var q := PlaneMesh.new(); q.size = Vector2(2, 2); return q)
	rune.scale = Vector3(half, 1, half)
	rune.position.y = 0.04
	var rm := mat(SH_RUNE, {fill = 0.0, alpha = 0.0})
	rune.material_override = rm
	rune.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.add_child(rune)
	var tw := rune.create_tween().set_parallel()
	tw.tween_method(func(v: float) -> void: rm.set_shader_parameter("fill", v), 0.0, 1.05, Balance.PILLAR_DELAY)
	tw.tween_method(func(v: float) -> void: rm.set_shader_parameter("alpha", v), 0.3, 1.0, 0.12)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.45, 0.15)
	l.light_energy = 0.0
	l.omni_range = 5.0
	l.position.y = 0.7
	p.add_child(l)
	l.create_tween().tween_property(l, "light_energy", 2.5, Balance.PILLAR_DELAY)
	# угли собираются к центру: видно, что сейчас рванёт
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 8.0
	pm.initial_velocity_min = 1.0
	pm.initial_velocity_max = 3.2
	pm.gravity = Vector3.ZERO
	pm.scale_min = 0.35
	pm.scale_max = 0.8
	pm.particle_flag_align_y = true
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_axis = Vector3.UP
	pm.emission_ring_radius = Balance.PILLAR_RADIUS
	pm.emission_ring_inner_radius = 0.2
	pm.emission_ring_height = 0.0
	var emb := particles(34, 0.5, quad(Vector2(0.05, 0.34)), spark_mat(FIRE), pm)
	p.add_child(emb)
	p.erupted.connect(func() -> void: _erupt(p, rune, rm, l, emb))

func _erupt(p: FirePillar, rune: MeshInstance3D, rm: ShaderMaterial, l: OmniLight3D, emb: GPUParticles3D) -> void:
	var r := Balance.PILLAR_RADIUS
	var at := p.global_position
	for k in 2:
		var c := MeshInstance3D.new()
		c.mesh = shared("pillar%d_%.2f" % [k, r], func() -> CylinderMesh:
			var q := CylinderMesh.new()
			q.top_radius = r * (0.70 if k == 0 else 0.42)
			q.bottom_radius = r * (0.92 if k == 0 else 0.6)
			q.height = 6.2 if k == 0 else 5.2
			q.radial_segments = 28
			q.rings = 12
			q.cap_top = false
			q.cap_bottom = false
			return q)
		c.position.y = 3.05 if k == 0 else 2.55
		var pmat := mat(SH_PILLAR, {life = 0.0, twist = 1.0 if k == 0 else -1.4, energy = 1.7 if k == 0 else 2.4})
		c.material_override = pmat
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.add_child(c)
		var tw := c.create_tween()
		tw.tween_method(func(v: float) -> void: pmat.set_shader_parameter("life", v), 0.0, 1.0, 0.85)
		tw.tween_callback(c.queue_free)
	fire_burst(at + Vector3.UP * 0.5, r * 0.8, 22, 9.0, 0.7, 6.0)
	sparks(at + Vector3.UP * 0.4, Vector3.UP, FIRE, 46, 15.0, 32.0, 1.3, 0.8)
	ring(at, r * 1.8, FIRE, 0.4, 3.0)
	glow(at + Vector3.UP * 1.2, Color(1.0, 0.6, 0.25), r * 3.6, 0.2, 1.1)
	scorch(at, r * 1.15)
	add_shake(0.38)
	emb.emitting = false
	l.shadow_enabled = true
	l.position.y = 1.6
	l.omni_range = 9.0
	l.light_energy = 13.0
	var lt := l.create_tween()
	lt.tween_property(l, "light_energy", 3.4, 0.45)
	lt.tween_interval(Balance.PILLAR_BURN_TIME - 0.6)
	lt.tween_property(l, "light_energy", 0.0, 0.4)
	# земля горит. Если огонь не пускает снаряды, он стоит стеной в рост мага, и это сразу видно
	var wall := Balance.FIRE_STOPS_BOLTS
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 12.0
	pm.initial_velocity_min = 1.3 if wall else 0.7
	pm.initial_velocity_max = 3.4 if wall else 2.0
	pm.gravity = Vector3(0, 1.2, 0)
	pm.scale_min = 0.6 if wall else 0.55
	pm.scale_max = 1.5 if wall else 1.25
	pm.angle_min = -30.0
	pm.angle_max = 30.0
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_axis = Vector3.UP
	pm.emission_ring_radius = r * 0.95
	pm.emission_ring_inner_radius = r * 0.55 if wall else 0.0
	pm.emission_ring_height = 0.05
	pm.scale_curve = shared("cv_ground", func() -> CurveTexture: return curve([Vector2(0, 0.4), Vector2(0.3, 1), Vector2(1, 0.5)])) as CurveTexture
	var f := particles(96 if wall else 46, 0.7 if wall else 0.6, quad(Vector2.ONE), fire_mat(1.5, 0.2), pm)
	f.position.y = 0.25
	p.add_child(f)
	var f2: GPUParticles3D = null
	if wall:
		# внутри круга огонь ниже, чтобы были видны те, кто в нём стоит
		var low := pm.duplicate() as ParticleProcessMaterial
		low.initial_velocity_max = 1.8
		low.scale_max = 1.0
		low.emission_ring_radius = r * 0.6
		low.emission_ring_inner_radius = 0.0
		f2 = particles(26, 0.6, quad(Vector2.ONE), fire_mat(1.5, 0.2), low)
		f2.position.y = 0.2
		p.add_child(f2)
	var rt := rune.create_tween()
	rm.set_shader_parameter("fill", 0.0)
	rt.tween_method(func(v: float) -> void: rm.set_shader_parameter("alpha", v), 0.8, 0.5, 0.35)
	rt.tween_interval(Balance.PILLAR_BURN_TIME - 0.55)
	rt.tween_callback(func() -> void:
		f.emitting = false
		if f2: f2.emitting = false)
	rt.tween_method(func(v: float) -> void: rm.set_shader_parameter("alpha", v), 0.5, 0.0, 0.3)
	rt.tween_callback(func() -> void: rune.visible = false)

# ------------------------------------------------------------ кулаки, сбитый каст
func punch_hit(at: Vector3, dir: Vector3, strong: bool) -> void:
	glow(at, Color(1.0, 0.92, 0.8), 1.5 if strong else 1.0, 0.12, 2.2)
	sparks(at, dir, Color(1.0, 0.85, 0.6), 16 if strong else 9, 9.0 if strong else 6.0, 45.0, 0.8, 0.28)
	dust(at, dir, 6 if strong else 4, 3.0, 0.7, 0.4)
	add_shake(0.26 if strong else 0.12)

func fizzle(at: Vector3, c: Color, k: float) -> void:
	sparks(at, Vector3.UP, c, int(12 + 26 * k), 5.5, 95.0, 1.0, 0.6, 5.0)
	dust(at, Vector3.UP, 7, 1.6, 0.9, 0.7, true)
	glow(at, c, 1.2 + k, 0.16, 2.0)
