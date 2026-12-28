class_name IceGroundFx
## Лёд на земле: стена, наледь, холод вокруг мага, ледяной след ветра. Только рисует, в бою ничего не решает.

const SH_WALL := preload("res://assets/shaders/ice_wall.gdshader")
const SH_RIME := preload("res://assets/shaders/rime.gdshader")
const SH_CHILL := preload("res://assets/shaders/chill.gdshader")
const SH_FLAKE := preload("res://assets/shaders/snowflake.gdshader")
const SH_STAR := preload("res://assets/shaders/frost_star.gdshader")
const SNOW := Color(0.86, 0.95, 1.0)
const LOW := 0.05                      ## на такой высоте лежит иней: плиты двора неровные, ниже он местами уходит под камень

# ------------------------------------------------------------ общее
## Много кристаллов одной сеткой: рост, трещины и развал на куски считает шейдер ice_wall.
class Druse:
	var rng := RandomNumberGenerator.new()
	var _pos := PackedVector3Array()
	var _nor := PackedVector3Array()
	var _c0 := PackedFloat32Array()
	var _c1 := PackedFloat32Array()

	## root: где растёт, h: высота, r: толщина, lean: куда уходит остриё, late: насколько позже первых вырастет, cut: разваливается на два куска.
	func crystal(root: Vector3, h: float, r: float, lean: Vector3, late: float, cut := false) -> void:
		var n := 6 if r > 0.14 else 5
		var turn := rng.randf() * TAU
		var seed_ := rng.randf()
		var foot := _ring(root, n, turn, -0.10, r * 1.05, 0.0, Vector3.ZERO)
		var y := h * rng.randf_range(0.60, 0.78)
		var neck := _ring(root, n, turn, y, r * 0.84, h * 0.035, lean * (y / h))
		var tip := root + Vector3(rng.randf_range(-0.35, 0.35) * r, h, rng.randf_range(-0.35, 0.35) * r) + lean
		if cut:
			var m := h * rng.randf_range(0.28, 0.42)
			var waist := _ring(root, n, turn, m, r * 0.96, h * 0.05, lean * (m / h))
			var low := root + Vector3(0, m * 0.5, 0)
			var hi := root + Vector3(0, (m + h) * 0.5, 0) + lean * 0.6
			_belt(foot, waist, root, seed_, low, late)
			_cap(waist, root, seed_, low, late)
			_cap(waist, root, seed_, hi, late)
			_belt(waist, neck, root, seed_, hi, late)
			_point(neck, tip, root, seed_, hi, late)
		else:
			var mid := root + Vector3(0, h * 0.45, 0) + lean * 0.5
			_belt(foot, neck, root, seed_, mid, late)
			_point(neck, tip, root, seed_, mid, late)

	func _ring(root: Vector3, n: int, turn: float, y: float, r: float, jag: float, off: Vector3) -> PackedVector3Array:
		var out := PackedVector3Array()
		for i in n:
			var a := turn + TAU * i / n + rng.randf_range(-0.13, 0.13)
			var q := r * rng.randf_range(0.86, 1.12)
			out.append(root + off + Vector3(cos(a) * q, y + rng.randf_range(-jag, jag), sin(a) * q))
		return out

	func _belt(a: PackedVector3Array, b: PackedVector3Array, root: Vector3, s: float, mid: Vector3, late: float) -> void:
		for i in a.size():
			var j := (i + 1) % a.size()
			_tri(a[i], b[i], b[j], root, s, mid, late)
			_tri(a[i], b[j], a[j], root, s, mid, late)

	func _point(a: PackedVector3Array, tip: Vector3, root: Vector3, s: float, mid: Vector3, late: float) -> void:
		for i in a.size(): _tri(a[i], tip, a[(i + 1) % a.size()], root, s, mid, late)

	func _cap(a: PackedVector3Array, root: Vector3, s: float, mid: Vector3, late: float) -> void:
		for i in range(1, a.size() - 1): _tri(a[0], a[i], a[i + 1], root, s, mid, late)

	func _tri(a: Vector3, b: Vector3, c: Vector3, root: Vector3, s: float, mid: Vector3, late: float) -> void:
		var n := (b - a).cross(c - a).normalized()
		for v: Vector3 in [a, b, c]:
			_pos.append(v)
			_nor.append(n)
			_c0.append_array([root.x, root.y, root.z, s])
			_c1.append_array([mid.x, mid.y, mid.z, late])

	func mesh() -> ArrayMesh:
		var all := []
		all.resize(Mesh.ARRAY_MAX)
		all[Mesh.ARRAY_VERTEX] = _pos
		all[Mesh.ARRAY_NORMAL] = _nor
		all[Mesh.ARRAY_CUSTOM0] = _c0
		all[Mesh.ARRAY_CUSTOM1] = _c1
		var out := ArrayMesh.new()
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all, [], {}, (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT))
		return out

static func _node(mesh: Mesh, m: Material, shadow := false) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = m
	if not shadow: n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n

static func _plane() -> PlaneMesh:
	return Fx.shared("plane2", func() -> PlaneMesh: var q := PlaneMesh.new(); q.size = Vector2(2, 2); return q) as PlaneMesh

## Пятно инея на земле, half: половины длины и ширины в метрах.
static func rime(half: Vector2, c: Color, params := {}) -> MeshInstance3D:
	var all := {color = c, half = half}
	all.merge(params, true)
	var n := _node(_plane(), Fx.mat(SH_RIME, all))
	n.scale = Vector3(half.x, 1.0, half.y)
	return n

static func _to(m: ShaderMaterial, k: String) -> Callable: return func(v: float) -> void: m.set_shader_parameter(k, v)

