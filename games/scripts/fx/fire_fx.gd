class_name FireFx
## Вид новых огненных скиллов: языки пламени, метка-полоса, волна огня, горящие ладони. Кирпичики попроще берёт из Fx.

const SH_STRIP := preload("res://assets/shaders/fire_strip.gdshader")
const SH_TONGUE := preload("res://assets/shaders/tongue.gdshader")
const SH_CRATER := preload("res://assets/shaders/meteor_mark.gdshader")
const SH_ROCK := preload("res://assets/shaders/rock.gdshader")
const SH_RING := preload("res://assets/shaders/ring_wave.gdshader")
const SH_WING := preload("res://assets/shaders/phoenix.gdshader")
const SH_FEATHER := preload("res://assets/shaders/feather.gdshader")
const HOT := Color(1.0, 0.72, 0.36)
const LAYER := 2                      ## слой для пламени: копоть ложится на всё в первом слое и чернила бы его снизу

## Огонь на ладонях, как у столба: кто колдует огнём, видно ещё до удара. Зовётся каждый кадр каста.
static func palms(m: Mage, on: bool) -> void:
	var v := m.visual()
	if v and on: for p in v.hand_fire: p.emitting = true

static func _plane() -> PlaneMesh:
	return Fx.shared("plane2", func() -> PlaneMesh: var q := PlaneMesh.new(); q.size = Vector2(2, 2); return q) as PlaneMesh

static func _node(mesh: Mesh, m: Material) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = m
	n.layers = LAYER
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n

## Языки пламени одной сеткой. spots: место каждого, x доля пути от середины до края (когда займётся), y рост, z ширина.
static func tongues(spots: Array, params := {}) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = Fx.quad(Vector2.ONE)
	mm.instance_count = spots.size()
	for i in spots.size():
		var at: Vector3 = spots[i][0]
		var how: Vector3 = spots[i][1]
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, at))
		mm.set_instance_custom_data(i, Color(randf(), how.x, how.y, how.z))
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.material_override = Fx.mat(SH_TONGUE, params)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.extra_cull_margin = 4.0
	n.layers = LAYER
	return n

## Где стоять языкам: вдоль полосы два ряда, в круге россыпью. Места относительно середины, у края огонь ниже: видно, где он кончается.
static func _spots(z: Burning, high: float, step := 0.30) -> Array:
	var out := []
	var mid := z.global_position
	if z.a.distance_to(z.b) < 0.05:
		for i in roundi(z.wide * z.wide * 8.0):
			var k := sqrt(randf_range(0.02, 1.0))
			var at := Vector3(sin(i * 2.4), 0, cos(i * 2.4)) * z.wide * k * 0.92
			out.append([at, Vector3(k, high * randf_range(0.70, 1.15) * lerpf(1.1, 0.7, k), randf_range(0.50, 0.80))])
		return out
	for end: Vector3 in [z.a, z.b]:
		var way := end - mid
		var far := way.length()
		if far < 0.05: continue
		var side := way.normalized().cross(Vector3.UP)
		var n := maxi(1, roundi(far / step))
		for i in n:
			for row in 2:
				var k := clampf((i + 0.5 + randf_range(-0.4, 0.4)) / n, 0.02, 0.98)
				var off := side * z.wide * (randf_range(0.05, 0.75) * (1.0 if row == 0 else -1.0))
				var h := high * randf_range(0.70, 1.15) * lerpf(1.0, 0.72, k * k)
				out.append([way * k + off, Vector3(k, h, randf_range(0.55, 0.85) * lerpf(1.0, 0.8, k))])
	return out

## Частицы, что рождаются по всей горящей земле.
static func _rising(z: Burning, n: int, life: float, mesh: Mesh, m: Material, up: Vector2, size: Vector2, sparks := false) -> GPUParticles3D:
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 14.0
	pm.initial_velocity_min = up.x
	pm.initial_velocity_max = up.y
	pm.gravity = Vector3(0, 1.0, 0)
	pm.scale_min = size.x
	pm.scale_max = size.y
	pm.particle_flag_align_y = sparks
	var p := Fx.particles(n, life, mesh, m, pm)
	p.layers = LAYER
	_fit(p, z)
	z.add_child(p)
	return p

## Разложить частицы по всей горящей земле: по полосе или по кругу.
static func _fit(p: GPUParticles3D, z: Burning) -> void:
	var pm := p.process_material as ParticleProcessMaterial
	var long := z.a.distance_to(z.b)
	if long < 0.05:
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
		pm.emission_ring_axis = Vector3.UP
		pm.emission_ring_radius = z.wide * 0.92
		pm.emission_ring_inner_radius = 0.0
		pm.emission_ring_height = 0.05
	else:
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.emission_box_extents = Vector3(long * 0.5, 0.04, z.wide * 0.7)
	p.basis = _turned(z)
	p.position = (z.a + z.b) * 0.5 - z.global_position + Vector3.UP * 0.2

## Ось X вдоль полосы.
static func _turned(z: Burning) -> Basis:
	var way := Field.flat(z.b - z.a)
	if way.length() < 0.05: return Basis.IDENTITY
	way = way.normalized()
	return Basis(way, Vector3.UP, way.cross(Vector3.UP))

static func _scorch(z: Burning) -> void:
	var d := Decal.new()
	d.texture_albedo = Fx.SCORCH
	d.size = Vector3(z.a.distance_to(z.b) + z.wide * 2.0, 0.8, z.wide * 3.4)
	d.basis = _turned(z)
	d.upper_fade = 0.02
	d.lower_fade = 0.02
	d.cull_mask = 1
	Fx._add(d, Field.flat((z.a + z.b) * 0.5))
	var tw := d.create_tween()
	tw.tween_interval(z.burn + 5.0)
	tw.tween_property(d, "albedo_mix", 0.0, 3.0)
	tw.tween_callback(d.queue_free)

