class_name FoeFx
## Эффекты щита, лука, копья, молота и дымовой шашки. Кирпичики те же, что у остальных эффектов: Fx.

const IRON := Color(1.0, 0.88, 0.66)
const WOOD := Color(0.95, 0.62, 0.30)
const ARROW_LONG := 0.86
const SH_AIM := preload("res://assets/shaders/aim.gdshader")
const SH_QUAKE := preload("res://assets/shaders/quake_mark.gdshader")
const SPEAR_LONG := 2.6
const AIR := Color(1.0, 0.20, 0.30)          ## воздушный разрез орка
const CUT_WIDE := 1.9                         ## серп рисуется во столько раз шире, чем задевает: концы у него тонкие
const CHARGED := Color(1.0, 0.76, 0.32)       ## заряженная стрела сильного лучника

## Показать всё по разу, пока экран чёрный: видеокарта соберёт шейдеры заранее, а не посреди боя.
static func warm(at: Vector3) -> void:
	Fx._add(arrow_model(), at)
	Fx._add(spear_model(), at)
	Fx._add(stone_model(), at)
	smoke(at)
	var mark := cut_mark(0.8, 0.5)
	Fx._add(mark, at)
	fade_mark(mark)
	for m: Array in [[aim_mesh(), Fx.mat(SH_AIM)], [aim_mesh(), Fx.mat(SH_QUAKE)], [aim_mesh(), Fx.mat(ThiefVisual.SH_GHOST)], [_tail_mesh(), _tail_mat()]]:
		var n := MeshInstance3D.new()
		n.mesh = m[0]
		n.material_override = m[1]
		Fx._add(n, at)
	guard(at, Vector3.UP)

## Удар пришёлся в щит и отскочил.
static func guard(at: Vector3, n: Vector3) -> void:
	Fx.glow(at, IRON, 0.9, 0.12, 2.2)
	Fx.sparks(at, n, IRON, 10, 7.0, 55.0, 0.9, 0.3)

## Щит отбросило: дальше он открыт.
static func guard_open(at: Vector3, away: Vector3) -> void:
	Fx.glow(at, IRON, 2.2, 0.2, 3.0)
	Fx.sparks(at, away, IRON, 26, 10.0, 70.0, 1.2, 0.45)
	Fx.add_shake(0.3)
	Fx.hit_stop(0.05)

## Ударили щитом.
static func bash(at: Vector3, way: Vector3) -> void:
	Fx.glow(at, IRON, 1.6, 0.14, 2.2)
	Fx.sparks(at, way, IRON, 12, 7.0, 60.0, 1.0, 0.3)
	Fx.dust(at, way, 6, 3.5, 0.8, 0.4)
	Fx.add_shake(0.34)
	Fx.hit_stop(0.05)

# ------------------------------------------------------------ молот и дым
## Молот ударил в землю: волна идёт по кругу, до самого края.
static func quake(at: Vector3, r := Balance.QUAKE_RADIUS) -> void:
	Fx.ring(at, r * 1.05, Color(1.0, 0.78, 0.50), Balance.QUAKE_TIME * 1.7, 3.2)
	Fx.ring(at, r * 0.65, Color(1.0, 0.92, 0.80), Balance.QUAKE_TIME * 1.2, 2.2)
	Fx.scorch(at, r * 0.42, 6.0)
	for i in 8:
		var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 8.0)
		Fx.dust(at + way * r * 0.35 + Vector3.UP * 0.12, way, 5, 9.0, 1.3, 0.6)
	Fx.sparks(at + Vector3.UP * 0.1, Vector3.UP, IRON, 34, 9.0, 75.0, 1.3, 0.6, 14.0)
	Fx.glow(at + Vector3.UP * 0.4, IRON, 2.6, 0.16, 2.4)
	Fx.add_shake(0.55)
	Fx.hit_stop(0.05)

## Красные искры от того, кто в ярости.
static func embers(on: Node3D) -> GPUParticles3D:
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 30.0
	pm.initial_velocity_min = 1.0
	pm.initial_velocity_max = 2.4
	pm.gravity = Vector3(0, 1.5, 0)
	pm.scale_min = 0.6
	pm.scale_max = 1.2
	pm.particle_flag_align_y = true
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(0.28, 0.5, 0.22)
	var p := Fx.particles(18, 0.55, Fx.quad(Vector2(0.05, 0.24)), Fx.spark_mat(ShamanCircle.RAGE), pm)
	p.position.y = 0.8
	on.add_child(p)
	return p