## Пар: лёд встретил огонь. Белые клубы быстро уходят вверх.
static func steam(at: Vector3, size := 0.7, n := 10, life := 0.9, c := SNOW, box := Vector3.ZERO, turn := Basis()) -> void:
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 28.0
	pm.initial_velocity_min = 0.9
	pm.initial_velocity_max = 2.6
	pm.gravity = Vector3(0, 1.4, 0)
	pm.damping_min = 0.8
	pm.damping_max = 1.6
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	pm.scale_min = size * 0.6
	pm.scale_max = size * 1.4
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.2
	if box != Vector3.ZERO: pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX; pm.emission_box_extents = box
	pm.scale_curve = Fx.shared("cv_dust", func() -> CurveTexture: return Fx.curve([Vector2(0, 0.35), Vector2(1, 1)])) as CurveTexture
	var p := Fx.particles(n, life, Fx.quad(Vector2.ONE), IceFx.mist_mat(c, 0.34), pm)
	p.one_shot = true
	p.explosiveness = 0.75
	p.basis = turn
	Fx._add(p, at)
	p.emitting = true
	Fx._die(p, life + 0.3)

## Облако пара: висит, понемногу клубится и тает. Сквозь него всё ещё видно, где кто стоит.
static func cloud(s: Steam) -> void:
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 80.0
	pm.initial_velocity_min = 0.1
	pm.initial_velocity_max = 0.5
	pm.gravity = Vector3(0, 0.15, 0)
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	pm.scale_min = 0.9
	pm.scale_max = 1.7
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_axis = Vector3.UP
	pm.emission_ring_radius = s.radius * 0.85
	pm.emission_ring_inner_radius = 0.0
	pm.emission_ring_height = 0.8
	pm.scale_curve = Fx.shared("cv_steam", func() -> CurveTexture: return Fx.curve([Vector2(0, 0.3), Vector2(0.3, 1), Vector2(1, 1.25)])) as CurveTexture
	var p := Fx.particles(44, 1.2, Fx.quad(Vector2.ONE), IceFx.mist_mat(SNOW, 0.42), pm)
	p.position.y = 1.2
	p.sorting_offset = 4.0                                             # поверх пламени: иначе в огне его не видно
	p.explosiveness = 0.15
	s.add_child(p)
	p.emitting = true
	s.grew.connect(func() -> void: pm.emission_ring_radius = s.radius * 0.85)
	s.ended.connect(func() -> void: p.emitting = false)

# ------------------------------------------------------------ ледяная стена
## Ряд кристаллов: крупные в середине, помельче между ними, у подножия россыпь, торчащая в стороны.
static func _wall_mesh(half: float, seed_: int) -> ArrayMesh:
	var long := snappedf(half, 0.125)
	return Fx.shared("ice_wall%.3f_%d" % [long, seed_], func() -> ArrayMesh:
		var d := Druse.new()
		var g := d.rng
		g.seed = 40 + seed_
		var high := Balance.WALL_HIGH
		var n := maxi(2, roundi(long * 2.0 / 0.37))
		for i in n:
			var u := (2.0 * (i + 0.5) / n - 1.0) + g.randf_range(-0.25, 0.25) / n
			var h := high * lerpf(1.08, 0.66, u * u) * (g.randf_range(0.92, 1.10) if i % 2 == 0 else g.randf_range(0.66, 0.84))
			d.crystal(Vector3(u * long * 0.96, 0, g.randf_range(-0.07, 0.07)), h, g.randf_range(0.22, 0.30), Vector3(u * 0.22 + g.randf_range(-0.10, 0.10), 0, g.randf_range(-0.10, 0.10)), absf(u), true)
		for i in n * 2:
			var side := 1.0 if i % 2 == 0 else -1.0
			var u := 2.0 * (i + 0.5) / (n * 2) - 1.0
			d.crystal(Vector3(u * long * 0.98, 0, side * g.randf_range(0.16, 0.24)), high * g.randf_range(0.30, 0.56) * lerpf(1.0, 0.75, u * u), g.randf_range(0.13, 0.20), Vector3(u * 0.18 + g.randf_range(-0.12, 0.12), 0, side * g.randf_range(0.08, 0.26)), absf(u))
		for i in n * 2:
			var side := 1.0 if g.randf() < 0.5 else -1.0
			var u := g.randf_range(-1.04, 1.04)
			var h := g.randf_range(0.22, 0.58)
			d.crystal(Vector3(u * long, 0, side * g.randf_range(0.28, 0.46)), h, g.randf_range(0.06, 0.12), Vector3(g.randf_range(-0.2, 0.2) + u * 0.15, 0, side * h * g.randf_range(0.35, 0.8)), minf(1.0, absf(u)))
		return d.mesh()) as ArrayMesh