static func _lamp(z: Node3D, at: Vector3, reach: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.48, 0.17)
	l.light_energy = 0.0
	l.omni_range = reach
	l.position = at
	z.add_child(l)
	return l

## Всё, что горит на земле, живёт одинаково: языки встают и опадают, свет дрожит, от холода идёт пар, порыв срывает волну.
## spots: если языки уже расставлены.
static func _blaze(z: Burning, high: float, n: int, rim: ShaderMaterial, lamps: Array[OmniLight3D], bright: float, spots := []) -> Array[ShaderMaterial]:
	var fire: Array[ShaderMaterial] = []
	var puffs: Array[GPUParticles3D] = []
	var st := {fade = 1.0, t = 0.0, flash = 0.0, steam = 0.0}
	z.flared.connect(func() -> void:
		var all := tongues(spots if spots else _spots(z, high), {spread = maxf(z.spread, 0.12), now = 0.0})
		z.add_child(all)
		fire.append(all.material_override as ShaderMaterial)
		puffs.append(_rising(z, n, 0.65, Fx.quad(Vector2.ONE), Fx.fire_mat(1.2, 0.2), Vector2(0.5, 1.5) * high, Vector2(0.45, 1.0)))
		puffs.append(_rising(z, 18, 0.95, Fx.quad(Vector2(0.05, 0.34)), Fx.spark_mat(Fx.FIRE), Vector2(1.4, 4.2), Vector2(0.5, 1.1), true))
		st.flash = 1.0)
	z.scorched.connect(func(m: Fighter) -> void: _singe(m))
	z.fanned.connect(func(dir: Vector3) -> void: _wave(z, dir))
	z.hissed.connect(func(k: float) -> void:
		st.steam += k
		if st.steam < 0.2: return
		st.steam = 0.0
		for i in 3: IceFx.mist(z.a.lerp(z.b, randf()) + Vector3.UP * 0.5, 0.7, 4, 0.8, Color(0.8, 0.85, 0.9), 0.20))
	var tick := Fx.Ticker.new()
	tick.each = func(dt: float) -> void:
		if z.age < z.wait: return
		st.t += dt
		st.fade = move_toward(st.fade, clampf(z.left() / 0.45, 0.0, 1.0), dt * 3.5)
		st.flash = maxf(0.0, st.flash - dt * 2.8)
		for m in fire: m.set_shader_parameter("now", z.age - z.wait); m.set_shader_parameter("fade", st.fade)
		if rim: rim.set_shader_parameter("mark" if rim.shader == SH_CRATER else "alpha", 0.55 * st.fade)
		for i in lamps.size(): lamps[i].light_energy = st.fade * bright * (2.6 + 5.5 * st.flash + 0.35 * sin(st.t * (17.0 + 6.0 * i)) + 0.2 * sin(st.t * 31.0))
		if z.left() < 0.3: for q in puffs: q.emitting = false
	z.add_child(tick)
	return fire

# ------------------------------------------------------------ стена огня
static func wall(z: Burning) -> void:
	var half := Vector2(z.a.distance_to(z.b) * 0.5, z.wide)
	var mid := z.global_position
	var center := (z.a + z.b) * 0.5
	var mark := Fx.mat(SH_STRIP, {half_size = half, mid = (mid - center).dot((z.b - z.a).normalized()), fill = 0.0, alpha = 0.0})
	var line := _node(_plane(), mark)
	line.basis = _turned(z) * Basis.from_scale(Vector3(half.x + 0.12, 1.0, half.y + 0.12))
	line.position = center - mid + Vector3.UP * 0.045
	z.add_child(line)
	line.create_tween().tween_method(func(v: float) -> void: mark.set_shader_parameter("alpha", v), 0.3, 1.0, 0.12)
	var pre := _rising(z, 30, 0.5, Fx.quad(Vector2(0.05, 0.34)), Fx.spark_mat(Fx.FIRE), Vector2(0.8, 2.6), Vector2(0.35, 0.8), true)
	var lamps: Array[OmniLight3D] = []
	for k: float in [-0.5, 0.5]: lamps.append(_lamp(z, center - mid + (z.b - z.a) * 0.5 * k + Vector3.UP * 0.9, 5.0))
	_blaze(z, 1.75, 44, mark, lamps, 1.0)
	z.flared.connect(func() -> void:
		mark.set_shader_parameter("fill", 0.0)
		pre.emitting = false
		_run_fire(z)
		_scorch(z)
		Fx.add_shake(0.20))
	var tick := Fx.Ticker.new()
	tick.each = func(_dt: float) -> void:
		if z.age >= z.wait: return
		mark.set_shader_parameter("fill", 1.05 * z.age / z.wait)
		for l in lamps: l.light_energy = 1.6 * z.age / z.wait
	z.add_child(tick)

## Земля горит сама по себе: после метеора. Обод показывает, где жжёт.
static func ground(z: Burning) -> void:
	var rim := Fx.mat(SH_CRATER, {radius = z.wide, mark = 0.0, cracks = 0.0})
	var disk := _node(_plane(), rim)
	disk.scale = Vector3(z.wide + 0.15, 1.0, z.wide + 0.15)
	disk.position.y = 0.05
	z.add_child(disk)
	_blaze(z, 1.15, 30, rim, [_lamp(z, Vector3.UP * 0.9, 5.5)], 1.0)

