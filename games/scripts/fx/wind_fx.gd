class_name WindFx
## Эффекты сильного ветра: разрез воздуха, ураган, веер, шаг ветра и то, как ветер горит и леденеет. Общие кирпичики в Fx и IceFx.

const SH_SLIT := preload("res://assets/shaders/slit.gdshader")
const SH_SHADE := preload("res://assets/shaders/shade.gdshader")
const SH_STORM := preload("res://assets/shaders/storm.gdshader")
const SH_STORM_FLOOR := preload("res://assets/shaders/storm_floor.gdshader")
const SH_WISP := preload("res://assets/shaders/wisp.gdshader")
const SH_STROKE := preload("res://assets/shaders/stroke.gdshader")
const SH_DRAFT := preload("res://assets/shaders/draft.gdshader")

# ------------------------------------------------------------ разрез воздуха
## Черта в воздухе вдоль along: ей рисуется и рассечение, и след на том, кого рассекло. params: поля шейдера slit.
static func slit(at: Vector3, along: Vector3, params: Dictionary) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = Fx.quad(Vector2.ONE)
	m.material_override = Fx.mat(SH_SLIT, params)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.extra_cull_margin = 6.0
	m.basis = Basis(along, Vector3.UP, along.cross(Vector3.UP))
	Fx._add(m, at)
	return m

static func _dial(m: MeshInstance3D, what: String) -> Callable:
	return func(k: float) -> void: (m.material_override as ShaderMaterial).set_shader_parameter(what, k)

## Цвет ветра: 1 горит, -1 ледяной, 0 просто ветер хозяина.
static func tint(m: Mage, with: int) -> Color: return Fx.FIRE if with > 0 else IceFx.of(m) if with < 0 else Fx.wind_of(m)

static func of_rift(r: Rift) -> int: return 1 if r.lit else -1 if r.iced else 0

## Что осыпается с горящего или ледяного лезвия: язычки пламени или ледяная крошка.
static func shed(at: Vector3, dir: Vector3, m: Mage, with: int, n := 7) -> void:
	if with > 0: Fx.fire_burst(at, 0.55, n, 3.0, 0.42); Fx.sparks(at, dir, Fx.FIRE, n, 6.0, 50.0, 0.8, 0.55, 7.0)
	elif with < 0: IceFx.shards(at, dir, IceFx.of(m), n, 5.5, 55.0, 0.24, 0.6); IceFx.mist(Vector3(at.x, 0.35, at.z), 0.6, 3, 0.7, IceFx.of(m), 0.14)

## Порыв в режиме: язык пламени или снежный заряд вырывается из рук и гаснет там же, где кончается порыв.
static func drive(m: Mage, at: Vector3, dir: Vector3) -> void:
	var with := m.gale()
	if with == 0: return
	var c := tint(m, with)
	if with > 0:
		_jet(at, dir, 70, 0.46, Fx.quad(Vector2.ONE), Fx.fire_mat(1.7, 0.25), Vector2(0.45, 1.15))
		Fx.sparks(at, dir, c, 30, 16.0, Balance.GUST_ANGLE * 0.8, 1.0, 0.6, 5.0)
	else:
		_jet(at, dir, 26, 0.55, Fx.quad(Vector2.ONE), IceFx.mist_mat(c, 0.20), Vector2(0.6, 1.5))
		_jet(at, dir, 60, 0.50, IceFx.splinter(), IceFx.ice_shared(c, 1.6), Vector2(0.12, 0.32), true)
	Fx.light(at + dir * 2.0, c, 6.0, 7.0, 0.35)

## Струя веером: частицы вылетают разом, каждая со своей скоростью, и тормозят, не вылетая за дальность порыва.
static func _jet(at: Vector3, dir: Vector3, n: int, life: float, mesh: Mesh, m: Material, size: Vector2, points := false) -> void:
	var pm := ParticleProcessMaterial.new()
	var speed := Balance.GUST_RANGE * 2.0 / life
	pm.direction = dir
	pm.spread = Balance.GUST_ANGLE * 0.85
	pm.flatness = 0.75
	pm.initial_velocity_min = speed * 0.25
	pm.initial_velocity_max = speed
	pm.damping_min = speed / life
	pm.damping_max = speed / life
	pm.gravity = Vector3(0, 0.8, 0)
	pm.scale_min = size.x
	pm.scale_max = size.y
	pm.particle_flag_align_y = points
	if not points: pm.angle_min = -180.0; pm.angle_max = 180.0
	pm.scale_curve = Fx.shared("cv_jet", func() -> CurveTexture: return Fx.curve([Vector2(0, 0.25), Vector2(0.45, 1), Vector2(1, 0.75)])) as CurveTexture
	var p := Fx.particles(n, life, mesh, m, pm)
	p.one_shot = true
	p.explosiveness = 0.85
	Fx._add(p, at)
	p.emitting = true
	Fx._die(p, life + 0.3)

# ------------------------------------------------------------ рассечение
const RUSH := 0.08                    ## за столько секунд голова росчерка проносится через всю линию
const DRAFT := 1.2                    ## с такого расстояния к линии тянет пыль, м
## Откуда летит росчерк: 1 слева направо от хозяина, -1 справа налево, и насколько наклонён вниз, градусов. Идут по кругу, подряд одинаковых нет.
const TURNS: Array[Vector2] = [Vector2(-1, 5), Vector2(1, 5), Vector2(-1, 21), Vector2(1, 5), Vector2(-1, 5), Vector2(1, 21)]
## Что летит вместе с главным росчерком: насколько выше по экрану, насколько сдвинут вперёд, иной наклон, доля длины и ширины, на сколько секунд отстаёт.
const MATES: Array[Array] = [[0.55, 0.25, -5.0, 0.66, 0.24, 0.018], [-0.50, -0.45, 6.0, 0.58, 0.22, 0.030]]