static func wall(w: IceWall) -> void:
	var c := IceFx.of(w.source)
	var mt := Fx.mat(SH_WALL, {color = c, deep = IceFx.DEEP.lerp(c, 0.06), grow = 0.0, high = Balance.WALL_HIGH})
	var body := _node(_wall_mesh(w.half, randi() % 3), mt, true)
	body.extra_cull_margin = 4.0
	w.add_child(body)
	var floor_ := rime(Vector2(w.half + 0.6, 0.95), c, {grow = 0.0, solid = 0.7})
	floor_.position.y = LOW
	w.add_child(floor_)
	var fm := floor_.material_override as ShaderMaterial
	var l := OmniLight3D.new()
	l.light_color = c
	l.light_energy = 0.0
	l.omni_range = 5.0
	l.position = Vector3(0, 1.3, 0)
	w.add_child(l)
	if DisplayServer.get_name() != "headless":
		# струя огнемёта разбивается о стену, как о колонну
		var stop := GPUParticlesCollisionBox3D.new()
		stop.size = Vector3(w.half * 2.0, Balance.WALL_HIGH, Balance.WALL_THICK)
		stop.position.y = Balance.WALL_HIGH * 0.5
		w.add_child(stop)
	var flash := [1.0]
	var tick := Fx.Ticker.new()
	tick.each = func(dt: float) -> void:
		flash[0] = maxf(0.0, flash[0] - dt * 5.0)
		mt.set_shader_parameter("grow", minf(1.0, w.age / Balance.WALL_GROW))
		mt.set_shader_parameter("flash", flash[0])
		mt.set_shader_parameter("cracks", 1.0 - w.hp / w.hp_max)
		mt.set_shader_parameter("wet", w.wet)
		fm.set_shader_parameter("grow", minf(1.0, w.age / Balance.WALL_GROW * 0.8))
		# перед самым концом тускнеет и оседает: видно, что её скоро не станет
		var late := smoothstep(1.4, 0.0, w.life - w.age)
		mt.set_shader_parameter("sink", late * 0.28)
		l.light_energy = 1.3 * minf(1.0, w.age * 6.0) * (1.0 - 0.6 * late) + 3.0 * flash[0]
		mt.set_shader_parameter("peek", _hidden(w))
	tick.each.call(0.0)
	w.add_child(tick)
	# вырастает волной: крошка и пар бегут от середины к краям
	for i in 3:
		w.get_tree().create_timer(Balance.WALL_GROW * i * 0.42, false).timeout.connect(func() -> void:
			if Fx.world == null or not is_instance_valid(w): return
			for s: float in [0.0] if i == 0 else [1.0, -1.0]:
				var at := w.global_position + w.along * s * w.half * i * 0.46
				IceFx.shards(at + Vector3.UP * 0.25, Vector3.UP, c, 9, 6.5, 50.0, 0.22, 0.55)
				IceFx.mist(at + Vector3.UP * 0.25, 0.7, 5, 0.9, c, 0.16))
	Fx.add_shake(0.20)
	Sfx.play("ice_wall_rise", w.global_position + Vector3.UP)
	var hiss := [0.0]
	w.struck_at.connect(func(at: Vector3, school: Spells.School, lost: float) -> void:
		if lost < 0.012 and school != Spells.School.FIRE: return
		# струя огня шипит ровно, а не на каждую каплю урона
		if school == Spells.School.FIRE and w.age > hiss[0]: hiss[0] = w.age + 0.45; Sfx.play("ice_steam", at, linear_to_db(clampf(0.35 + lost, 0.0, 1.0)))
		if school != Spells.School.FIRE or lost > 0.1: Sfx.play("ice_wall_hit", at, linear_to_db(clampf(0.45 + lost * 2.0, 0.0, 1.2)), lerpf(1.15, 0.85, minf(1.0, lost * 2.0)))
		var out := Field.flat(at - w.global_position)
		out = w.way * signf(out.dot(w.way) if absf(out.dot(w.way)) > 0.05 else -1.0)
		if school == Spells.School.FIRE:
			if randf() < 0.12 + lost * 4.0: steam(at + out * 0.2, 0.45 + lost, int(3 + 10 * lost), 0.8)
			if lost < 0.1: return
		flash[0] = maxf(flash[0], 0.25 + lost * 1.6)
		IceFx.shards(at, out, c, int(6 + 26 * lost), 5.0 + 5.0 * lost, 65.0, 0.16 + 0.2 * lost, 0.55)
		Fx.glow(at, c.lerp(Color.WHITE, 0.4), 0.8 + lost * 1.6, 0.14, 2.0)
		Fx.add_shake(minf(0.25, lost)))
	w.ended.connect(func(how: IceWall.End, from: Vector3) -> void:
		tick.queue_free()
		_wall_falls(w, body, fm, l, how, from, c))

## Кого стена сейчас заслоняет от камеры: он просвечивает сквозь неё. Ближайший к ней, w: насколько.
static func _hidden(w: IceWall) -> Vector4:
	var eye := w.get_viewport().get_camera_3d()
	if eye == null: return Vector4.ZERO
	var side := signf(Field.flat(eye.global_position - w.global_position).dot(w.way))
	var best := Vector4.ZERO
	for m in Combat.fighters(w):
		var off := Field.flat(m.global_position - w.global_position)
		var behind := -off.dot(w.way) * side
		if not m.alive() or behind < 0.0 or behind > 2.0 or absf(off.dot(w.along)) > w.half + 0.8: continue
		var k := 1.0 - smoothstep(1.2, 2.0, behind)
		if k > best.w: var p := m.global_position + Vector3.UP * 1.0; best = Vector4(p.x, p.y, p.z, k)
	return best

static func _wall_falls(w: IceWall, body: MeshInstance3D, fm: ShaderMaterial, l: OmniLight3D, how: IceWall.End, from: Vector3, c: Color) -> void:
	var mt := body.material_override as ShaderMaterial
	var tw := body.create_tween().set_parallel()
	tw.tween_method(_to(fm, "fade"), 1.0, 0.0, 1.5).set_delay(0.2)
	tw.tween_property(l, "light_energy", 0.0, 0.5)
	if how == IceWall.End.MELTED:
		tw.tween_method(_to(mt, "sink"), 0.28, 1.25, 0.8).set_ease(Tween.EASE_IN)
		steam(w.global_position + Vector3.UP * 0.5, 0.8, 14, 1.2, c.lerp(SNOW, 0.6), Vector3(w.half, 0.3, 0.2), w.global_basis)
		Sfx.play("ice_steam", w.global_position + Vector3.UP, -9.0, 0.8)
		return
	Sfx.play("ice_wall_break", w.global_position + Vector3.UP, -11.0 if how == IceWall.End.CRUMBLED else 0.0, 1.25 if how == IceWall.End.CRUMBLED else 1.0)
	if how == IceWall.End.BURNT: Sfx.play("ice_steam", w.global_position + Vector3.UP, 2.0, 0.85)
	var out := w.way * (1.0 if Field.flat(w.global_position - from).dot(w.way) >= 0.0 else -1.0)
	var hard: float = {IceWall.End.BROKEN: 3.4, IceWall.End.BURNT: 2.6, IceWall.End.CRACKED: 6.5, IceWall.End.CRUMBLED: 0.3}[how]
	var time := 1.0 if how != IceWall.End.CRACKED else 0.8
	mt.set_shader_parameter("blow", w.global_basis.inverse() * out * hard)
	mt.set_shader_parameter("cracks", 0.6)
	mt.set_shader_parameter("peek", Vector4.ZERO)
	mt.set_shader_parameter("over", time)
	tw.tween_method(_to(mt, "burst"), 0.0, time, time)
	tw.tween_method(_to(mt, "flash"), 0.6, 0.0, 0.25)
	for i in 3:
		var at := w.global_position + w.along * w.half * (i - 1) * 0.62
		IceFx.shards(at + Vector3.UP * 0.9, (out * hard * 0.25 + Vector3.UP).normalized(), c, 14, 5.0 + hard, 70.0, 0.34, 0.85)
		if how == IceWall.End.BURNT: steam(at + Vector3.UP * 0.6, 1.1, 9, 1.3)
		else: IceFx.mist(at + Vector3.UP * 0.4, 0.9, 5, 1.0, c, 0.18)
	if how == IceWall.End.CRUMBLED: return
	Fx.light(w.global_position + Vector3.UP * 1.2, c if how != IceWall.End.BURNT else Color(1.0, 0.75, 0.5), 4.5, 7.0, 0.35)
	Fx.ring(w.global_position, w.half * 1.3, c, 0.35, 2.0)
	Fx.add_shake(0.34 if how != IceWall.End.CRACKED else 0.45)
	Fx.hit_stop(0.05)