## Звук, который живёт вместе с узлом: каст сбили, и он оборвался.
static func voice(n: Node3D, what: String, vol := 0.0, pitch := 1.0) -> void:
	var p := Sfx.loop(what, n, vol)
	p.pitch_scale = pitch
	if DisplayServer.get_name() != "headless": p.play()

## Звуки горящей полосы: вспыхнула, гудит, обожгла, понеслась волной, зашипела от холода.
static func hear(z: Burning, start: String, loop: String, vol := -6.0) -> void:
	z.flared.connect(func() -> void:
		if start != "": Sfx.play(start, z.global_position)
		var l := Sfx.loop(loop, z)
		var loud := db_to_linear(vol)
		var st := {k = 0.0}
		var tick := Fx.Ticker.new()
		tick.each = func(dt: float) -> void:
			st.k = move_toward(st.k, clampf(z.left() / 0.5, 0.0, 1.0), dt * 4.0)
			l.volume_linear = loud * st.k
		z.add_child(tick))
	z.scorched.connect(func(m: Fighter) -> void: Sfx.play("flame_start", m.chest(), -3.0, 1.35))
	z.fanned.connect(func(dir: Vector3) -> void: Sfx.play("pillar_burst", z.global_position + dir, -4.0, 1.25))
	var hiss := {k = 0.0}
	z.hissed.connect(func(k: float) -> void:
		hiss.k += k
		if hiss.k > 0.2: hiss.k = 0.0; Sfx.play("fizzle", z.global_position, -7.0, 1.2))

## Огонь бежит от середины к обоим краям.
static func _run_fire(z: Burning) -> void:
	var mid := z.global_position
	var ends := [z.a, z.b]
	Fx.light(mid + Vector3.UP, HOT, 7.0, 6.0, 0.35)
	for i in 4:
		var k := i / 3.0
		z.get_tree().create_timer(maxf(0.01, z.spread * k), false).timeout.connect(func() -> void:
			if Fx.world == null: return
			for end: Vector3 in (ends if i > 0 else [mid]):
				var at := mid.lerp(end, k * 0.92)
				Fx.fire_burst(at + Vector3.UP * 0.6, 0.75, 7, 4.2, 0.5, 4.0)
				Fx.sparks(at + Vector3.UP * 0.3, Vector3.UP, Fx.FIRE, 9, 9.0, 30.0, 1.1, 0.55))

## Кого-то обожгло: вспышка на нём самом.
static func _singe(m: Fighter) -> void:
	var at := m.chest()
	Fx.fire_burst(at, 0.55, 9, 3.4, 0.45, 3.0)
	Fx.sparks(at, Vector3.UP, Fx.FIRE, 14, 7.0, 80.0, 1.0, 0.45)
	Fx.glow(at, HOT, 1.9, 0.16, 2.2)

## Порыв сорвал огонь: гребень языков несётся по ветру и опадает.
static func _wave(z: Burning, dir: Vector3) -> void:
	var time := Balance.FAN_WAVE_LENGTH / Balance.FAN_SPEED
	var root := Node3D.new()
	Fx._add(root, z.global_position)
	var spots := _spots(z, 1.55, 0.34)
	for q: Array in spots: q[1].x = 0.0
	var crest := tongues(spots, {lean = dir * 1.1, leap = 0.5, now = 0.0, energy = 2.3})
	root.add_child(crest)
	var m := crest.material_override as ShaderMaterial
	var tw := root.create_tween().set_parallel()
	tw.tween_property(root, "position", z.global_position + dir * Balance.FAN_WAVE_LENGTH, time)
	tw.tween_method(func(v: float) -> void: m.set_shader_parameter("now", v), 0.03, time + 0.3, time + 0.27)
	tw.tween_method(func(v: float) -> void: m.set_shader_parameter("fade", v), 1.0, 0.0, 0.26).set_delay(time * 0.85)
	tw.chain().tween_callback(root.queue_free)
	var from := z.a
	var to := z.b
	var wide := z.wide
	var n := maxi(1, roundi(from.distance_to(to) / 1.8))
	for step in 3:
		z.get_tree().create_timer(0.01 + time * step / 3.0, false).timeout.connect(func() -> void:
			if Fx.world == null: return
			for i in n:
				var at := from.lerp(to, (i + 0.5) / n) + dir * Balance.FAN_WAVE_LENGTH * (step + 0.6) / 3.0
				Fx.fire_burst(at + Vector3.UP * 0.45, maxf(0.8, wide * 0.8), 5, 4.0, 0.42, 2.5))
	Fx.light(z.global_position + dir * 2.0 + Vector3.UP, Fx.FIRE, 9.0, 8.0, 0.5)
	Fx.add_shake(0.28)

# ------------------------------------------------------------ метеор
## Точка огня над ладонями: разгорается, пока держат руки, потом уходит в небо или рассыпается.
class Star extends Node3D:
	var size := 1.0
	var _k := 0.0
	var _orb: MeshInstance3D
	var _glow: MeshInstance3D
	var _pull: GPUParticles3D
	var _lamp: OmniLight3D

	func grow(at: Vector3, k: float) -> void:
		_k = k
		global_position = at
		var r := lerpf(0.05, 0.34, pow(k, 1.4)) * size * (1.0 + 0.06 * sin(k * 60.0))
		_orb.scale = Vector3.ONE * r
		(_orb.material_override as ShaderMaterial).set_shader_parameter("power", k)
		_glow.scale = Vector3.ONE * r * 8.0
		(_glow.material_override as ShaderMaterial).set_shader_parameter("energy", lerpf(0.8, 1.9, k))
		_lamp.light_energy = lerpf(0.6, 6.0, k * k)

	func leave(to: Vector3) -> void:
		_pull.emitting = false
		Fx.glow(global_position, HOT, 3.4 * size, 0.20, 2.6)
		Fx.sparks(global_position, to - global_position, Fx.FIRE, 22, 13.0, 18.0, 1.4, 0.45, 0.0)
		var tw := create_tween().set_parallel()
		tw.tween_property(self, "global_position", to, 0.42).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(_lamp, "light_energy", 0.0, 0.42)
		tw.chain().tween_callback(queue_free)

	func scatter() -> void:
		Fx.fizzle(global_position, Fx.FIRE, 0.4 + _k)
		queue_free()

