class_name FireFx
## Вид новых огненных скиллов: языки пламени, метка-полоса, волна огня, горящие ладони. Кирпичики попроще берёт из Fx.

const SH_STRIP := preload("res://assets/shaders/fire_strip.gdshader")
const SH_TONGUE := preload("res://assets/shaders/tongue.gdshader")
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

## Где стоять языкам вдоль полосы: два ряда, задний выше. Места относительно середины mid.
static func _along(z: Burning, high: float, step := 0.30) -> Array:
	var out := []
	var mid := z.global_position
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
				# к концам полосы огонь ниже: видно, где она кончается
				var h := high * randf_range(0.70, 1.15) * lerpf(1.0, 0.72, k * k)
				out.append([way * k + off, Vector3(k, h, randf_range(0.55, 0.85) * lerpf(1.0, 0.8, k))])
	return out

## Частицы, что рождаются по всей полосе.
static func _strip_dust(z: Burning, n: int, life: float, mesh: Mesh, m: Material, up: Vector2, size: Vector2) -> GPUParticles3D:
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 14.0
	pm.initial_velocity_min = up.x
	pm.initial_velocity_max = up.y
	pm.gravity = Vector3(0, 1.0, 0)
	pm.scale_min = size.x
	pm.scale_max = size.y
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(maxf(0.05, z.a.distance_to(z.b) * 0.5), 0.04, z.wide * 0.7)
	var p := Fx.particles(n, life, mesh, m, pm)
	p.layers = LAYER
	p.basis = _turned(z)
	p.position = (z.a + z.b) * 0.5 - z.global_position + Vector3.UP * 0.2
	return p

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
	var pre := _strip_dust(z, 30, 0.5, Fx.quad(Vector2(0.05, 0.34)), Fx.spark_mat(Fx.FIRE), Vector2(0.8, 2.6), Vector2(0.35, 0.8))
	(pre.process_material as ParticleProcessMaterial).particle_flag_align_y = true
	z.add_child(pre)
	var glow: Array[OmniLight3D] = []
	for k: float in [-0.5, 0.5]:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.48, 0.17)
		l.light_energy = 0.0
		l.omni_range = 5.0
		l.position = center - mid + (z.b - z.a) * 0.5 * k + Vector3.UP * 0.9
		z.add_child(l)
		glow.append(l)
	var fire: Array[ShaderMaterial] = []
	var puffs: Array[GPUParticles3D] = [pre]
	var st := {fade = 1.0, t = 0.0, flash = 0.0, steam = 0.0}
	z.flared.connect(func() -> void:
		mark.set_shader_parameter("fill", 0.0)
		mark.set_shader_parameter("alpha", 0.55)
		pre.emitting = false
		var all := tongues(_along(z, 1.75), {spread = z.spread, now = 0.0})
		z.add_child(all)
		fire.append(all.material_override as ShaderMaterial)
		for q in [_strip_dust(z, 44, 0.65, Fx.quad(Vector2.ONE), Fx.fire_mat(1.2, 0.2), Vector2(0.9, 2.6), Vector2(0.45, 1.0)),
				_strip_dust(z, 18, 0.95, Fx.quad(Vector2(0.05, 0.34)), Fx.spark_mat(Fx.FIRE), Vector2(1.4, 4.2), Vector2(0.5, 1.1))]:
			z.add_child(q)
			puffs.append(q)
		(puffs[2].process_material as ParticleProcessMaterial).particle_flag_align_y = true
		_run_fire(z)
		_scorch(z)
		st.flash = 1.0
		Fx.add_shake(0.20))
	z.scorched.connect(func(m: Fighter) -> void: _singe(m))
	z.fanned.connect(func(dir: Vector3) -> void: _wave(z, dir))
	z.hissed.connect(func(k: float) -> void:
		st.steam += k
		if st.steam < 0.2: return
		st.steam = 0.0
		for i in 3: IceFx.mist(z.a.lerp(z.b, randf()) + Vector3.UP * 0.5, 0.7, 4, 0.8, Color(0.8, 0.85, 0.9), 0.20))
	var tick := Fx.Ticker.new()
	tick.each = func(dt: float) -> void:
		st.t += dt
		if z.age < z.wait:
			mark.set_shader_parameter("fill", 1.05 * z.age / z.wait)
			for l in glow: l.light_energy = 1.6 * z.age / z.wait
			return
		st.fade = move_toward(st.fade, clampf(z.left() / 0.45, 0.0, 1.0), dt * 3.5)
		st.flash = maxf(0.0, st.flash - dt * 2.8)
		for m in fire: m.set_shader_parameter("now", z.age - z.wait); m.set_shader_parameter("fade", st.fade)
		mark.set_shader_parameter("alpha", 0.55 * st.fade)
		for i in glow.size(): glow[i].light_energy = st.fade * (2.6 + 5.5 * st.flash + 0.35 * sin(st.t * (17.0 + 6.0 * i)) + 0.2 * sin(st.t * 31.0))
		if z.left() < 0.3: for q in puffs: q.emitting = false
	z.add_child(tick)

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
	var spots := _along(z, 1.55, 0.34)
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
	var n := maxi(1, roundi(from.distance_to(to) / 1.8))
	for step in 3:
		z.get_tree().create_timer(0.01 + time * step / 3.0, false).timeout.connect(func() -> void:
			if Fx.world == null: return
			for i in n:
				var at := from.lerp(to, (i + 0.5) / n) + dir * Balance.FAN_WAVE_LENGTH * (step + 0.6) / 3.0
				Fx.fire_burst(at + Vector3.UP * 0.45, 0.8, 5, 4.0, 0.42, 2.5))
	Fx.light(z.global_position + dir * 2.0 + Vector3.UP, Fx.FIRE, 9.0, 8.0, 0.5)
	Fx.add_shake(0.28)