## Пока маг черпает: где стена сейчас вырастет.
static func wall_mark(who: Mage) -> Node3D:
	var n := rime(Vector2(Balance.WALL_LONG * 0.5, 0.42), IceFx.of(who), {grow = 0.0, solid = 0.9, energy = 3.0})
	n.position.y = LOW + 0.01
	Fx.world.add_child(n)
	return n

static func lay_mark(n: Node3D, f: Dictionary, k: float) -> void:
	if not is_instance_valid(n): return
	n.global_transform = Transform3D(Basis.looking_at(f.dir) * Basis.from_scale(Vector3(f.half + 0.2, 1.0, 0.42)), (f.at as Vector3) + Vector3.UP * (LOW + 0.01))
	var m := (n as MeshInstance3D).material_override as ShaderMaterial
	m.set_shader_parameter("half", Vector2(f.half + 0.2, 0.42))
	m.set_shader_parameter("grow", 0.25 + 0.75 * k)

## Летящий осколок: гранёное остриё, вертится, за ним тонкий след.
static func shard(p: Projectile) -> void:
	var c := IceFx.of(p.source)
	var root := Node3D.new()
	root.basis = Basis.looking_at(p.vel.normalized())
	p.add_child(root)
	var ice := _node(IceFx.splinter(), IceFx.ice_shared(c, 1.8))
	var size := randf_range(0.55, 0.85)
	ice.basis = Basis(Vector3.RIGHT, -PI * 0.5) * Basis(Vector3.UP, randf() * TAU) * Basis.from_scale(Vector3(size * 1.2, size, size * 1.2))
	root.add_child(ice)
	var tail := _node(Fx.shared("bolt_tail", func() -> PlaneMesh: var q := PlaneMesh.new(); q.size = Vector2(0.34, 2.2); q.center_offset = Vector3(0, 0, 0.92); return q) as Mesh, Fx.shared("bolt%s" % c.to_html(), func() -> ShaderMaterial: return Fx.mat(Fx.SH_BOLT, {color = c, energy = 3.0})) as Material)
	tail.scale = Vector3(0.55, 1.0, 0.6)
	root.add_child(tail)
	p.burst.connect(func(at: Vector3, normal: Vector3, _t: Fighter) -> void: IceFx.shards(at, normal, c, 7, 5.0, 70.0, 0.2, 0.45))

static func warm_wall(who: Mage) -> void:
	var w := IceWall.raise(who, "ice_wall", who.global_position + Vector3(0, 0, -3))
	w.set_physics_process(false)
	w.age = 1.0
	wall(w)
	w.struck_at.emit(w.global_position + Vector3.UP, Spells.School.FIRE, 0.5)
	w.struck_at.emit(w.global_position + Vector3.UP, Spells.School.WIND, 0.5)
	wall_mark(who)
	steam(w.global_position + Vector3.UP)

# ------------------------------------------------------------ мороз по земле
## Наледь на всю длину: spikes гребень шипов по всей ширине, иначе мелкие кристаллы по краям, которые остаются.
static func _frost_mesh(spikes: bool) -> ArrayMesh:
	return Fx.shared("frost_%s" % spikes, func() -> ArrayMesh:
		var d := Druse.new()
		var g := d.rng
		g.seed = 71
		var long := Balance.FROST_LONG
		var half := func(u: float) -> float: return lerpf(Balance.FROST_NARROW, Balance.FROST_WIDE, u) * 0.5
		if spikes:
			for r in 17:
				var n := 4 + r / 5
				for i in n:
					var u := clampf((r + g.randf_range(0.1, 0.9)) / 17.0, 0.0, 1.0)
					var x := 2.0 * (i + g.randf_range(0.2, 0.8)) / n - 1.0
					var h := g.randf_range(0.75, 1.15) * lerpf(1.0, 0.55, x * x) * lerpf(0.75, 1.1, u)
					d.crystal(Vector3(x * half.call(u) * 0.86, 0, -u * long), h, g.randf_range(0.10, 0.17), Vector3(x * h * 0.30, 0, -h * g.randf_range(0.30, 0.55)), u)
		else:
			for i in 58:
				var u := clampf((i / 2 + g.randf()) / 29.0, 0.0, 1.0)
				var s := 1.0 if i % 2 == 0 else -1.0
				var h := g.randf_range(0.12, 0.34) * lerpf(0.8, 1.2, u)
				d.crystal(Vector3(s * half.call(u) * g.randf_range(0.80, 0.97), 0, -u * long), h, g.randf_range(0.05, 0.10), Vector3(s * h * g.randf_range(0.2, 0.8), 0, -h * g.randf_range(0.0, 0.5)), u)
			for i in 20:
				var u := g.randf()
				d.crystal(Vector3(g.randf_range(-0.7, 0.7) * half.call(u), 0, -u * long), g.randf_range(0.06, 0.14), g.randf_range(0.05, 0.09), Vector3(g.randf_range(-0.05, 0.05), 0, -0.04), u)
		return d.mesh()) as ArrayMesh