static func star(m: Mage) -> Star:
	var s := Star.new()
	s.size = m.size(Spells.School.FIRE)
	s._orb = _node(Fx.orb_mesh(), Fx.mat(Fx.SH_ORB, {power = 0.0}))
	s._glow = _node(Fx.quad(Vector2.ONE), Fx.mat(Fx.SH_GLOW, {color = Fx.FIRE, energy = 0.8}))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE_SURFACE
	pm.emission_sphere_radius = 1.15
	pm.spread = 180.0
	pm.initial_velocity_max = 0.0
	pm.gravity = Vector3.ZERO
	pm.radial_accel_min = -9.0
	pm.radial_accel_max = -6.0
	pm.scale_min = 0.35
	pm.scale_max = 0.8
	pm.particle_flag_align_y = true
	s._pull = Fx.particles(26, 0.45, Fx.quad(Vector2(0.05, 0.34)), Fx.spark_mat(Fx.FIRE), pm)
	s._pull.local_coords = true
	s._lamp = OmniLight3D.new()
	s._lamp.light_color = Color(1.0, 0.52, 0.2)
	s._lamp.omni_range = 6.0
	for n: Node3D in [s._orb, s._glow, s._pull, s._lamp]: s.add_child(n)
	Fx._add(s, m.chest() + Vector3.UP * 1.2)
	s.grow(m.chest() + Vector3.UP * 1.2, 0.0)
	return s

## Гранёная глыба радиусом около единицы.
static func _rock(seed_ := 0) -> ArrayMesh:
	return Fx.shared("rock%d" % seed_, func() -> ArrayMesh:
		var rng := RandomNumberGenerator.new()
		rng.seed = 40 + seed_
		var ball := SphereMesh.new()
		ball.radial_segments = 8
		ball.rings = 4
		ball.radius = 1.0
		ball.height = 2.0
		var all := ball.get_mesh_arrays()
		var pts: PackedVector3Array = all[Mesh.ARRAY_VERTEX]
		var moved := {}
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_smooth_group(-1)
		for i: int in all[Mesh.ARRAY_INDEX]:
			var key := pts[i].snappedf(0.01)
			if not moved.has(key): moved[key] = pts[i] * rng.randf_range(0.74, 1.16) + Vector3(rng.randf_range(-0.1, 0.1), rng.randf_range(-0.1, 0.1), rng.randf_range(-0.1, 0.1))
			st.add_vertex(moved[key])
		st.generate_normals()
		return st.commit()) as ArrayMesh

## Камни разлетаются от удара: крупные, раскалённые, с искрами следом.
static func rubble(at: Vector3, n: int, speed: float, size: float, life := 0.95) -> void:
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 62.0
	pm.initial_velocity_min = speed * 0.45
	pm.initial_velocity_max = speed
	pm.gravity = Vector3(0, -20.0, 0)
	pm.scale_min = size * 0.35
	pm.scale_max = size
	pm.angular_velocity_min = -400.0
	pm.angular_velocity_max = 400.0
	pm.particle_flag_rotate_y = true
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.5
	pm.scale_curve = Fx.shared("cv_shard", func() -> CurveTexture: return Fx.curve([Vector2(0, 1), Vector2(0.75, 0.9), Vector2(1, 0)])) as CurveTexture
	var p := Fx.particles(n, life, _rock(1), Fx.shared("rubble", func() -> ShaderMaterial: return Fx.mat(SH_ROCK, {heat = 0.8, ahead = Vector3.DOWN})) as ShaderMaterial, pm)
	p.one_shot = true
	p.explosiveness = 1.0
	p.randomness = 0.5
	Fx._add(p, at)
	p.emitting = true
	Fx._die(p, life + 0.3)