## Молот погасил снаряд.
static func swat(at: Vector3) -> void:
	Fx.glow(at, IRON, 2.0, 0.16, 3.0)
	Fx.sparks(at, Vector3.UP, IRON, 18, 8.0, 90.0, 1.1, 0.4)

## Дымовая шашка: большое серое облако, держится почти четыре секунды.
static func smoke(at: Vector3) -> void:
	var wide := Balance.SMOKE_WIDE
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 180.0
	pm.initial_velocity_min = wide * 0.5
	pm.initial_velocity_max = wide * 2.2
	pm.gravity = Vector3(0, 0.25, 0)
	pm.damping_min = wide * 1.0
	pm.damping_max = wide * 1.6
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	pm.scale_min = 2.2
	pm.scale_max = 3.8
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.6
	pm.scale_curve = Fx.shared("cv_dust", func() -> CurveTexture: return Fx.curve([Vector2(0, 0.35), Vector2(1, 1)])) as CurveTexture
	var p := Fx.particles(80, 3.6, Fx.quad(Vector2.ONE), Fx.shared("smoke_bomb", func() -> ShaderMaterial: return Fx.mat(Fx.SH_DUST, {color = Color(0.42, 0.42, 0.50), opacity = 0.55})), pm)
	p.one_shot = true
	p.explosiveness = 0.92
	Fx._add(p, at + Vector3.UP * 0.7)
	p.emitting = true
	Fx._die(p, 4.2)
	Fx.glow(at + Vector3.UP * 0.4, Color(0.9, 0.9, 1.0), 1.6, 0.14, 2.0)