static func frost(f: FrostStrip) -> void:
	var c := IceFx.of(f.source)
	var k := f.full / Balance.FROST_LONG
	var last := f.long / f.full
	var crust := rime(Vector2(f.wide.y + 0.15, f.full * 0.5 + 0.3), c, {shape = 1.0, grow = 0.0, near_k = (f.wide.x + 0.15) / (f.wide.y + 0.15), solid = 0.85, pad = 0.3})
	crust.position = Vector3(0, LOW + 0.004, -f.full * 0.5)
	f.add_child(crust)
	var cm := crust.material_override as ShaderMaterial
	var set_up := {color = c, deep = IceFx.DEEP.lerp(c, 0.06), high = 1.0, last = last, grow = 0.0}
	var em := Fx.mat(SH_WALL, set_up)
	em.set_shader_parameter("wave", 0.05)
	var sm := Fx.mat(SH_WALL, set_up)
	sm.set_shader_parameter("wave", 0.10)
	sm.set_shader_parameter("stay", 0.0)
	var edge := _node(_frost_mesh(false), em)
	var crest := _node(_frost_mesh(true), sm, true)
	for n: MeshInstance3D in [edge, crest]:
		n.scale = Vector3(k, 1.0, k)
		n.extra_cull_margin = 3.0
		f.add_child(n)
	var l := OmniLight3D.new()
	l.light_color = c
	l.omni_range = 4.5
	f.add_child(l)
	f.slashed.connect(func(a: Vector3, b: Vector3, _h: float) -> void:
		var at := PackedVector4Array()
		var halfs := PackedFloat32Array()
		for q: Array in f.slits: at.append(Vector4(q[0].x, q[0].z, q[1].x, q[1].z)); halfs.append(q[2])
		at.resize(4); halfs.resize(4)
		for m: ShaderMaterial in [cm, em, sm]:
			m.set_shader_parameter("slit", at)
			m.set_shader_parameter("slit_half", halfs)
			m.set_shader_parameter("slits", f.slits.size())
		var mid := f.global_position + f.way * clampf(Field.flat((a + b) * 0.5 - f.global_position).dot(f.way), 0.0, f.done)
		IceFx.shards(mid + Vector3.UP * 0.2, Vector3.UP, c, 18, 7.0, 75.0, 0.36, 0.6)
		IceFx.mist(mid + Vector3.UP * 0.1, 0.7, 7, 0.7, c, 0.2)
		Sfx.play("ice_smash", mid, -3.0, 1.35))
	var ran := [0.0, 0.0, 1.0]            # докуда дошла волна, когда бросить следующую крошку, сколько ещё видно
	var tick := Fx.Ticker.new()
	tick.each = func(dt: float) -> void:
		ran[0] = f.done / f.full if f.done < f.long else ran[0] + dt * Balance.FROST_SPEED / f.full
		em.set_shader_parameter("grow", ran[0] / 1.05)
		sm.set_shader_parameter("grow", ran[0] / 1.10)
		cm.set_shader_parameter("grow", f.done / f.full + 0.03)
		sm.set_shader_parameter("flash", 0.12 * float(f.done < f.long))
		ran[2] = move_toward(ran[2], clampf(f.life / 1.3, 0.0, 1.0), dt * 2.0)
		cm.set_shader_parameter("fade", ran[2])
		em.set_shader_parameter("sink", (1.0 - ran[2]) * 1.2)
		l.position = Vector3(0, 0.7, -f.done)
		l.light_energy = move_toward(l.light_energy, 2.2 if f.done < f.long else 0.0, dt * (40.0 if f.done < f.long else 9.0))
		if f.done < f.long and f.age >= ran[1]:
			ran[1] = f.age + 0.07
			IceFx.shards(f.head() + Vector3.UP * 0.25, f.way + Vector3.UP * 0.8, c, 8, 6.5, 50.0, 0.18, 0.5)
			IceFx.mist(f.head() + Vector3.UP * 0.15, f.half(f.done) * 0.6, 3, 0.8, c, 0.15)
	tick.each.call(0.0)
	f.add_child(tick)
	Fx.add_shake(0.18)
	Fx.glow(f.global_position + Vector3.UP * 0.2, c, 1.6, 0.18, 2.4)
	Sfx.play("frost_run", f.global_position + f.way * 2.0 + Vector3.UP * 0.5)
	f.bitten.connect(func(m: Fighter) -> void:
		IceFx.shards(m.chest(), f.way + Vector3.UP * 0.5, c, 14, 6.5, 60.0, 0.26, 0.6)
		Fx.glow(m.chest(), c, 1.5, 0.16, 2.6)
		Sfx.play("ice_wall_hit", m.chest(), 0.0, 1.3)
		Fx.add_shake(0.16))
	var hiss := [0.0]
	f.melted.connect(func(heat: float) -> void:
		if f.age < hiss[0] and heat < 0.3: return
		hiss[0] = f.age + 0.3
		var mid := f.global_position + f.way * f.done * 0.5
		steam(mid + Vector3.UP * 0.2, 0.7, int(5 + 14 * minf(1.0, heat)), 1.0, SNOW, Vector3(f.half(f.done * 0.5) * 0.8, 0.05, f.done * 0.45), f.global_basis)
		Sfx.play("ice_steam", mid, linear_to_db(clampf(0.35 + heat, 0.0, 1.0))))
	f.blown.connect(func(dir: Vector3) -> void:
		for i in 4:
			var at := f.global_position + f.way * f.done * (i + 0.5) / 4.0 + Vector3.UP * 0.35
			IceFx.shards(at, dir + Vector3.UP * 0.12, c, 20, 15.0, 15.0, 0.30, 0.55)
			IceFx.mist(at + dir * 0.8, 0.8, 5, 0.6, c, 0.24)
		Sfx.play("frost_crumbs", f.global_position + f.way * f.done * 0.5))
	f.ended.connect(func(spiked: bool) -> void:
		tick.queue_free()
		var tw := f.create_tween().set_parallel()
		tw.tween_property(l, "light_energy", 0.0, 0.3)
		if not spiked:
			tw.tween_method(_to(cm, "fade"), ran[2], 0.0, 0.8)
			tw.tween_method(_to(em, "sink"), (1.0 - ran[2]) * 1.2, 1.3, 0.7)
			return
		_spikes(f, sm, em, cm, l, c))