## Росчерк ветра: полоса, вдоль которой проносится острая голова. way: куда летит, lean: куда выгнут, wait: сколько ждёт. params: поля шейдера stroke. Исчезает сам.
static func stroke(at: Vector3, way: Vector3, lean: Vector3, wait: float, params: Dictionary) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = Fx.shared("strip", func() -> PlaneMesh: var q := PlaneMesh.new(); q.size = Vector2.ONE; q.subdivide_width = 24; return q)
	var all := {rush = RUSH, stay = 0.34, own = randf(), t = -wait}
	all.merge(params, true)
	m.material_override = Fx.mat(SH_STROKE, all)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.extra_cull_margin = all.get("far", 6.0)
	m.basis = Basis(way, lean, way.cross(lean))
	Fx._add(m, at)
	var end: float = all.rush + all.stay
	var tw := m.create_tween()
	tw.tween_method(_dial(m, "t"), -wait, end, wait + end)
	tw.tween_callback(m.queue_free)
	return m

## Каким цветом рисовать росчерк: сам, самое яркое место и пыль под ним. Лёд берём синее самого льда: черта яркая, иначе она просто белая.
static func _paints(m: Mage, with: int) -> Array[Color]:
	var c := tint(m, with)
	if with < 0: c = Color(c.r * 0.55, c.g * 0.80, c.b)
	return [c, Color(1.0, 0.86, 0.52) if with > 0 else Color(0.95, 1.0, 0.98), Color(0.74, 0.84, 0.82).lerp(c, 0.35)]

## Частицы разом вдоль всей черты с серединой at: летят туда же, куда росчерк. size: от и до.
static func _row(at: Vector3, way: Vector3, far: float, n: int, life: float, m: Material, speed: float, up: float, size: Vector2) -> void:
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(far * 0.45, 0.10, 0.22)
	pm.direction = Vector3.RIGHT
	pm.spread = 25.0
	pm.initial_velocity_min = speed * 0.3
	pm.initial_velocity_max = speed
	pm.damping_min = speed
	pm.damping_max = speed * 1.6
	pm.gravity = Vector3(0, up, 0)
	pm.angle_min = -40.0
	pm.angle_max = 40.0
	pm.scale_min = size.x
	pm.scale_max = size.y
	pm.scale_curve = Fx.shared("cv_burst", func() -> CurveTexture: return Fx.curve([Vector2(0, 0.45), Vector2(0.25, 1), Vector2(1, 1.25)])) as CurveTexture
	var p := Fx.particles(n, life, Fx.quad(Vector2.ONE), m, pm)
	p.one_shot = true
	p.explosiveness = 0.9
	p.randomness = 0.5
	p.basis = Basis(way, Vector3.UP, way.cross(Vector3.UP).normalized()).orthonormalized()
	Fx._add(p, at)
	p.emitting = true
	Fx._die(p, life + 0.3)

## Рассечение: воздух и пыль стягивает к линии, и вдоль неё, как взмах огромного клинка, проносится росчерк ветра. Каждый раз с другой стороны.
static func rift(r: Rift) -> void:
	var paint := _paints(r.source, r.source.gale())
	var c := paint[0]
	var n: int = r.source.get_meta("strokes", 0)
	r.source.set_meta("strokes", n + 1)
	var turn := TURNS[n % TURNS.size()]
	var flat := r.along * turn.x
	var lean := Vector3.UP.cross(r.along)                             # от хозяина
	var tilt := func(deg: float) -> Vector3: return flat * cos(deg_to_rad(deg)) + Vector3.DOWN * sin(deg_to_rad(deg))
	var way: Vector3 = tilt.call(turn.y)
	var at := r.global_position + Vector3.UP * Balance.CHEST
	var mid := at + Vector3.UP * maxf(0.0, r.long * 0.5 * tan(deg_to_rad(turn.y)) - Balance.CHEST + 0.12)      # нижний конец не уходит под пол
	# до удара: струйка воздуха во всю длину и пыль, которую к ней тянет
	var air := wisps({color = c, far = r.long, wide = 0.40, thin = 0.022, turns = 0.30, spin = 1.6, energy = 1.6, fade = 0.0, gone = -0.45})
	air.basis = Basis.looking_at(flat)
	Fx._add(air, at - flat * r.long * 0.5)
	var dirt := MeshInstance3D.new()
	dirt.mesh = Fx.shared("plane2", func() -> PlaneMesh: var q := PlaneMesh.new(); q.size = Vector2(2, 2); return q)
	var ground := PackedFloat32Array()
	for i in 13:
		var p := r.global_position + flat * r.long * (i / 12.0 - 0.5)
		ground.append(0.0 if Place.now and Place.now.over(p) > 0.0 else 1.0)
	dirt.material_override = Fx.mat(SH_DRAFT, {color = paint[2], far = r.long, wide = DRAFT, ground = ground})
	dirt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dirt.basis = Basis(flat, Vector3.UP, flat.cross(Vector3.UP)) * Basis.from_scale(Vector3(r.long * 0.5, 1.0, DRAFT))
	Fx._add(dirt, Vector3(at.x, 0.045, at.z))
	for q: Node in [air, dirt]: r.tree_exiting.connect(q.queue_free)
	var tw := air.create_tween().set_parallel()
	tw.tween_method(_dial(air, "fade"), 0.0, 1.0, 0.06)
	tw.tween_method(_dial(air, "wide"), 0.40, 0.05, Balance.RIFT_DELAY).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	dirt.create_tween().tween_method(_dial(dirt, "t"), 0.0, 1.0, Balance.RIFT_DELAY)
	# сам росчерк: в миг удара голова на середине линии. Струйку она съедает на лету
	var wait := Balance.RIFT_DELAY - RUSH * 0.5
	tw.tween_method(_dial(air, "gone"), -0.45, 1.0, RUSH).set_delay(wait)
	var far := r.long / cos(deg_to_rad(turn.y))
	var all: Array[MeshInstance3D] = [stroke(mid, way, lean, wait, {color = c, bright = paint[1], far = far, wide = Balance.RIFT_THICK * 2.5, bend = 0.5, energy = 2.3})]
	for q: Array in MATES:
		var to: Vector3 = tilt.call(turn.y + q[2])
		all.append(stroke(mid + (lean * 0.9 + Vector3.UP * 0.4) * q[0] + way * q[1], to, lean, wait + q[5], {color = c, bright = paint[1], far = far * q[3], wide = Balance.RIFT_THICK * 2.5 * q[4], bend = 0.3, energy = 2.0, nose = 1.0}))
	r.struck.connect(func(got: Array[Fighter]) -> void:
		var with := of_rift(r)
		var now := _paints(r.source, with)
		var hue := now[0]
		for m in all:
			var mt := m.material_override as ShaderMaterial
			mt.set_shader_parameter("color", hue)
			mt.set_shader_parameter("bright", now[1])
		dirt.create_tween().tween_method(_dial(dirt, "t"), 1.0, 2.0, 0.30)
		var l := Fx.light(mid, hue, 3.2, 5.5, 0.20)
		l.create_tween().tween_property(l, "position", mid + way * r.long * 0.35, 0.08)
		for k: float in [0.0, 0.36]: Fx.sparks(mid + way * far * k, way, hue, 5, 15.0, 6.0, 0.9, 0.22, 0.0)
		if with > 0: _row(mid, way, far, 24, 0.36, Fx.fire_mat(1.4, 0.25), 9.0, 3.0, Vector2(0.25, 0.65))
		elif with < 0:
			IceGroundFx.crumbs(mid - way * far * 0.45, mid + way * far * 0.45, 0.22, IceFx.of(r.source), 34)
			_row(Vector3(at.x, 0.4, at.z), flat, r.long, 12, 0.7, IceFx.mist_mat(IceFx.of(r.source), 0.14), 3.0, 0.0, Vector2(0.5, 1.0))
		Fx.add_shake(0.10)
		for m in got: _nick(m, way, lean, now, with))