static func meteor(z: MeteorFall) -> void:
	var r := z.radius
	var k := r / Balance.METEOR_RADIUS
	var mark := Fx.mat(SH_CRATER, {radius = r, t = 0.0, mark = 0.0, cracks = 1.0, seed = randf()})
	var disk := _node(_plane(), mark)
	disk.scale = Vector3(r + 0.15, 1.0, r + 0.15)
	disk.position.y = 0.045
	z.add_child(disk)
	disk.create_tween().tween_method(func(v: float) -> void: mark.set_shader_parameter("mark", v), 0.3, 1.0, 0.12)
	var way := (z.global_position - z.from).normalized()
	var body := Node3D.new()
	z.add_child(body)
	body.global_position = z.from
	var stone := _node(_rock(), Fx.mat(SH_ROCK, {ahead = way}))
	stone.scale = Vector3.ONE * 0.80 * k
	body.add_child(stone)
	# хвост: два конуса пламени назад по пути и живой огонь за ними
	var back := Basis(Quaternion(Vector3.UP, -way))
	for i in 2:
		var c := _node(Fx.shared("comet%d" % i, func() -> CylinderMesh:
			var q := CylinderMesh.new()
			q.top_radius = [0.20, 0.08][i]
			q.bottom_radius = [1.10, 0.80][i]
			q.height = [5.2, 3.8][i]
			q.radial_segments = 20
			q.rings = 10
			q.cap_top = false
			q.cap_bottom = false
			return q) as CylinderMesh, Fx.mat(Fx.SH_PILLAR, {life = 0.20, twist = [1.0, -1.4][i], energy = [1.0, 1.4][i]}))
		c.basis = back * Basis.from_scale(Vector3.ONE * k)
		c.position = -way * [2.7, 2.0][i] * k
		body.add_child(c)
	var g := _node(Fx.quad(Vector2.ONE), Fx.mat(Fx.SH_GLOW, {color = Fx.FIRE, energy = 0.7}))
	g.scale = Vector3.ONE * 5.0 * k
	body.add_child(g)
	var pm := ParticleProcessMaterial.new()
	pm.direction = -way
	pm.spread = 16.0
	pm.initial_velocity_min = 1.0
	pm.initial_velocity_max = 5.0
	pm.gravity = Vector3(0, 1.5, 0)
	pm.scale_min = 0.7 * k
	pm.scale_max = 1.6 * k
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.6 * k
	pm.scale_curve = Fx.shared("cv_trail", func() -> CurveTexture: return Fx.curve([Vector2(0, 1), Vector2(1, 0.25)])) as CurveTexture
	var trail := Fx.particles(60, 0.5, Fx.quad(Vector2.ONE), Fx.fire_mat(1.2, 0.25), pm)
	var em := pm.duplicate() as ParticleProcessMaterial
	em.spread = 40.0
	em.gravity = Vector3(0, -3, 0)
	em.scale_min = 0.6
	em.scale_max = 1.3
	em.particle_flag_align_y = true
	var emb := Fx.particles(30, 0.6, Fx.quad(Vector2(0.05, 0.34)), Fx.spark_mat(Fx.FIRE), em)
	for p in [trail, emb]:
		p.visibility_aabb = AABB(Vector3(-30, -15, -30), Vector3(60, 30, 60))
		body.add_child(p)
	var lamp := _lamp(body, Vector3.ZERO, 12.0)
	var goal := z.global_position + Vector3.UP * 0.35
	var axis := way.cross(Vector3.UP).normalized() if absf(way.y) < 0.99 else Vector3.RIGHT
	var tick := Fx.Ticker.new()
	tick.each = func(dt: float) -> void:
		if z.down: return
		var u := clampf(z.age / z.fall, 0.0, 1.0)
		mark.set_shader_parameter("t", u)
		body.global_position = z.from.lerp(goal, pow(u, 1.2))
		stone.rotate(axis, -dt * 8.0)
		lamp.light_energy = lerpf(2.0, 11.0, u * u)
	z.add_child(tick)
	z.landed.connect(func() -> void:
		tick.set_process(false)
		tick.queue_free()
		for q: GPUParticles3D in [trail, emb]:
			var was := q.global_position
			body.remove_child(q)
			Fx._add(q, was)
			q.emitting = false
			Fx._die(q, 0.9)
		body.queue_free()
		_crash(z, mark))

## Удар: купол, венец языков наружу, камни, волна по земле. Трещины остаются и остывают.
static func _crash(z: MeteorFall, mark: ShaderMaterial) -> void:
	var r := z.radius
	var here := z.global_position
	mark.set_shader_parameter("t", 1.0)
	mark.set_shader_parameter("mark", 0.0)
	var cool := z.create_tween()
	cool.tween_method(func(v: float) -> void: mark.set_shader_parameter("cracks", v), 1.0, 0.0, 2.8).set_ease(Tween.EASE_IN_OUT)
	Fx.explosion(here + Vector3.UP * 0.45, r, 1.0, true)
	var spots := []
	for i in 34:
		var a := TAU * (i + randf_range(-0.3, 0.3)) / 34.0
		var ring := i % 2
		spots.append([Vector3(sin(a), 0, cos(a)) * r * [0.34, 0.62][ring] * randf_range(0.9, 1.1), Vector3([0.0, 1.0][ring], r * [1.05, 0.66][ring] * randf_range(0.75, 1.15), r * 0.42 * randf_range(0.8, 1.2))])
	var crown := tongues(spots, {spread = 0.07, now = 0.0, leap = 0.9, burst = r * 0.55, center = here, energy = 1.6})
	Fx._add(crown, here)
	var m := crown.material_override as ShaderMaterial
	var tw := crown.create_tween().set_parallel()
	tw.tween_method(func(v: float) -> void: m.set_shader_parameter("now", v), 0.02, 0.75, 0.73)
	tw.tween_method(func(v: float) -> void: m.set_shader_parameter("fade", v), 1.0, 0.0, 0.50).set_delay(0.20)
	tw.chain().tween_callback(crown.queue_free)
	rubble(here + Vector3.UP * 0.4, 18, 11.0, 0.30)
	Fx.sparks(here + Vector3.UP * 0.4, Vector3.UP, Fx.FIRE, 60, 19.0, 60.0, 1.8, 1.0, 12.0)
	Fx.light(here + Vector3.UP * 1.6, HOT, 16.0, r * 5.0, 0.8)
	Fx.scorch(here, r * 1.15, 12.0)
	Fx.add_shake(1.0)
	Fx.hit_stop(0.09)