## Раскол: из наледи разом выстреливают шипы, миг стоят и разлетаются.
static func _spikes(f: FrostStrip, sm: ShaderMaterial, em: ShaderMaterial, cm: ShaderMaterial, l: OmniLight3D, c: Color) -> void:
	sm.set_shader_parameter("grow", 3.0)
	sm.set_shader_parameter("over", 0.8)
	var up := f.create_tween()
	up.tween_method(_to(sm, "stay"), 0.0, 1.55, 0.07).set_ease(Tween.EASE_OUT)
	up.tween_interval(0.16)
	up.tween_callback(sm.set_shader_parameter.bind("blow", Vector3(0, 1.5, 0)))
	up.tween_method(_to(sm, "burst"), 0.0, 0.8, 0.8)
	var tw := f.create_tween().set_parallel()
	tw.tween_method(_to(sm, "flash"), 0.9, 0.0, 0.3)
	tw.tween_method(_to(em, "sink"), 0.0, 1.3, 0.3)
	tw.tween_method(_to(cm, "fade"), 1.0, 0.0, 0.9).set_delay(0.25)
	l.position = Vector3(0, 1.0, -f.done * 0.5)
	l.omni_range = f.done * 0.6 + 2.0
	l.light_energy = 6.0
	tw.tween_property(l, "light_energy", 0.0, 0.45)
	for i in 4:
		var at := f.global_position + f.way * f.done * (i + 0.5) / 4.0
		IceFx.shards(at + Vector3.UP * 0.5, Vector3.UP, c, 14, 8.0, 45.0, 0.28, 0.75)
		IceFx.mist(at + Vector3.UP * 0.3, 0.8, 4, 0.9, c, 0.18)
	Sfx.play("frost_spikes", f.global_position + f.way * f.done * 0.5 + Vector3.UP * 0.5)
	Fx.add_shake(0.42)
	Fx.hit_stop(0.05)

static func warm_frost(who: Mage) -> void:
	for i in 2:
		var f := FrostStrip.run(who, "frost")
		f.done = f.long
		f.set_physics_process(false)
		frost(f)
		f.blown.emit(f.way)
		f.melted.emit(0.5)
		if i == 0: f.ended.emit(true)

# ------------------------------------------------------------ холод вокруг
## Медленные хлопья в кольце от inner до outer, high: высота столба. Вертит их узел, в который они вложены.
static func flakes(n: int, inner: float, outer: float, high: float, c: Color) -> GPUParticles3D:
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_axis = Vector3.UP
	pm.emission_ring_radius = outer
	pm.emission_ring_inner_radius = inner
	pm.emission_ring_height = high
	pm.direction = Vector3.UP
	pm.spread = 180.0
	pm.initial_velocity_min = 0.05
	pm.initial_velocity_max = 0.25
	pm.gravity = Vector3(0, -0.12, 0)
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	pm.scale_min = 0.13
	pm.scale_max = 0.28
	pm.color_ramp = Fx.shared("rm_flake", func() -> GradientTexture1D: return Fx.ramp({0.0: Color(1, 1, 1, 0), 0.25: Color.WHITE, 0.7: Color.WHITE, 1.0: Color(1, 1, 1, 0)})) as GradientTexture1D
	var p := Fx.particles(n, 2.8, Fx.quad(Vector2.ONE), Fx.shared("flake%s" % c.to_html(), func() -> ShaderMaterial: return Fx.mat(SH_FLAKE, {color = c.lerp(Color.WHITE, 0.45)})) as Material, pm)
	p.local_coords = true
	p.preprocess = 0.6
	return p

static func chill(r: ChillRing) -> void:
	var c := IceFx.of(r.source)
	var dm := Fx.mat(SH_CHILL, {color = c, grow = 0.0, power = 0.0})
	var disc := _node(_plane(), dm)
	disc.position.y = LOW - 0.004
	r.add_child(disc)
	# хлопья и низкая позёмка ходят по кругу, у самого мага пусто: его видно
	var swirl := Node3D.new()
	r.add_child(swirl)
	var snow := flakes(44, 1.1, Balance.CHILL_RADIUS * 0.97, 1.9, c)
	snow.position.y = 1.0
	swirl.add_child(snow)
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_axis = Vector3.UP
	pm.emission_ring_radius = Balance.CHILL_RADIUS * 0.95
	pm.emission_ring_inner_radius = Balance.CHILL_RADIUS * 0.6
	pm.emission_ring_height = 0.1
	pm.gravity = Vector3(0, 0.10, 0)
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	pm.scale_min = 0.7
	pm.scale_max = 1.3
	var low := Fx.particles(14, 1.7, Fx.quad(Vector2.ONE), IceFx.mist_mat(c, 0.20), pm)
	low.local_coords = true
	low.position.y = 0.22
	swirl.add_child(low)
	var l := OmniLight3D.new()
	l.light_color = c
	l.light_energy = 0.0
	l.omni_range = Balance.CHILL_RADIUS * 1.5
	l.position.y = 0.6
	r.add_child(l)
	var hum := Sfx.loop("chill_loop", r)
	hum.position.y = 0.8
	var s := [0.0, r.global_position, 1.0]                 # насколько раскрылся, где прошлый след, какой ногой
	var tick := Fx.Ticker.new()
	tick.each = func(dt: float) -> void:
		s[0] = move_toward(s[0], float(not r.over), dt / (0.5 if r.over else 0.4))
		var k: float = s[0]
		disc.scale = Vector3.ONE * r.radius * 1.12
		dm.set_shader_parameter("grow", 1.0 if r.over else 1.0 - pow(1.0 - k, 3.0))
		dm.set_shader_parameter("power", r.power * k)
		swirl.scale = Vector3.ONE * r.radius / Balance.CHILL_RADIUS
		swirl.rotate_y(dt * 0.75)
		for p: GPUParticles3D in [snow, low]:
			p.emitting = not r.over
			p.amount_ratio = clampf(r.power, 0.1, 1.0)
		l.light_energy = 1.1 * r.power * k
		hum.volume_db = linear_to_db(maxf(0.0001, k * (0.35 + 0.65 * r.power)))
		var gone: Vector3 = Field.flat(r.global_position - s[1])
		if r.over or gone.length() < 0.55: return
		s[1] = r.global_position
		s[2] = -s[2]
		star(r.global_position + gone.normalized().cross(Vector3.UP) * 0.14 * s[2], randf_range(0.30, 0.40), c)
	tick.each.call(0.0)
	r.add_child(tick)
	Fx.ring(r.global_position, r.radius * 1.15, c, 0.45, 1.8)
	IceFx.mist(r.global_position + Vector3.UP * 0.2, 1.3, 10, 1.0, c, 0.15)
	IceFx.shards(r.global_position + Vector3.UP * 0.3, Vector3.UP, c, 12, 4.5, 80.0, 0.14, 0.6)
	Sfx.play("chill_on", r.global_position + Vector3.UP)
	var hiss := [0.0]
	r.steamed.connect(func(at: Vector3, k: float) -> void:
		if r.age < hiss[0]: return
		hiss[0] = r.age + 0.3
		steam(at + Vector3.UP * 0.25, 0.45 + 0.4 * minf(1.0, k), int(4 + 8 * minf(1.0, k)), 0.9)
		Sfx.play("ice_steam", at, linear_to_db(clampf(0.3 + k, 0.0, 1.0))))
	r.touched.connect(func(m: Fighter) -> void: if randf() < 0.5: IceFx.mist(m.chest(), 0.4, 2, 0.8, c, 0.16))
	r.ended.connect(func() -> void: Sfx.play("chill_off", r.global_position + Vector3.UP))