## Кого задел росчерк: короткая черта поперёк тела, в ту же сторону.
static func _nick(m: Fighter, way: Vector3, lean: Vector3, paint: Array[Color], with: int) -> void:
	stroke(m.chest(), (way + Vector3.DOWN * 0.3).normalized(), lean, 0.0, {color = paint[0], bright = paint[1], far = 1.9, wide = 0.16, bend = 0.1, nose = 0.5, rush = 0.04, stay = 0.22, energy = 4.0})
	Fx.sparks(m.chest(), way, paint[0], 14, 12.0, 24.0, 1.1, 0.28, 3.0)
	if with > 0: Fx.fire_burst(m.chest(), 0.5, 8, 3.0, 0.42)
	Fx.add_shake(0.16)
	Fx.hit_stop(0.04)

## Прежнее рассечение, разрыв: на уровне груди вспыхивает черта, раскрывается веретеном от конца до конца и смыкается. На земле под ней тень: видно место.
static func tear(r: Rift) -> void:
	var c := tint(r.source, r.source.gale())
	var at := r.global_position + Vector3.UP * Balance.CHEST
	var line := slit(at, r.along, {color = c, far = r.long, energy = 9.0, reach = 0.05, halo = 0.5})
	var shade := MeshInstance3D.new()
	shade.mesh = Fx.shared("plane2", func() -> PlaneMesh: var q := PlaneMesh.new(); q.size = Vector2(2, 2); return q)
	shade.material_override = Fx.mat(SH_SHADE, {opacity = 0.0})
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shade.basis = Basis(r.along, Vector3.UP, r.along.cross(Vector3.UP)) * Basis.from_scale(Vector3(r.long * 0.5, 1.0, Balance.RIFT_THICK))
	Fx._add(shade, Vector3(at.x, 0.03, at.z))
	var tw := line.create_tween().set_parallel()
	tw.tween_method(_dial(line, "reach"), 0.05, 1.0, 0.06).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_method(_dial(line, "energy"), 9.0, 3.5, 0.14).set_delay(0.04)
	tw.tween_method(_dial(line, "halo"), 0.5, 0.15, 0.14).set_delay(0.04)
	shade.create_tween().tween_method(_dial(shade, "opacity"), 0.0, 0.5, 0.08)
	for n: Node in [line, shade]: r.tree_exiting.connect(n.queue_free)
	r.struck.connect(func(got: Array[Fighter]) -> void:
		var hue := tint(r.source, of_rift(r))
		tw.kill()
		for q: Array in [["color", hue], ["reach", 1.0], ["energy", 5.0]]: (line.material_override as ShaderMaterial).set_shader_parameter(q[0], q[1])
		var go := line.create_tween()
		go.tween_method(_dial(line, "open"), 0.0, 0.28, 0.045).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		go.tween_interval(0.05)
		go.tween_method(_dial(line, "open"), 0.28, 0.0, 0.13).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		go.tween_method(_dial(line, "fade"), 1.0, 0.0, 0.12)
		go.tween_callback(line.queue_free)
		var out := line.create_tween().set_parallel()
		out.tween_method(_dial(line, "halo"), 0.32, 0.08, 0.28)
		out.tween_method(_dial(line, "energy"), 5.0, 2.5, 0.3)
		var down := shade.create_tween()
		down.tween_interval(0.12)
		down.tween_method(_dial(shade, "opacity"), 0.5, 0.0, 0.2)
		down.tween_callback(shade.queue_free)
		Fx.light(at, hue, 7.0, 7.0, 0.26)
		for i in 5:
			var p := at + r.along * r.long * 0.21 * (i - 2)
			Fx.sparks(p, r.along * (1.0 if i >= 2 else -1.0), hue, 6, 13.0, 7.0, 1.0, 0.24, 0.0)
			shed(p, r.along * (1.0 if i >= 2 else -1.0) + Vector3.UP * 0.5, r.source, of_rift(r))
		Fx.add_shake(0.22)
		for m in got: cut(m, r.along, hue, r.lit))