# ------------------------------------------------------------ огненное кольцо
## Ряды языков, что побегут наружу: сколько их, где стоят сначала, рост и ширина.
const CREST := [[56, 1.4, 1.95, 1.05], [42, 0.95, 1.30, 0.90], [30, 0.45, 0.75, 0.75]]

static func fire_ring(z: RingWave) -> void:
	var r := z.radius
	var mark := Fx.mat(SH_RING, {radius = r, pull = 0.0, front = -1.0})
	var disk := _node(_plane(), mark)
	disk.scale = Vector3(r + 0.4, 1.0, r + 0.4)
	disk.position.y = 0.05
	z.add_child(disk)
	# искры со всех сторон летят к нему по земле
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_axis = Vector3.UP
	pm.emission_ring_radius = minf(3.4, r)
	pm.emission_ring_inner_radius = 1.6
	pm.emission_ring_height = 0.9
	pm.gravity = Vector3.ZERO
	pm.initial_velocity_max = 0.0
	pm.radial_accel_min = -46.0
	pm.radial_accel_max = -30.0
	pm.scale_min = 0.6
	pm.scale_max = 1.3
	pm.particle_flag_align_y = true
	var pull := Fx.particles(56, 0.34, Fx.quad(Vector2(0.06, 0.42)), Fx.spark_mat(Fx.FIRE), pm)
	pull.local_coords = true
	pull.position.y = 0.55
	z.add_child(pull)
	var nest := []
	for i in 14: nest.append([Vector3(sin(i * TAU / 14), 0, cos(i * TAU / 14)) * randf_range(0.45, 0.75), Vector3(0, randf_range(0.7, 1.15), randf_range(0.45, 0.65))])
	var cocoon := tongues(nest, {fade = 0.0, burst = -0.35, center = z.position})
	z.add_child(cocoon)
	var near := cocoon.material_override as ShaderMaterial
	var lamp := _lamp(z, Vector3.UP * 0.8, 5.0)
	var waves: Array[ShaderMaterial] = []
	var st := {fade = 1.0, late = 0.0, pull = 0.0}
	z.burst.connect(func() -> void:
		pull.emitting = false
		cocoon.queue_free()
		near = null
		for q: Array in CREST:
			var spots := []
			for i: int in q[0]:
				var a: float = TAU * (i + randf_range(-0.35, 0.35)) / q[0]
				spots.append([Vector3(sin(a), 0, cos(a)) * q[1], Vector3(0, q[2] * randf_range(0.75, 1.2), q[3] * randf_range(0.85, 1.2))])
			var n := tongues(spots, {center = z.global_position, burst = -0.22, energy = 1.55, leap = 0.5, now = 0.03, run = -q[1]})
			n.extra_cull_margin = r + 2.0
			z.add_child(n)
			waves.append(n.material_override as ShaderMaterial)
		_ring_out(z))
	z.caught.connect(func(m: Fighter) -> void:
		_singe(m)
		if not st.has("hit"): st.hit = true; Fx.hit_stop(0.05))
	z.pierced.connect(func(at: Vector3) -> void: IceGroundFx.steam(Field.flat(at) + Vector3.UP * 0.6, 0.9, 12, 0.8); Sfx.play("ice_hiss", at, -3.0))
	z.dropped.connect(func() -> void:
		pull.emitting = false
		Fx.fizzle(z.global_position + Vector3.UP * 0.7, Fx.FIRE, 0.6))
	var tick := Fx.Ticker.new()
	tick.each = func(dt: float) -> void:
		var alive := z.is_in_group("fields")
		if z.front < 0.0:
			st.pull = clampf(z.age / z.wait, 0.0, 1.0) if alive else st.pull
			if not alive: st.fade = maxf(0.0, st.fade - dt * 5.0)
			mark.set_shader_parameter("pull", st.pull)
			mark.set_shader_parameter("fade", st.fade * minf(1.0, z.age / 0.08))
			near.set_shader_parameter("fade", st.pull * st.fade)
			near.set_shader_parameter("center", z.global_position)
			lamp.light_energy = 5.0 * st.pull * st.pull * st.fade
			return
		# вал рисуем между тиками физики ровно, а у края он вспыхивает и гаснет
		if not alive: st.fade = maxf(0.0, st.fade - dt * 4.0); st.late += dt
		st.run = maxf(st.get("run", 0.0) + Balance.FIRERING_SPEED * dt, z.front - 0.15) if alive else z.radius
		st.run = minf(st.run, z.front + 0.15)
		mark.set_shader_parameter("front", maxf(0.01, st.run + st.late * 2.0))
		mark.set_shader_parameter("fade", clampf(1.0 - st.late * 1.3, 0.0, 1.0))
		if not z.holes.is_empty():
			var all := PackedVector2Array(z.holes)
			all.resize(8)
			for m: ShaderMaterial in waves + [mark]: m.set_shader_parameter("holes", all); m.set_shader_parameter("hole_n", z.holes.size())
		for i in waves.size():
			waves[i].set_shader_parameter("run", st.run + st.late * 3.0 - CREST[i][1] - [0.15, 0.75, 1.35][i])
			waves[i].set_shader_parameter("now", z.age)
			waves[i].set_shader_parameter("fade", st.fade)
		lamp.omni_range = 5.0 + st.run
		lamp.light_energy = lerpf(8.0, 5.0, st.run / z.radius) * st.fade
	z.add_child(tick)