## Там, где ступил маг, проступает звезда инея и тает.
static func star(at: Vector3, radius: float, c: Color, stay := 0.5) -> void:
	var m := Fx.mat(SH_STAR, {color = c, grow = 0.0})
	var n := _node(_plane(), m)
	n.basis = Basis(Vector3.UP, randf() * TAU) * Basis.from_scale(Vector3.ONE * radius)
	Fx._add(n, Field.flat(at) + Vector3.UP * (LOW + randf_range(0.012, 0.020)))
	var tw := n.create_tween()
	tw.tween_method(_to(m, "grow"), 0.2, 1.1, 0.16).set_ease(Tween.EASE_OUT)
	tw.tween_interval(stay)
	tw.tween_method(_to(m, "fade"), 1.0, 0.0, 1.1)
	tw.tween_callback(n.queue_free)

static func warm_chill(who: Mage) -> void:
	var r := ChillRing.raise(who, "chill")
	r.set_physics_process(false)
	chill(r)
	r.steamed.emit(r.global_position, 0.6)
	r.touched.emit(who)
	star(r.global_position, 0.4, IceFx.of(who))

# ------------------------------------------------------------ ледяной ветер
## Много осколков одним узлом: at: где каждый и куда остриём (ось Y).
static func _spines(at: Array[Transform3D], c: Color, energy: float) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = IceFx.splinter()
	mm.instance_count = at.size()
	for i in at.size(): mm.set_instance_transform(i, at[i])
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.material_override = IceFx.ice_shared(c, energy)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n

static func _spine(root: Vector3, dir: Vector3, long: float, thick: float) -> Transform3D:
	var y := dir.normalized()
	var x := y.cross(Vector3.UP if absf(y.y) < 0.9 else Vector3.RIGHT).normalized()
	return Transform3D(Basis(x, y, x.cross(y)) * Basis(Vector3.UP, randf() * TAU) * Basis.from_scale(Vector3(thick, long, thick)), root + y * long * 0.32)

## Ледяная кромка разреза: гребень осколков вдоль дуги, остриями вперёд. У волны три ряда.
static func crest(c: Color, big: bool) -> MultiMeshInstance3D:
	var at: Array[Transform3D] = []
	for high: float in [0.0, 0.42, -0.42] if big else [0.0]:
		var n := 17 if high == 0.0 else 11
		for i in n:
			var u := (2.0 * (i + randf_range(0.3, 0.7)) / n - 1.0) * 0.97
			var long := lerpf(0.46, 0.18, absf(u)) * randf_range(0.65, 1.2) * (1.0 if high == 0.0 else 0.75)
			at.append(_spine(Vector3(u, high, u * u * 0.42 + 0.10 + absf(high) * 0.35), Vector3(0.95 * u, randf_range(-0.22, 0.22) + high * 0.3, -1.0), long, long * randf_range(0.8, 1.2)))
	return _spines(at, c, 2.6)

## Ледяное сверло: осколки винтом сидят на острие, и оно крутится.
static func auger(c: Color, long: float, wide: float) -> Node3D:
	var at: Array[Transform3D] = []
	for i in 22:
		var k := i / 22.0
		var a := i * 1.05
		var out := Vector3(cos(a), sin(a), 0)
		at.append(_spine(Vector3(0, 0, -long * k) + out * wide * (1.0 - k) * 0.75, out * lerpf(0.55, 0.12, k) + Vector3.FORWARD, lerpf(0.42, 0.24, k) * (0.6 + wide * 1.8), lerpf(0.55, 0.35, k)))
	var n := _spines(at, c, 2.2)
	var tick := Fx.Ticker.new()
	tick.each = func(dt: float) -> void: n.rotate_z(-dt * 26.0)
	n.add_child(tick)
	return n