# ------------------------------------------------------------ стрела
static func plain(c: Color, shine := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.8
	if shine > 0.0: m.emission_enabled = true; m.emission = c; m.emission_energy_multiplier = shine
	return m

static func _stick(r0: float, r1: float, long: float, sides: int) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r1; c.bottom_radius = r0; c.height = long; c.radial_segments = sides; c.rings = 0
	return c

## Стрела остриём к -Z, середина в нуле. Толще настоящей, иначе с высоты камеры её не видно. Чуть светится сама по той же причине.
static func arrow_model() -> Node3D:
	var root := Node3D.new()
	var half := ARROW_LONG * 0.5
	var lay := Basis(Vector3.RIGHT, -PI * 0.5)                      # цилиндр стоит вдоль Y, кладём его остриём вперёд
	var parts := [
		["arrow_shaft", func() -> Mesh: return _stick(0.016, 0.016, ARROW_LONG - 0.10, 5), Color(0.72, 0.48, 0.26), 0.35, Transform3D(lay, Vector3(0, 0, 0.05))],
		["arrow_head", func() -> Mesh: return _stick(0.042, 0.0, 0.14, 4), Color(0.86, 0.90, 0.98), 0.7, Transform3D(lay, Vector3(0, 0, -half + 0.07))]]
	for i in 3:
		parts.append(["arrow_feather", func() -> Mesh: var b := BoxMesh.new(); b.size = Vector3(0.008, 0.055, 0.17); return b, Color(0.92, 0.30, 0.22) if i == 0 else Color(0.94, 0.90, 0.82), 0.5,
			Transform3D(Basis(Vector3.BACK, TAU * i / 3.0), Vector3(0, 0, half - 0.11)) * Transform3D(Basis(), Vector3(0, 0.036, 0))])
	for p: Array in parts:
		var m := MeshInstance3D.new()
		m.mesh = Fx.shared(p[0], p[1])
		m.material_override = Fx.shared("%s%s" % [p[0], (p[2] as Color).to_html()], func() -> StandardMaterial3D: return plain(p[2], p[3]))
		m.transform = p[4]
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(m)
	return root

## Тяжёлая стрела: та же, но вся светится, каждый кусок своим цветом.
static func heavy_arrow_model(heat := 0) -> Node3D:
	var root := arrow_model()
	_paint(root, heat)
	return root

## Цвет заряда: золотой, огненный (1) или ледяной (-1).
static func charge_color(heat: int) -> Color: return Color(1.0, 0.30, 0.05) if heat > 0 else Color(0.35, 0.75, 1.0) if heat < 0 else CHARGED

static func _paint(root: Node3D, heat: int) -> void:
	var c := charge_color(heat)
	var hot: Material = Fx.shared("arrow_charged%d" % heat, func() -> StandardMaterial3D: return plain(c, 2.2))
	var white: Material = Fx.shared("arrow_charged_tip%d" % heat, func() -> StandardMaterial3D: return plain(c.lerp(Color.WHITE, 0.7), 4.0))
	for i in root.get_child_count(): (root.get_child(i) as MeshInstance3D).material_override = white if i == 1 else hot

## Брошенное копьё остриём к -Z.
static func spear_model() -> Node3D:
	var root := Node3D.new()
	var lay := Basis(Vector3.RIGHT, -PI * 0.5)
	for p: Array in [["lance_grip", func() -> Mesh: return _stick(0.045, 0.040, 0.66, 6), Color(0.32, 0.21, 0.14), 0.25, Transform3D(lay, Vector3(0, 0, SPEAR_LONG * 0.5 - 0.33))],
		["lance_guard", func() -> Mesh: return _stick(0.06, 0.24, 0.10, 10), Color(0.72, 0.50, 0.20), 0.5, Transform3D(lay, Vector3(0, 0, SPEAR_LONG * 0.5 - 0.70))],
		["lance_cone", func() -> Mesh: return _stick(0.135, 0.030, 1.55, 8), Color(0.16, 0.42, 0.43), 0.45, Transform3D(lay, Vector3(0, 0, -SPEAR_LONG * 0.5 + 1.02))],
		["lance_tip", func() -> Mesh: return _stick(0.045, 0.0, 0.26, 6), Color(0.86, 0.90, 0.98), 0.9, Transform3D(lay, Vector3(0, 0, -SPEAR_LONG * 0.5 + 0.13))]]:
		var m := MeshInstance3D.new()
		m.mesh = Fx.shared(p[0], p[1])
		m.material_override = Fx.shared(p[0] + "_mat", func() -> StandardMaterial3D: return plain(p[2], p[3]))
		m.transform = p[4]
		root.add_child(m)
	return root

static func heat_of(p: Arrow) -> int: return 1 if p.lit else -1 if p.iced else 0

## Булыжник, чуть приплюснутый. n: который из трёх.
static func stone_model(n := 0) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = Fx.shared("goblin_stone", func() -> SphereMesh: var s := SphereMesh.new(); s.radius = 0.12; s.height = 0.21; s.radial_segments = 6; s.rings = 3; return s)
	m.material_override = Fx.shared("goblin_stone_mat", func() -> StandardMaterial3D: return plain(Color(0.62, 0.64, 0.70), 0.22))
	m.basis = Basis.from_euler(Vector3(0.7 * n, 1.9 * n, 0.4)) * Basis.from_scale(Vector3(1.15, 0.90, 1.0))
	return m

## Камень летит дугой и крутится. Рисуется отдельно от стрелы: сам снаряд по-прежнему идёт прямо на высоте груди.
static func stone(p: Arrow, far: float) -> void:
	var root := Node3D.new()
	p.add_child(root)
	root.add_child(stone_model(randi() % 3))
	var tail := MeshInstance3D.new()
	tail.mesh = _tail_mesh()
	tail.material_override = Fx.shared("stone_tail_mat", func() -> ShaderMaterial: return Fx.mat(Fx.SH_BOLT, {color = Color(0.72, 0.74, 0.80), energy = 0.7}))
	tail.basis = Basis.looking_at(p.vel.normalized()) * Basis.from_scale(Vector3(1.3, 1.0, 0.45))
	tail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.add_child(tail)
	var high := 0.08 * far
	var from := p.global_position
	var axis := p.vel.normalized().cross(Vector3.UP)
	var tw := root.create_tween()
	tw.tween_method(func(k: float) -> void:
		if not is_instance_valid(p): return
		var q := clampf(Place.flat(p.global_position - from).length() / maxf(far, 0.1), 0.0, 2.0)
		# развёрнутый порывом летит назад уже прямо
		var y := 0.0 if p.source is Mage else maxf(4.0 * high * q * (1.0 - q), 0.12 - Balance.CHEST)
		root.position.y = y
		tail.position.y = y
		root.basis = Basis(axis, -k * 14.0), 0.0, 6.0, 6.0)
	p.turned.connect(func() -> void: Fx._turned(p))
	p.burst.connect(func(at: Vector3, normal: Vector3, target: Fighter) -> void:
		var hit := at + Vector3.UP * root.position.y
		if target == null and not p.snapped and not p.eaten:
			# упал и откатился
			var m := stone_model(1)
			Fx._add(m, Vector3(hit.x, 0.09, hit.z))
			m.create_tween().tween_property(m, "position", m.position + Place.flat(normal if normal.y < 0.5 else p.vel).normalized() * 0.5, 0.45).set_ease(Tween.EASE_OUT)
			Fx._die(m, 4.0)
			Fx.dust(hit, normal, 5, 2.0, 0.6, 0.4)
			return
		Fx.sparks(hit, normal, Color(0.80, 0.80, 0.84), 12, 5.0, 80.0, 1.0, 0.4, 12.0)
		Fx.dust(hit, normal, 5, 2.2, 0.6, 0.35))

## Дубина раскрученного хобгоблина прошла треть круга серединой в сторону way.
static func whirl(who: Fighter, way: Vector3, reach: float, time: float) -> void:
	Fx._steel(who.global_position + Vector3.UP * 1.0 * who.tall(), Basis.looking_at(way) * Basis.from_scale(Vector3(-1.0, 1.0, 1.0)), reach, 62.0, time, 1.3)
	Fx.dust(who.global_position + way * reach * 0.7 + Vector3.UP * 0.1, way.cross(Vector3.UP), 3, 3.0, 0.8, 0.45)

# ------------------------------------------------------------ воздушные разрезы орка
## След в воздухе: два серпа, остриём вперёд (-Z). tilt: наклон.
static func cut_mark(tilt: float, size: float) -> Node3D:
	var root := Node3D.new()
	for q: Array in [[0.0, 6.0, 1.0], [0.16, 2.4, 0.88]]:
		var m := MeshInstance3D.new()
		m.mesh = Fx.shared("sickle", Fx._sickle)
		m.material_override = Fx.mat(Fx.SH_BLADE, {color = AIR, energy = q[1]})
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.rotation.z = tilt + q[0]
		m.position.z = q[0]
		m.scale = Vector3(size, 1.0, size * 1.25) * q[2]
		root.add_child(m)
	return root

static func fade_mark(root: Node3D, time := 0.16) -> void:
	var tw := root.create_tween().set_parallel()
	for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", false, false): tw.tween_method(func(k: float) -> void: (m.material_override as ShaderMaterial).set_shader_parameter("fade", k), 1.0, 0.0, time)
	tw.chain().tween_callback(root.queue_free)

static func air_cut(p: AirCut) -> void:
	var size := p.radius * CUT_WIDE
	var root := cut_mark(AirCut.TILT[p.turn], size)
	root.basis = Basis.looking_at(p.vel.normalized())
	p.add_child(root)
	# за ним тянутся бледные копии: вырастают уже на лету, чтобы не торчать из спины орка
	for i in 2:
		var g := cut_mark(AirCut.TILT[p.turn], size * (0.90 - 0.14 * i))
		g.create_tween().tween_property(g, "position:z", 0.42 * (i + 1), 0.05 * (i + 1)).set_delay(0.06)
		for m: MeshInstance3D in g.get_children(): (m.material_override as ShaderMaterial).set_shader_parameter("energy", 1.4 - 0.6 * i)
		root.add_child(g)
	var l := OmniLight3D.new()
	l.light_color = AIR
	l.light_energy = 2.2
	l.omni_range = 4.0
	root.add_child(l)
	p.turned.connect(func() -> void: Fx._turned(p))
	p.burst.connect(func(at: Vector3, normal: Vector3, target: Fighter) -> void:
		p.remove_child(root)
		root.basis = Basis.looking_at(p.vel.normalized())
		Fx._add(root, at)
		for g: Node in root.get_children(): if g is OmniLight3D: g.queue_free()
		for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false): m.create_tween().tween_method(func(k: float) -> void: (m.material_override as ShaderMaterial).set_shader_parameter("fade", k), 1.0, 0.0, 0.14)
		Fx._die(root, 0.2)
		if target:
			Fx._gash(at, AIR)
			Fx.sparks(at, p.vel.normalized(), AIR, 18, 9.0, 45.0, 1.1, 0.35)
			Fx.add_shake(0.16)
		elif normal != Vector3.UP: Fx.sparks(at, normal, AIR, 10, 5.0, 70.0, 0.9, 0.3); Fx.dust(at, normal, 6, 2.5, 0.8, 0.5))