## Вал пошёл: хлопок у самых ног, волна пыли, и по пути трижды взлетают клубы огня.
static func _ring_out(z: RingWave) -> void:
	var here := z.global_position
	var r := z.radius
	Fx.glow(here + Vector3.UP * 0.9, HOT, 4.0, 0.16, 1.7)
	Fx.sparks(here + Vector3.UP * 0.5, Vector3.UP, Fx.FIRE, 44, 15.0, 88.0, 1.5, 0.5, 6.0)
	Fx.dust(here + Vector3.UP * 0.15, Vector3.UP, 12, 5.0, 1.1, 0.6)
	Fx.scorch(here, 1.7, 7.0)
	Fx.add_shake(0.40)
	for step in 3:
		var far: float = r * [0.30, 0.62, 0.94][step]
		z.get_tree().create_timer(maxf(0.01, far / Balance.FIRERING_SPEED), false).timeout.connect(func() -> void:
			if Fx.world == null: return
			var n := 5 + step * 2
			var turn := randf() * TAU
			for i in n: Fx.fire_burst(here + Vector3(sin(turn + TAU * i / n), 0, cos(turn + TAU * i / n)) * far + Vector3.UP * 0.4, 0.8, 4, 3.6, 0.40, 2.6))

# ------------------------------------------------------------ жар феникса
## Огненные крылья за спиной. Раскрываются, в полёте складываются назад, под конец снова раскрываются и рассыпаются перьями.
class Bird extends Node3D:
	var mage: Mage
	var _wings: ShaderMaterial
	var _stream: GPUParticles3D           ## пламя, что срывается с него в полёте
	var _lamp: OmniLight3D
	var _open := 0.0
	var _swept := 0.0
	var _tail := 0.0
	var _fade := 1.0
	var _flies := false
	var _over := false

	func fly() -> void: _flies = true
	func land() -> void: _flies = false; _let_go()
	func scatter() -> void:
		Fx.fizzle(mage.chest(), Fx.FIRE, 0.5)
		_fade = minf(_fade, 0.45)
		_let_go()
	## Догорают там, где их бросили: маг тут же разворачивается, и крылья крутило бы вместе с ним.
	func _let_go() -> void:
		if _over: return
		_over = true
		var was := global_transform
		get_parent().remove_child(self)
		Fx._add(self, was.origin)
		global_transform = was

	func _process(dt: float) -> void:
		_open = minf(1.0, _open + dt / (0.10 if _over else 0.15))
		_swept = move_toward(_swept, 1.0 if _flies else 0.0, dt * (16.0 if _flies else 11.0))
		_tail = move_toward(_tail, 1.0 if _flies else 0.0, dt * (9.0 if _flies else 5.0))
		if _over: _fade -= dt * 2.6
		if _fade <= 0.0: queue_free(); return
		_wings.set_shader_parameter("open", 1.0 - pow(1.0 - _open, 2.0))
		_wings.set_shader_parameter("swept", _swept)
		_wings.set_shader_parameter("tail", _tail)
		_wings.set_shader_parameter("fade", _fade)
		_stream.emitting = _flies
		_lamp.light_energy = lerpf(2.0, 7.0, _swept) * _open * _fade

## Перья: по восемь в крыле и пять в хвосте. Каждое это полоска из восьми звеньев, ставит их шейдер.
static func _feathers() -> ArrayMesh:
	return Fx.shared("phoenix", func() -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var all := []
		for i in 8:
			for side in 2: all.append([[0.34, 0.56, 0.78, 1.00, 1.20, 1.40, 1.60, 1.82][i], [0.85, 1.02, 1.20, 1.36, 1.48, 1.54, 1.46, 1.20][i], side, i / 7.0, 0.0])
		for i in 5: all.append([absf(i - 2) * 0.16, [1.35, 1.75, 2.10, 1.75, 1.35][i], 1 if i > 2 else 0, 0.0, 1.0])
		for i in all.size():
			var q: Array = all[i]
			for k in 8:
				for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
					st.set_uv(Vector2(c.x, (k + c.y) / 8.0))
					st.set_uv2(Vector2(q[0], q[1]))
					st.set_color(Color(q[2], q[3], q[4], fmod(i * 0.618, 1.0)))
					st.add_vertex(Vector3(c.x - 0.5, 0, -(k + c.y) / 8.0))
		return st.commit()) as ArrayMesh

static func bird(m: Mage) -> Bird:
	var b := Bird.new()
	b.mage = m
	b._wings = Fx.mat(SH_WING, {open = 0.0})
	var w := _node(_feathers(), b._wings)
	w.custom_aabb = AABB(Vector3(-2.5, -2, -2.5), Vector3(5, 4, 5))
	w.position.y = 1.36
	b.add_child(w)
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.FORWARD
	pm.spread = 24.0
	pm.initial_velocity_min = 0.5
	pm.initial_velocity_max = 3.0
	pm.gravity = Vector3(0, 1.6, 0)
	pm.scale_min = 0.55
	pm.scale_max = 1.25
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(0.24, 0.45, 0.5)
	pm.scale_curve = Fx.shared("cv_trail", func() -> CurveTexture: return Fx.curve([Vector2(0, 1), Vector2(1, 0.25)])) as CurveTexture
	b._stream = Fx.particles(48, 0.34, Fx.quad(Vector2.ONE), Fx.fire_mat(1.1, 0.2), pm)
	b._stream.layers = LAYER
	b._stream.position = Vector3(0, 0.95, -0.35)
	b._stream.emitting = false
	b._stream.visibility_aabb = AABB(Vector3(-12, -3, -12), Vector3(24, 6, 24))
	b.add_child(b._stream)
	b._lamp = _lamp(b, Vector3(0, 1.6, -0.3), 6.5)
	b.scale = Vector3.ONE * m.size(Spells.School.FIRE)
	var v := m.visual()
	(v.tilt if v else m as Node3D).add_child(b)
	b._process(0.0)
	return b