## Кого рассекло: ровная черта сквозь тело вдоль разреза, и время на миг встаёт.
static func cut(m: Fighter, along: Vector3, c: Color, lit: bool) -> void:
	var g := slit(m.chest(), along, {color = c.lerp(Color.WHITE, 0.4), far = 2.4, energy = 6.0, thin = 0.024, halo = 0.14})
	var tw := g.create_tween()
	tw.tween_method(_dial(g, "reach"), 0.3, 1.0, 0.05)
	tw.tween_method(_dial(g, "fade"), 1.0, 0.0, 0.16).set_ease(Tween.EASE_IN)
	tw.tween_callback(g.queue_free)
	for side: float in [1.0, -1.0]: Fx.sparks(m.chest(), along * side, c, 16, 13.0, 18.0, 1.2, 0.3, 3.0)
	if lit: Fx.fire_burst(m.chest(), 0.5, 9, 3.0, 0.45)
	Fx.add_shake(0.3)
	Fx.hit_stop(0.05)

# ------------------------------------------------------------ волна
## Цвет ветра в руках: свой, а в огненном и ледяном режиме огненный и ледяной. Разрез и волна берут стихию режима всегда, остальные по правилу.
static func hue(m: Mage) -> Color: return tint(m, m.gale(true))

## Дуга, как у разреза: остриём вперёд (-Z), половина ширины единица.
static func arc(c: Color, energy: float, at := Vector3.ZERO) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = Fx.shared("sickle", Fx._sickle)
	m.material_override = Fx.mat(Fx.SH_BLADE, {color = c, energy = energy})
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.position = at
	return m

## Воздух тянется со всех сторон к одной точке: что-то сильное копится.
static func pull(c: Color, radius: float, n := 30, life := 0.3) -> GPUParticles3D:
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE_SURFACE
	pm.emission_sphere_radius = radius
	pm.radial_velocity_min = -radius / life
	pm.radial_velocity_max = -radius / life * 0.6
	pm.tangential_accel_min = 10.0
	pm.tangential_accel_max = 18.0
	pm.gravity = Vector3.ZERO
	pm.particle_flag_align_y = true
	pm.scale_min = 0.4
	pm.scale_max = 0.9
	pm.scale_curve = Fx.curve([Vector2(0, 0), Vector2(0.4, 1), Vector2(1, 0.3)])
	var p := Fx.particles(n, life, Fx.quad(Vector2(0.05, 0.34)), Fx.spark_mat(c, 3.0), pm)
	p.local_coords = true
	return p

## Замах волны: серп копится у бедра за спиной, расходится на три дуги и в последний миг проносится вперёд. on: тело мага, side: с какого бока.
static func gather(m: Mage, on: Node3D, side: float) -> void:
	var c := hue(m)
	var g := Node3D.new()
	g.position = Vector3.UP * Balance.CHEST
	g.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var fan: Array[MeshInstance3D] = []
	for e: float in [6.0, 3.5, 3.5]: fan.append(arc(c, 0.0)); fan[-1].set_meta("e", e); g.add_child(fan[-1])
	var air := pull(c, 1.1)
	air.position.z = -0.5
	g.add_child(air)
	var tick := Fx.Ticker.new()
	tick.each = func(_dt: float) -> void:
		if m.act != Mage.Act.WAVE: g.queue_free(); return
		var f := clampf(m.act_time / Balance.WAVE_WINDUP, 0.0, 1.0)
		var wide := lerpf(0.35, 0.95, f)
		# вперёд у тела смотрит +Z, у дуги -Z, отсюда пол-оборота
		g.rotation.y = PI + side * deg_to_rad(lerpf(70.0, 128.0, smoothstep(0.0, 0.4, f)) * (1.0 - smoothstep(0.76, 1.0, f)))
		for i in 3:
			fan[i].scale = Vector3(wide, 1.0, wide)
			fan[i].position = Vector3(0, [0.0, 0.42, -0.42][i] * f, -0.42 - 0.10 * f)
			(fan[i].material_override as ShaderMaterial).set_shader_parameter("energy", float(fan[i].get_meta("e")) * (0.25 + 0.75 * f * f))
	g.add_child(tick)
	on.add_child(g)
	tick.each.call(0.0)

## Бросок волны. Из-под ног бьёт пыль, а дальше её ведёт rides.
static func wave(p: Projectile) -> void:
	Fx.add_shake(0.12)
	Fx.dust(p.source.global_position + Vector3.UP * 0.1, -p.vel.normalized(), 10, 4.5, 1.0, 0.5)
	_rides(p)

## Чего нет у разреза: о камень волна высекает искры во всю ширину, колонна рассекает её надвое, а в конце пути дуги не застывают, а проносятся дальше и тают.
static func _rides(p: Projectile) -> void:
	p.turned.connect(func() -> void: _strikes(p, p.global_position, p.vel.normalized(), 2.6))
	p.parted.connect(func(rest: Projectile) -> void:
		Fx.blade(rest)
		if rest.lit: rest.caught_fire.emit()
		_rides(rest))
	p.burst.connect(func(at: Vector3, normal: Vector3, _t: Fighter) -> void:
		if normal == Vector3.UP: _spent(at, p.vel.normalized(), p.radius, _of(p)); return
		_strikes(p, at, p.vel.normalized(), p.radius)
		Fx.add_shake(0.2))

## Волна ударила о камень: искры и пыль там, где она его коснулась.
static func _strikes(p: Projectile, at: Vector3, dir: Vector3, wide: float) -> void:
	for u: float in [-0.75, -0.5, -0.25, 0.0, 0.25, 0.5, 0.75]:
		var off := dir.cross(Vector3.UP) * u * wide
		var w := Combat.ray(p, at + off - dir * 0.6, at + off + dir * 1.4)
		if not w.is_empty(): _scrape(w, dir, _of(p))

static func _of(p: Projectile) -> Color: return Fx.FIRE if p.lit else IceFx.of(p.source) if p.iced else Fx.wind_of(p.source)

## Лезвие ветра чиркнуло по камню: искры отлетают вбок и назад, сыплется пыль.
static func _scrape(w: Dictionary, dir: Vector3, c: Color) -> void:
	var n: Vector3 = w.normal
	Fx.sparks(w.position, (n + dir.bounce(n) * 0.6).normalized(), c, 9, 10.0, 34.0, 1.1, 0.32, 12.0)
	Fx.dust(w.position, n, 4, 2.6, 0.8, 0.55)