## След ледяного разреза: по камню за ним бежит иней, а когда он пролетел, вдоль пути осыпаются льдинки.
class Wake extends Node:
	const PALE := 0.82
	var p: Projectile
	var _from := Vector3.ZERO
	var _far := 1.0
	var _strip: MeshInstance3D

	func _ready() -> void:
		_start()
		p.turned.connect(func() -> void: end(); _start())
		p.burst.connect(func(_at: Vector3, _n: Vector3, _t: Fighter) -> void: end())

	func _start() -> void:
		var c := IceFx.of(p.source)
		var dir := Field.flat(p.vel).normalized()
		var a := p.radius * 0.8 + 0.12
		var b := maxf(p.radius, p._shape().y) * 0.8 + 0.12
		_from = p.global_position
		_far = maxf(0.6, p.life * p.vel.length())
		# рваный и полупрозрачный: это только след, ноги в нём не вязнут, и с наледью его не спутать
		_strip = IceGroundFx.rime(Vector2(b, _far * 0.5 + 0.3), c, {shape = 1.0, near_k = a / b, grow = 0.0, fade = PALE, solid = 0.34, rim = 0.5, energy = 0.6, pad = 0.3})
		_strip.basis = Basis.looking_at(dir) * _strip.basis
		Fx._add(_strip, Field.flat(_from) + dir * _far * 0.5 + Vector3.UP * (LOW + randf_range(-0.003, 0.003)))

	func _process(_dt: float) -> void: if _strip: (_strip.material_override as ShaderMaterial).set_shader_parameter("grow", _from.distance_to(p.global_position) / _far)

	func end() -> void:
		if _strip == null: return
		_process(0.0)
		var m := _strip.material_override as ShaderMaterial
		var tw := _strip.create_tween()
		tw.tween_interval(0.10)
		tw.tween_method(IceGroundFx._to(m, "fade"), PALE, 0.0, 0.7)
		tw.tween_callback(_strip.queue_free)
		_strip = null
		IceGroundFx.crumbs(_from, p.global_position, p.radius * 0.8, IceFx.of(p.source), 34 if p.kind == Projectile.Kind.WAVE else 22)

static func wake(p: Projectile) -> Wake:
	var w := Wake.new()
	w.p = p
	p.add_child(w)
	return w

## Льдинки осыпаются вдоль всего пути от a до b.
static func crumbs(a: Vector3, b: Vector3, wide: float, c: Color, n: int) -> void:
	var way := b - a
	if way.length() < 0.4: return
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(wide, 0.12, way.length() * 0.5)
	pm.direction = Vector3(0, 0.25, -1)
	pm.spread = 35.0
	pm.initial_velocity_min = 0.6
	pm.initial_velocity_max = 3.4
	pm.gravity = Vector3(0, -8.0, 0)
	pm.particle_flag_align_y = true
	pm.scale_min = 0.10
	pm.scale_max = 0.30
	pm.scale_curve = Fx.shared("cv_shard", func() -> CurveTexture: return Fx.curve([Vector2(0, 1), Vector2(0.75, 0.9), Vector2(1, 0)])) as CurveTexture
	var p := Fx.particles(n, 0.65, IceFx.splinter(), IceFx.ice_shared(c, 1.8), pm)
	p.one_shot = true
	p.explosiveness = 0.92
	p.randomness = 0.5
	p.basis = Basis.looking_at(way.normalized())
	Fx._add(p, (a + b) * 0.5)
	p.emitting = true
	Fx._die(p, 1.0)

## Ледяной вихрь: по земле за ним тянется иней, встреча льда с огнём даёт пар. Отдаёт функцию, которую зовут каждый кадр.
static func storm(v: Vortex) -> Callable:
	var c := IceFx.of(v.source)
	var hum := Sfx.loop("chill_loop", v)
	v.ended.connect(func() -> void:
		hum.create_tween().tween_property(hum, "volume_linear", 0.0, 0.5)
		if v.frost > 0.3 and v.fuse < 0.0: IceFx.shards(v.global_position + Vector3.UP * 0.8, Vector3.UP, c, 24, 7.0, 80.0, 0.3, 0.8); Sfx.play("wind_ice", v.global_position + Vector3.UP, -2.0, 0.8))
	var was := [v.frost, v.heat, Vector3.INF, 0.0, v.frost > 0.3]            # прошлые лёд и жар, где последнее пятно, когда можно снова парить, был ли ледяным
	return func(dt: float) -> void:
		hum.volume_linear = v.frost * 0.8
		was[3] -= dt
		# одно растапливает другое
		if (v.heat < was[1] - 0.001 and v.age > 0.1 or v.frost < was[0] - 0.001) and was[3] <= 0.0:
			was[3] = 0.22
			steam(v.global_position + Vector3.UP * randf_range(0.5, 1.6), 0.9, 7, 0.9, SNOW, Vector3(v.radius() * 0.6, 0.3, v.radius() * 0.6))
			Sfx.play("ice_steam", v.global_position + Vector3.UP, -8.0)
		was[0] = v.frost
		was[1] = v.heat
		if v.frost > 0.3 and not was[4]:
			was[4] = true
			IceFx.shards(v.global_position + Vector3.UP, Vector3.UP, c, 20, 7.0, 85.0, 0.26, 0.7)
			Sfx.play("wind_ice", v.global_position + Vector3.UP, 1.0, 0.85)
		elif v.frost < 0.15: was[4] = false
		if v.frost < 0.15 or v.age < 0.15 or was[2] != Vector3.INF and v.global_position.distance_to(was[2]) < 0.5: return
		was[2] = v.global_position
		var spot := rime(Vector2.ONE * v.radius() * randf_range(0.95, 1.1), c, {grow = 0.0, fade = 0.92, solid = 0.42 * minf(1.0, v.frost * 1.5), rim = 0.3, energy = 0.6})
		Fx._add(spot, Field.flat(v.global_position) + Vector3.UP * (LOW + randf_range(-0.003, 0.006)))
		var m := spot.material_override as ShaderMaterial
		var tw := spot.create_tween()
		tw.tween_method(_to(m, "grow"), 0.25, 1.0, 0.25)
		tw.tween_interval(0.35)
		tw.tween_method(_to(m, "fade"), 0.92, 0.0, 1.2)
		tw.tween_callback(spot.queue_free)

## Всё ледяное, что бывает у ветра, разом: чтобы видеокарта собрала это заранее.
static func warm_wind(who: Mage) -> void:
	for k: Projectile.Kind in [Projectile.Kind.WAVE, Projectile.Kind.DRILL]:
		var p := Projectile.spawn(who, k, 1.0)
		p.set_physics_process(false)
		if k == Projectile.Kind.DRILL: Fx.drill(p)
		else: Fx.blade(p)
		p.iced_over.emit()
	crumbs(who.chest(), who.chest() + Vector3.FORWARD * 3.0, 1.0, IceFx.of(who), 6)
	var v := Vortex.spawn(who, Vector3.LEFT)
	v.set_physics_process(false)
	v.frost = 0.8
	v.age = 1.0
	Fx.vortex(v)