## Горящий след: языки встают там, где он уже пролетел. far: сколько он собирался пролететь, time за сколько.
static func trail(z: Burning, way: Vector3, far: float, time: float) -> void:
	var spots := []
	var side := way.cross(Vector3.UP)
	var n := roundi(far / 0.24)
	for i in n:
		for row in 2:
			var k := (i + randf()) / n
			spots.append([way * far * k + side * z.wide * randf_range(0.05, 0.8) * (1.0 if row == 0 else -1.0), Vector3(k, randf_range(0.55, 1.0), randf_range(0.42, 0.68))])
	z.spread = 0.0
	var rim := Fx.mat(SH_STRIP, {half_size = Vector2(z.wide, z.wide), fill = 0.0, alpha = 0.0})
	var line := _node(_plane(), rim)
	z.add_child(line)
	var lamps: Array[OmniLight3D] = [_lamp(z, Vector3.UP * 0.8, 5.0)]
	var fire := _blaze(z, 0.9, 34, rim, lamps, 0.7, spots)
	var tick := Fx.Ticker.new()
	tick.each = func(_dt: float) -> void:
		var long := z.a.distance_to(z.b)
		for m in fire: m.set_shader_parameter("spread", time); m.set_shader_parameter("upto", long / far)
		var half := Vector2(long * 0.5 + z.wide, z.wide)
		rim.set_shader_parameter("half_size", half)
		line.basis = _turned(z) * Basis.from_scale(Vector3(half.x + 0.12, 1.0, half.y + 0.12))
		line.position = (z.a + z.b) * 0.5 - z.global_position + Vector3.UP * 0.045
		lamps[0].position = (z.a + z.b) * 0.5 - z.global_position + Vector3.UP * 0.8
		for p in z.get_children(): if p is GPUParticles3D: _fit(p, z)
		if z.age > time + 0.1: tick.queue_free()
	z.add_child(tick)

## Перья, что остались висеть за ним: медленно опускаются, кружатся и догорают.
static func plumes(from: Vector3, to: Vector3, n: int) -> void:
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 70.0
	pm.initial_velocity_min = 0.8
	pm.initial_velocity_max = 2.8
	pm.damping_min = 2.0
	pm.damping_max = 3.5
	pm.gravity = Vector3(0, -0.9, 0)
	pm.scale_min = 0.6
	pm.scale_max = 1.25
	pm.particle_flag_rotate_y = true
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	pm.angular_velocity_min = -160.0
	pm.angular_velocity_max = 160.0
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(0.45, 0.45, maxf(0.2, from.distance_to(to) * 0.5))
	var p := Fx.particles(n, 1.35, Fx.shared("plume", func() -> ArrayMesh: return _plume()) as ArrayMesh, Fx.shared("plume_mat", func() -> ShaderMaterial: return Fx.mat(SH_FEATHER)) as ShaderMaterial, pm)
	p.layers = LAYER
	p.one_shot = true
	p.explosiveness = 0.9
	p.randomness = 0.6
	if from.distance_to(to) > 0.05: p.basis = Basis.looking_at(to - from)
	Fx._add(p, (from + to) * 0.5)
	p.emitting = true
	Fx._die(p, 1.7)

## Одно перо: полоска, выгнутая дугой, чтобы её было видно и сверху, и сбоку.
static func _plume() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 5:
		for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			var v := (k + c.y) / 5.0
			st.set_uv(Vector2(c.x, v))
			st.add_vertex(Vector3((c.x - 0.5) * 0.24, 0.16 * sin(v * PI) + 0.10 * (c.x - 0.5), (v - 0.5) * 0.62))
	return st.commit()

## Сорвался с места: хлопок за спиной, искры назад.
static func soar(m: Mage, way: Vector3) -> void:
	var at := m.chest()
	Fx.fire_burst(at - way * 0.5, 0.9, 12, 5.0, 0.42, 2.0)
	Fx.sparks(at, -way, Fx.FIRE, 30, 13.0, 34.0, 1.4, 0.45)
	Fx.dust(Vector3(at.x, 0.15, at.z), -way, 10, 4.0, 1.0, 0.55)
	Fx.light(at, HOT, 8.0, 7.0, 0.3)
	Fx.scorch(at, 0.9, 5.0)
	Fx.add_shake(0.22)

## Огненный послеобраз.
static func ghost(m: Mage) -> void:
	var v := m.visual()
	if v == null or DisplayServer.get_name() == "headless": return
	var gm := Fx.mat(Fx.SH_GHOST, {color = Fx.FIRE, a = 0.9})
	var g := _node(v.body.bake_mesh_from_current_skeleton_pose(), gm)
	g.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	Fx.world.add_child(g)
	g.global_transform = v.body.get_global_transform_interpolated()
	var tw := g.create_tween()
	tw.tween_method(func(k: float) -> void: gm.set_shader_parameter("a", k), 0.9, 0.0, 0.34)
	tw.tween_callback(g.queue_free)

## Пронзил кого-то насквозь.
static func pierce(m: Fighter, way: Vector3) -> void:
	_singe(m)
	Fx.sparks(m.chest(), way, Fx.FIRE, 26, 16.0, 22.0, 1.7, 0.4)
	Fx.fire_burst(m.chest() + way * 0.4, 0.8, 8, 4.5, 0.4)
	Fx.light(m.chest(), HOT, 7.0, 5.0, 0.25)
	Fx.add_shake(0.30)
	Fx.hit_stop(0.05)