## Волна выдохлась: три дуги отрываются от места, где кончился её путь, тормозят и тают, вперёд уносит последние струи.
static func _spent(at: Vector3, dir: Vector3, wide: float, c: Color) -> void:
	var g := Node3D.new()
	g.basis = Basis.looking_at(dir)
	var fan: Array[ShaderMaterial] = []
	for y: float in [0.0, 0.42, -0.42]:
		var a := arc(c, 5.0 if y == 0.0 else 3.0, Vector3(0, y, absf(y) * 0.35))
		a.scale = Vector3(wide, 1.0, wide)
		g.add_child(a)
		fan.append(a.material_override)
	Fx._add(g, at)
	var tw := g.create_tween().set_parallel()
	tw.tween_property(g, "position", at + dir * 1.7, 0.34).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(g, "scale", Vector3(1.10, 0.35, 1.0), 0.34)
	for mt in fan: tw.tween_method(func(k: float) -> void: mt.set_shader_parameter("fade", k), 1.0, 0.0, 0.32).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.chain().tween_callback(g.queue_free)
	for u: float in [-0.7, 0.0, 0.7]: Fx.sparks(at + dir.cross(Vector3.UP) * u * wide, dir, c, 7, 12.0, 9.0, 1.0, 0.34, 0.0)

# ------------------------------------------------------------ ураган
## Труба радиусом 1 и высотой 1, по кругу 48 граней. UV.y: 0 у земли, 1 верх.
static func _tube() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 48
	var rows := 8
	for i in n + 1:
		var a := TAU * i / n
		for k in rows + 1:
			st.set_uv(Vector2(float(i) / n, float(k) / rows))
			st.add_vertex(Vector3(sin(a), float(k) / rows, cos(a)))
	for i in n:
		for k in rows:
			var b := i * (rows + 1) + k
			for q: int in [b, b + rows + 1, b + 1, b + 1, b + rows + 1, b + rows + 2]: st.add_index(q)
	return st.commit()

## Обломок камня: шесть кривых вершин, гранёный.
static func pebble(i: int) -> ArrayMesh:
	return Fx.shared("pebble%d" % (i % 4), func() -> ArrayMesh:
		var rng := RandomNumberGenerator.new()
		rng.seed = 40 + i % 4
		var v: Array[Vector3] = []
		for d: Vector3 in [Vector3.UP, Vector3.RIGHT, Vector3.BACK, Vector3.LEFT, Vector3.FORWARD, Vector3.DOWN]:
			v.append(d * rng.randf_range(0.35, 0.65) + Vector3(rng.randf_range(-0.12, 0.12), rng.randf_range(-0.12, 0.12), rng.randf_range(-0.12, 0.12)))
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for k in 4:
			var a := 1 + k
			var b := 1 + (k + 1) % 4
			for q: Vector3 in [v[0], v[b], v[a], v[5], v[a], v[b]]: st.add_vertex(q)
		st.generate_normals()
		return st.commit()) as ArrayMesh

static func _rock() -> StandardMaterial3D:
	return Fx.shared("pebble_mat", func() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.40, 0.40, 0.45)
		m.roughness = 1.0
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		return m) as StandardMaterial3D

## Частицы в кольце у стены урагана: крутятся вместе с узлом, в котором лежат.
static func _whirl(on: Node3D, n: int, life: float, mesh: Mesh, m: Material, size: Vector2, inner: float, rise: float) -> GPUParticles3D:
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_axis = Vector3.UP
	pm.emission_ring_radius = 1.0
	pm.emission_ring_inner_radius = inner
	pm.emission_ring_height = 0.1
	pm.direction = Vector3.UP
	pm.spread = 14.0
	pm.initial_velocity_min = rise * 0.3
	pm.initial_velocity_max = rise
	pm.gravity = Vector3.ZERO
	pm.scale_min = size.x
	pm.scale_max = size.y
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	pm.scale_curve = Fx.shared("cv_whirl", func() -> CurveTexture: return Fx.curve([Vector2(0, 0), Vector2(0.25, 1), Vector2(0.75, 0.9), Vector2(1, 0)])) as CurveTexture
	var p := Fx.particles(n, life, mesh, m, pm)
	p.local_coords = true
	p.position.y = 0.2
	on.add_child(p)
	return p