static func _model_of(p: Arrow) -> Node3D:
	if p.act == Knight.Act.THROW: return spear_model()
	if not p.hard: return arrow_model()
	var m := heavy_arrow_model(heat_of(p))
	m.scale = Vector3(3.4, 3.4, 1.7)
	return m

static func _tail_mesh() -> Mesh: return Fx.shared("arrow_tail", func() -> PlaneMesh: var q := PlaneMesh.new(); q.size = Vector2(0.15, 2.4); q.center_offset = Vector3(0, 0, 1.25); return q)
static func _tail_mat() -> Material: return Fx.shared("arrow_tail_mat", func() -> ShaderMaterial: return Fx.mat(Fx.SH_BOLT, {color = Color(1.0, 0.80, 0.55), energy = 1.1}))
## Полоска в метр вперёд от начала: линия прицела.
static func aim_mesh() -> Mesh: return Fx.shared("aim_line", func() -> PlaneMesh: var q := PlaneMesh.new(); q.size = Vector2.ONE; q.center_offset = Vector3(0, 0, 0.5); return q)

static func arrow(p: Arrow) -> void:
	var root := Node3D.new()
	root.basis = Basis.looking_at(p.vel.normalized())
	p.add_child(root)
	var body := _model_of(p)
	root.add_child(body)
	var tail := MeshInstance3D.new()
	tail.mesh = _tail_mesh()
	tail.material_override = _tail_mat()
	tail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(tail)
	if p.hard:
		tail.scale = Vector3(4.2, 1.0, 2.2)
		var g := MeshInstance3D.new()
		g.mesh = Fx.quad(Vector2.ONE * 1.6)
		g.material_override = Fx.shared("arrow_charged_glow", func() -> ShaderMaterial: return Fx.mat(Fx.SH_GLOW, {color = CHARGED, energy = 2.0}))
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if p.act != Knight.Act.THROW: root.add_child(g)
		var l := OmniLight3D.new()
		l.light_color = CHARGED
		l.light_energy = 3.0
		l.omni_range = 5.0
		root.add_child(l)
		if p.charged:
			var glow := func(heat: int) -> Material: return Fx.shared("arrow_charged_glow%d" % heat, func() -> ShaderMaterial: return Fx.mat(Fx.SH_GLOW, {color = charge_color(heat), energy = 2.0}))
			# взяла стихию или погасла: перекрашивается вся и вспыхивает
			var dress := func() -> void:
				var heat := heat_of(p)
				_paint(body, heat)
				g.material_override = glow.call(heat)
				tail.material_override = Fx.shared("arrow_tail%d" % heat, func() -> ShaderMaterial: return Fx.mat(Fx.SH_BOLT, {color = charge_color(heat), energy = 1.8}))
				l.light_color = charge_color(heat)
				Fx.glow(p.global_position, charge_color(heat), 2.6, 0.18, 2.6)
				if heat > 0: Fx.fire_burst(p.global_position, 0.35, 10, 2.4, 0.45)
				elif heat < 0: IceFx.shards(p.global_position, p.vel.normalized(), Fx.ICE, 12, 5.0)
			p.caught_fire.connect(dress)
			p.iced_over.connect(dress)
			p.went_out.connect(dress)
	p.turned.connect(func() -> void: Fx._turned(p))
	p.burst.connect(func(at: Vector3, normal: Vector3, target: Fighter) -> void: _arrow_ends(p, at, normal, target))