## Ураган: прозрачная стена, граница и полосы пыли на земле, по кругу летят лезвия, пыль и обломки. Чужой другого оттенка, горящий рыжий, ледяной голубой.
static func storm(s: WindStorm) -> void:
	var c := Fx.wind_of(s.source)
	var wall := MeshInstance3D.new()
	wall.mesh = Fx.shared("storm_tube", _tube)
	var wm := Fx.mat(SH_STORM, {color = c})
	wall.material_override = wm
	wall.extra_cull_margin = 3.0
	var ground := MeshInstance3D.new()
	ground.mesh = Fx.shared("plane2", func() -> PlaneMesh: var q := PlaneMesh.new(); q.size = Vector2(2, 2); return q)
	var gm := Fx.mat(SH_STORM_FLOOR, {color = c})
	ground.material_override = gm
	ground.position.y = 0.045
	# две карусели: лезвия и огонь быстрые, пыль и камни отстают
	var fast := Node3D.new()
	var slow := Node3D.new()
	for n: Node3D in [wall, ground, fast, slow]: s.add_child(n)
	for n: MeshInstance3D in [wall, ground]: n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var cuts: Array[ShaderMaterial] = []
	for i in 5:
		var a := TAU * i / 5.0
		var b := arc(c, 0.0, Vector3(sin(a), 0, cos(a)) * [0.80, 0.66, 0.84, 0.60, 0.74][i] + Vector3.UP * [0.9, 1.5, 0.5, 1.1, 1.9][i])
		b.basis = Basis.looking_at(Vector3(-cos(a), 0, sin(a))) * Basis(Vector3.BACK, [0.25, -0.3, 0.1, 0.35, -0.15][i])
		fast.add_child(b)
		cuts.append(b.material_override)
	var rocks: Array[MeshInstance3D] = []
	for i in 14:
		var k := MeshInstance3D.new()
		k.mesh = pebble(i)
		k.material_override = _rock()
		k.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		k.set_meta("at", Vector3(randf() * TAU, randf_range(0.25, 2.3), randf_range(0.70, 1.0)))
		k.set_meta("size", randf_range(0.14, 0.42))
		slow.add_child(k)
		rocks.append(k)
	var dirt := _whirl(slow, 26, 1.0, Fx.quad(Vector2.ONE), Fx.shared("dust", func() -> ShaderMaterial: return Fx.mat(Fx.SH_DUST, {color = Color(0.36, 0.35, 0.34), opacity = 0.30})) as ShaderMaterial, Vector2(0.8, 1.5), 0.75, 1.4)
	# карусель растянута до размера бури, и частицы вместе с ней: поэтому размеры тут мелкие
	var fire := _whirl(fast, 90, 0.5, Fx.quad(Vector2.ONE), Fx.fire_mat(1.3, 0.10), Vector2(0.07, 0.19), 0.90, 2.6)
	var snow := _whirl(fast, 60, 0.8, IceFx.splinter(), IceFx.ice_shared(IceFx.of(s.source), 1.6), Vector2(0.09, 0.22), 0.70, 2.2)
	var l := OmniLight3D.new()
	l.position.y = 1.6
	l.light_color = c
	s.add_child(l)
	var hum := Sfx.loop("hurricane_loop", s, -14.0)
	var turned := [randf()]
	var size := [0.0]                  # вид дорастает до настоящего размера за миг
	var live := func(dt: float) -> void:
		var hue := c.lerp(Fx.FIRE, clampf(s.heat * 1.4, 0.0, 1.0)).lerp(IceFx.of(s.source), clampf(s.frost * 1.4, 0.0, 1.0))
		var r := s.radius() * maxf(smoothstep(0.0, 0.22, size[0]), 0.01)       # ровно ноль нельзя: движок ругается на сжатые в точку частицы
		size[0] += dt
		turned[0] += dt * lerpf(0.45, 0.95, s.spin)
		wall.scale = Vector3(r, lerpf(1.3, 2.9, s.spin), r)
		ground.scale = Vector3(r, 1.0, r) * 1.08
		for mt: ShaderMaterial in [wm, gm]: mt.set_shader_parameter("color", hue); mt.set_shader_parameter("turned", turned[0])
		wm.set_shader_parameter("grow", s.spin)
		wm.set_shader_parameter("bright", Color(1.0, 0.86, 0.5).lerp(Color(0.95, 1.0, 0.98), 1.0 - s.heat))
		fast.rotation.y -= dt * TAU * lerpf(0.5, 1.15, s.spin)
		slow.rotation.y -= dt * TAU * lerpf(0.3, 0.62, s.spin)
		fast.scale = Vector3(r, 1.0, r); dirt.scale = Vector3(r, 1.0, r)
		for i in cuts.size():
			var b := fast.get_child(i) as MeshInstance3D
			b.scale = Vector3(0.24, 1.0, 0.24)
			cuts[i].set_shader_parameter("color", hue)
			cuts[i].set_shader_parameter("energy", lerpf(0.8, 2.8, s.spin))
		for k in rocks:
			var at: Vector3 = k.get_meta("at")
			k.position = Vector3(sin(at.x), 0, cos(at.x)) * r * at.z + Vector3.UP * at.y * lerpf(0.25, 1.0, s.spin) * (1.0 + 0.12 * sin(s.age * 5.0 + at.x * 7.0))
			k.scale = Vector3.ONE * float(k.get_meta("size")) * smoothstep(0.0, 0.5, s.age)
			k.rotation += Vector3(3.1, 2.3, 4.7) * dt
		fire.emitting = s.heat > 0.12
		snow.emitting = s.frost > 0.12
		l.light_color = hue
		l.light_energy = lerpf(0.8, 2.4, s.spin) + 2.6 * s.heat
		l.omni_range = r * 1.9
		hum.volume_db = lerpf(-12.0, 1.0, s.spin)
		hum.pitch_scale = lerpf(0.72, 1.18, s.spin)
	var tick := Fx.Ticker.new()
	tick.each = live
	s.add_child(tick)
	live.call(0.0)
	var leave := func(time: float, wide: float, high: float) -> void:
		tick.queue_free()
		for p: GPUParticles3D in [dirt, fire, snow]: p.emitting = false
		var tw := s.create_tween().set_parallel()
		tw.tween_property(wall, "scale", wall.scale * Vector3(wide, high, wide), time).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		tw.tween_property(ground, "scale", ground.scale * Vector3(wide, 1.0, wide), time).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		tw.tween_property(l, "light_energy", 0.0, time)
		tw.tween_property(hum, "volume_db", -50.0, time * 1.4)
		for mt: ShaderMaterial in cuts + [wm, gm]: tw.tween_method(func(k: float) -> void: mt.set_shader_parameter("fade", k), 1.0, 0.0, time)
		for k in rocks:
			tw.tween_property(k, "position", k.position * Vector3(wide * 1.25, 0.0, wide * 1.25), time * 1.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
			tw.tween_property(k, "scale", Vector3.ZERO, time * 0.6).set_delay(time * 0.9)
	s.faded.connect(func() -> void: leave.call(0.35, 1.05, 0.2))
	s.burst.connect(func(got: Array[Fighter]) -> void:
		leave.call(0.32, 1.55, 0.55)
		_scatter(s, l.light_color, got))

## Ураган разлетелся: удар воздуха во все стороны, пыль валом и струи наружу.
static func _scatter(s: WindStorm, c: Color, got: Array[Fighter]) -> void:
	var at := s.global_position
	var r := s.radius()
	Fx.ring(at, r * 1.7, c, 0.42, 0.8 + 1.3 * s.spin)
	Fx.light(at + Vector3.UP * 1.4, c, 2.0 + 6.0 * s.spin, r * 2.2, 0.3)
	for i in 8:
		var d := Vector3.FORWARD.rotated(Vector3.UP, TAU * (i + 0.5) / 8.0)
		Fx.dust(at + d * r * 0.8 + Vector3.UP * 0.2, d, 5, 3.0 + 7.0 * s.spin, 1.4, 0.65)
		Fx.sparks(at + d * r * 0.7 + Vector3.UP, d, c, 7, 8.0 + 10.0 * s.spin, 22.0, 1.3, 0.36, 1.0)
		if s.heat > 0.3: Fx.fire_burst(at + d * r * 0.85 + Vector3.UP * 0.6, 0.9, 6, 5.0, 0.45)
		elif s.frost > 0.3: IceFx.shards(at + d * r * 0.8 + Vector3.UP * 0.9, d, IceFx.of(s.source), 5, 11.0, 26.0, 0.28, 0.6)
	Fx.add_shake(0.12 + 0.3 * s.spin)
	if not got.is_empty() and s.spin > 0.5: Fx.hit_stop(0.045)
	for m in got: Fx.sparks(m.chest(), (m.global_position - at).normalized(), c, 14, 13.0, 30.0, 1.2, 0.32, 2.0)
	Sfx.play("hurricane_burst", at, lerpf(-6.0, 3.0, s.spin), lerpf(1.25, 0.95, s.spin))

# ------------------------------------------------------------ веер разрезов
## Замах веера: пять лезвий лежат в руках стопкой и раскрываются, остриями туда, куда полетят. ready: пока true, веер держится.
static func unfold(m: Mage, on: Node3D, ready: Callable) -> void:
	var c := hue(m)
	var g := Node3D.new()
	g.position = Vector3.UP * (Balance.CHEST + 0.05)
	g.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var fan: Array[MeshInstance3D] = []
	for i in Balance.BLADE_FAN_COUNT: fan.append(arc(c, 0.0)); g.add_child(fan[-1])
	var air := pull(c, 0.9, 26, 0.26)
	air.position.z = 0.7
	g.add_child(air)
	var side := deg_to_rad(Balance.BLADE_FAN_ANGLE) * 0.5
	var tick := Fx.Ticker.new()
	tick.each = func(_dt: float) -> void:
		if not ready.call(): g.queue_free(); return
		var f := clampf(m.act_time / Balance.BLADE_FAN_WINDUP, 0.0, 1.0)
		var long := lerpf(0.26, 0.62, smoothstep(0.0, 0.9, f))
		for i in fan.size():
			var a := side * (2.0 * i / (fan.size() - 1) - 1.0) * smoothstep(0.12, 0.92, f)
			var d := Vector3(sin(a), 0, cos(a))
			# дуга стоит вдоль луча, выпуклой стороной наружу веера
			fan[i].basis = Basis(d, Vector3.UP, d.cross(Vector3.UP)) * Basis.from_scale(Vector3(long, 1.0, long * (0.85 if i * 2 < fan.size() else -0.85)))
			fan[i].position = d * (0.34 + long) + Vector3.UP * 0.05 * (i - 2) * (1.0 - f)
			(fan[i].material_override as ShaderMaterial).set_shader_parameter("energy", lerpf(1.2, 6.0, f * f))
	g.add_child(tick)
	on.add_child(g)
	tick.each.call(0.0)

## Веер брошен: пять обычных разрезов, а свет и толчок одни на всех.
static func fan(m: Mage, all: Array[Projectile]) -> void:
	var c := hue(m)
	for i in all.size():
		var p := all[i]
		Fx.blade(p)
		for l: OmniLight3D in p.find_children("*", "OmniLight3D", true, false): l.visible = i == 0
		# соседние дуги заходят одна на другую: каждая тусклее одиночной, иначе вместо веера белая полоса
		for q: MeshInstance3D in p.find_children("*", "MeshInstance3D", true, false):
			var mt := q.material_override as ShaderMaterial
			if mt and mt.shader == Fx.SH_BLADE: mt.set_shader_parameter("energy", float(mt.get_shader_parameter("energy")) * 0.5)
		p.caught_fire.connect(func() -> void: Sfx.play("flame_start", p.global_position, -7.0, 1.4))
		p.sliced.connect(func(t: Fighter) -> void: Sfx.play("blade_hit", t.chest()))
		if p.lit: p.caught_fire.emit()
	Fx.light(m.muzzle() + m.facing() * 1.2, c, 4.0, 6.0, 0.18)
	Fx.dust(m.global_position + m.facing() * 0.5 + Vector3.UP * 0.1, m.facing(), 12, 5.0, 1.1, 0.5)
	Fx.add_shake(0.14)
	Sfx.play("blade_fan", m.chest(), 0.0, 1.0 if m.is_player else 0.92)

# ------------------------------------------------------------ шаг ветра
## Струи ветра, которые вьются вокруг прямой, вперёд это -Z. params: поля шейдера wisp.
static func wisps(params: Dictionary) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = Fx.shared("wisps", func() -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rng := RandomNumberGenerator.new()
		rng.seed = 11
		var n := 48
		for i in 8:
			var own := Vector2((i + rng.randf_range(-0.25, 0.25)) / 8.0, rng.randf())
			for k in n + 1:
				for side in 2: st.set_uv(Vector2(float(k) / n, side)); st.set_uv2(own); st.add_vertex(Vector3.ZERO)
			for k in n:
				var b := i * (n + 1) * 2 + k * 2
				for q: int in [b, b + 2, b + 1, b + 1, b + 2, b + 3]: st.add_index(q)
		return st.commit())
	m.material_override = Fx.mat(SH_WISP, params)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.custom_aabb = AABB(Vector3(-2, -2, -Balance.WIND_STEP_FAR - 1.0), Vector3(4, 4, Balance.WIND_STEP_FAR + 2.0))
	return m

## Маг становится ветром: тела не видно, вперёд рвётся витое остриё с дугами, до самого старта тянется спираль, а на месте старта хлопает воздух.
static func step(q: WindStep) -> void:
	var m := q.mage
	var body := m.visual()
	var start := m.global_position
	var c := tint(m, q.with)
	var ahead := Basis.looking_at(q.way)
	# старт: воздух хлопает туда, где только что стоял маг, и на миг остаётся его силуэт
	Fx.ring(start, 1.6, c, 0.30, 2.4)
	Fx.dust(start + Vector3.UP * 0.15, -q.way, 14, 5.5, 1.2, 0.55)
	Fx.sparks(start + Vector3.UP * 1.1, -q.way, c, 18, 9.0, 60.0, 1.1, 0.32, 1.0)
	_ghost(body, q.way, c)
	Fx.add_shake(0.10)
	Sfx.play("wind_step", start, 0.0, 1.0 if m.is_player else 0.93)
	body.visible = false
	# остриё летит вместе с телом
	var head := Node3D.new()
	head.basis = ahead
	head.position = Vector3.UP * 1.05
	var parts: Array[MeshInstance3D] = [
		Fx.twist({color = c, far = 3.0, wide = 0.66, nose = 1.0, turns = 0.7, spin = 7.0, torn = 0.4, energy = 2.4}),
		Fx.twist({color = c, far = 2.4, wide = 0.34, nose = 1.0, turns = 1.0, spin = 9.0, torn = 0.2, energy = 3.2})]
	parts[0].position.z = 1.7; parts[1].position.z = 1.2
	var rotor := Node3D.new()
	for k in 3:
		var a := arc(c, 4.0, Vector3(0, 0, -0.35))
		a.scale = Vector3(0.85, 1.0, 0.85)
		var spoke := Node3D.new()
		spoke.rotation.z = PI * k / 3.0
		spoke.add_child(a)
		rotor.add_child(spoke)
		parts.append(a)
	for n: Node3D in [parts[0], parts[1], rotor]: head.add_child(n)
	var l := OmniLight3D.new()
	l.light_color = c; l.light_energy = 3.2; l.omni_range = 5.5
	head.add_child(l)
	m.add_child(head)
	head.reset_physics_interpolation()
	# след: струи вьются от старта до острия, потом расплетаются и тают с начала
	var tail := wisps({color = c, far = 0.05, wide = 0.62})
	tail.basis = ahead
	Fx._add(tail, start + Vector3.UP * 1.05)
	var look := [q.with, c]              # что горит или леденеет сейчас и какого оно цвета
	var shed_ := [0]                     # сколько раз по дороге уже сыпалось
	var tick := Fx.Ticker.new()
	tick.each = func(dt: float) -> void:
		var here := m.get_global_transform_interpolated().origin
		var far := Field.flat(here - start).length()
		if q.with != look[0]:
			look[0] = q.with; look[1] = tint(m, q.with)
			l.light_color = look[1]
			for p in parts + ([tail] as Array[MeshInstance3D]): (p.material_override as ShaderMaterial).set_shader_parameter("color", look[1])
		(tail.material_override as ShaderMaterial).set_shader_parameter("far", maxf(0.05, far))
		rotor.rotation.z -= dt * 26.0
		if far < 1.1 * (shed_[0] + 1): return
		shed_[0] += 1
		Fx.dust(Vector3(here.x, 0.12, here.z), -q.way, 4, 2.4, 0.9, 0.5)
		shed(here + Vector3.UP * 1.0, -q.way, m, q.with, 5)
	head.add_child(tick)
	var hits := func(t: Fighter, side: Vector3) -> void:
		_spent(t.chest(), side, 0.75, look[1])
		Fx.sparks(t.chest(), side, look[1], 24, 13.0, 34.0, 1.2, 0.34, 2.0)
		Fx.dust(t.global_position + Vector3.UP * 0.1, side, 6, 4.0, 1.0, 0.5)
		if q.with > 0: Fx.fire_burst(t.chest(), 0.5, 9, 3.0, 0.45)
		Fx.add_shake(0.24)
		Fx.hit_stop(0.04)
		Sfx.play("gust", t.chest(), 1.0, 1.5)
	q.struck.connect(hits)
	q.landed.connect(func(stone: bool) -> void:
		q.struck.disconnect(hits)
		body.visible = true
		var at := m.global_position
		head.queue_free()
		_spent(at + Vector3.UP * 1.05 + q.way * 0.3, q.way, 0.7, look[1])
		Fx.ring(at, 1.1, look[1], 0.22, 1.8)
		Fx.glow(m.chest(), look[1], 1.7, 0.16, 2.2)
		if stone:
			var w := Combat.ray(m, m.chest(), m.chest() + q.way * 1.6)
			if not w.is_empty(): _scrape(w, q.way, look[1]); Fx.dust(w.position, w.normal, 10, 3.0, 1.0, 0.6)
			Fx.add_shake(0.3)
			Sfx.play("bolt_wall", at, 0.0, 0.7)
		var mt := tail.material_override as ShaderMaterial
		mt.set_shader_parameter("far", maxf(0.05, Field.flat(at - start).length()))
		var tw := tail.create_tween().set_parallel()
		tw.tween_method(_dial(tail, "loose"), 0.0, 1.0, 0.55).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tw.tween_method(_dial(tail, "gone"), 0.0, 1.0, 0.55)
		tw.tween_method(_dial(tail, "fade"), 1.0, 0.0, 0.55).set_ease(Tween.EASE_IN)
		tw.chain().tween_callback(tail.queue_free), CONNECT_ONE_SHOT)

## Силуэт мага на месте старта: ветер стягивает его вперёд, и он тает.
static func _ghost(v: MageVisual, way: Vector3, c: Color) -> void:
	if DisplayServer.get_name() == "headless": return
	var g := MeshInstance3D.new()
	g.mesh = v.body.bake_mesh_from_current_skeleton_pose()
	var gm := Fx.mat(Fx.SH_GHOST, {color = c, a = 0.9})
	g.material_override = gm
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	Fx.world.add_child(g)
	g.global_transform = v.body.get_global_transform_interpolated()
	var tw := g.create_tween().set_parallel()
	tw.tween_property(g, "global_position", g.global_position + way * 1.1, 0.24).set_ease(Tween.EASE_IN)
	tw.tween_method(func(k: float) -> void: gm.set_shader_parameter("a", k), 0.9, 0.0, 0.24)
	tw.chain().tween_callback(g.queue_free)