static func _arrow_ends(p: Arrow, at: Vector3, normal: Vector3, target: Fighter) -> void:
	var way := p.vel.normalized()
	if p.burnt:
		Fx.fire_burst(at, 0.30, 7, 2.2, 0.4)
		Fx.glow(at, Fx.FIRE, 1.4, 0.2, 2.2)
	elif p.snapped or p.eaten:
		Fx.sparks(at, way, WOOD, 12, 6.0, 80.0, 1.0, 0.45, 12.0)
		Fx.glow(at, Fx.WIND if p.eaten else IRON, 0.8, 0.12, 1.6)
	elif target:
		Fx.sparks(at, normal, IRON, 9, 6.0, 60.0, 0.9, 0.3)
		Fx.glow(at, IRON, 1.0, 0.12, 2.0)
		if p.hard:
			var c := charge_color(heat_of(p))
			Fx.sparks(at, way, c, 40, 12.0, 60.0, 1.5, 0.5)
			Fx.glow(at, c, 3.0, 0.2, 3.0)
			Fx.ring(at, 1.6, c, 0.3, 2.4)
			if p.lit: Fx.fire_burst(at, 0.5, 16, 3.4, 0.5)
			if p.iced: IceFx.shards(at, way, Fx.ICE, 18)
			Fx.add_shake(0.35)
			Fx.hit_stop(0.05)
	else:
		# воткнулась и торчит
		var m := Node3D.new()
		m.add_child(_model_of(p))
		m.basis = Basis.looking_at(way)
		Fx._add(m, at - way * (SPEAR_LONG if p.act == Knight.Act.THROW else ARROW_LONG) * 0.38)
		Fx._die(m, 5.0)
		Fx.dust(at, normal, 5, 2.0, 0.5, 0.4)
