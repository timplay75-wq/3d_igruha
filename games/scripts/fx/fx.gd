extends Node
## Автозагрузка Fx. Эффекты в мире: искры, вспышки, взрывы, копоть, тряска камеры, стоп-кадр.
## Ничего не решает в бою, только рисует.

const MANA_HERO := Color(0.20, 0.62, 1.0)
const MANA_FOE := Color(0.66, 0.30, 1.0)
const FIRE := Color(1.0, 0.42, 0.10)
const WIND := Color(0.56, 1.0, 0.82)
const ICE := Color(0.55, 0.85, 1.0)
const POISON := Color(0.42, 0.95, 0.22)
const HEAL := Color(0.55, 1.0, 0.45)
const STEEL := Color(0.80, 0.88, 1.0)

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
const SH_WIND := preload("res://assets/shaders/wind.gdshader")
const SH_BLADE := preload("res://assets/shaders/blade.gdshader")
const SH_CUT := preload("res://assets/shaders/cut.gdshader")
const SH_SPARK_STILL := preload("res://assets/shaders/gash.gdshader")
const SH_TWIST := preload("res://assets/shaders/twist.gdshader")
const SH_SWEEP := preload("res://assets/shaders/sweep.gdshader")
const SH_ARC := preload("res://assets/shaders/arc.gdshader")
const SH_THRUST := preload("res://assets/shaders/thrust.gdshader")
const SH_RIFT := preload("res://assets/shaders/rift.gdshader")
const SH_GHOST := preload("res://assets/shaders/ghost.gdshader")

var world: Node3D                     ## куда складывать эффекты; ставит сцена дуэли
var shake := 0.0                      ## сейчас трясёт, 0..1; читает камера
var _cache := {}
var closer := 0.0                     ## камера чуть наехала, 0..1; читает камера
var times := DisplayServer.get_name() != "headless" ## трогать ли время: без картинки незачем
var _stop := 0.0                      ## сколько ещё стоять кадру, в настоящих секундах
var _slow := 0.0                      ## и сколько ещё тянуться времени
var _slow_all := 1.0
var _blast_in := 0.0                   ## и когда снова замрёт взрыв: цепочка бочек не должна склеиться в одну паузу
var _moment_in := 0.0                 ## когда снова можно замедлить мощное событие

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func _process(dt: float) -> void:
	shake = maxf(0.0, shake - dt * (1.2 + shake * 3.0))
	_run_time(dt / maxf(Engine.time_scale, 0.001))

## Замершее и замедленное время. real: сколько прошло на самом деле.
func _run_time(real: float) -> void:
	_moment_in = maxf(0.0, _moment_in - real)
	_blast_in = maxf(0.0, _blast_in - real)
	closer = move_toward(closer, 1.0 if _stop + _slow > 0.08 and closer > 0.0 else 0.0, real * (9.0 if _stop + _slow > 0.08 else 3.0))
	if _stop <= 0.0 and _slow <= 0.0: return
	if _stop > 0.0: _stop -= real
	else: _slow -= real
	# под конец время разгоняется плавно
	var k := clampf(_slow / _slow_all / 0.4, 0.0, 1.0) if _slow > 0.0 else 0.0
	Engine.time_scale = STOPPED if _stop > 0.0 else lerpf(1.0, SLOWED, k)
	Sfx.hush(k if Balance.HUSH else 0.0)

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
	_let_go()

func add_shake(k: float) -> void:
	shake = clampf(maxf(shake, k) + minf(shake, k) * 0.3, 0.0, 1.0)

## Короткий стоп-кадр в момент сильного удара.
func hit_stop(sec: float) -> void:
	_halt(sec * Balance.HIT_STOPS)

## Герой попал полностью заряженной атакой. Время замирает на каждом, кого она задела, но не тянется.
func full_hit(at: Vector3) -> void:
	if _on_screen(at): _halt(Balance.FULL_STOP)

## Взрыв: чем он сильнее и шире, тем дольше стоит кадр. Самый мелкий времени не трогает, самый большой его ещё и чуть тянет.
func blast_stop(at: Vector3, radius: float, power: float) -> void:
	var k := clampf(power, 0.0, 1.0) * clampf(radius / 3.5, 0.5, 1.0)
	if k < 0.25 or _blast_in > 0.0 or Balance.BLAST_STOP <= 0.0 or not _on_screen(at): return
	_blast_in = 0.35
	_halt(lerpf(0.03, 0.09, k) * Balance.BLAST_STOP)
	if k > 0.9: slow_down(0.0, 0.18)

## Щит сломан. У своего щита время тянется дольше: успеть отскочить. big: пробил полный фаербол.
func shield_break(at: Vector3, own: bool, big := false) -> void:
	if Balance.BREAK_STOP <= 0.0 or not _on_screen(at): return
	_halt(Balance.BREAK_STOP)
	if Balance.BREAK_SLOW > 0.0: slow_down(0.0, (0.35 if own or big else 0.22) * Balance.BREAK_SLOW)

## Видно ли это место в бою. На заставке время не трогаем.
func _on_screen(at: Vector3) -> bool:
	var rig := get_viewport().get_camera_3d() as CameraRig
	return rig != null and not rig.cinema and rig.outside(at) <= 0.0

const STOPPED := 0.06
const SLOWED := 0.30

func _halt(sec: float) -> void:
	if not times or sec <= 0.0: return
	_stop = maxf(_stop, sec)
	Engine.time_scale = STOPPED

## Замереть на stop секунд, потом slow секунд тянуться. Камера в это время чуть ближе.
func slow_down(stop: float, slow: float) -> void:
	if not times or Balance.SLOW_MO <= 0.0: return
	_halt(stop)
	_slow = maxf(_slow, slow * Balance.SLOW_MO)
	_slow_all = _slow
	closer = maxf(closer, 0.01)

## Вернуть время как есть.
func _let_go() -> void:
	if _stop > 0.0 or _slow > 0.0: Engine.time_scale = 1.0
	_stop = 0.0; _slow = 0.0; closer = 0.0; _moment_in = 0.0; _blast_in = 0.0
	Sfx.hush(0.0)

## Редкое мощное событие. Замедляется, только если его видно и если такого давно не было, иначе в толпе время вязло бы без конца.
func moment(at: Vector3, stop := 0.06, slow := 0.35, always := false) -> void:
	if not Balance.BIG_MOMENTS or _moment_in > 0.0 and not always or not _on_screen(at): return
	_moment_in = 3.0
	slow_down(stop, slow)

# ------------------------------------------------------------ точно вовремя
func perfect(who: Mage, kind: Perfect.Kind, at: Vector3) -> void:
	var held := kind == Perfect.Kind.SHIELD
	var c := Color(0.85, 0.96, 1.0)
	glow(who.chest(), c, 5.0 if held else 3.4, 0.28, 1.7)
	ring(who.global_position, 3.0 if held else 2.2, c, 0.35, 4.0)
	light(who.chest(), c, 9.0 if held else 5.0, 8.0, 0.35)
	if held:
		var out := (at - who.chest()).normalized()
		glow(at, Color.WHITE, 1.4, 0.2, 3.5)
		sparks(at, out, c, 34, 13.0, 75.0, 1.4, 0.5)
		add_shake(0.35)
	word(who.global_position + Vector3.UP * 3.0, "ИДЕАЛЬНО", c)
	Sfx.clear("perfect_shield" if held else "perfect_dodge")
	slow_down(0.10 if held else 0.05, 0.22 if held else 0.40)

## Короткое слово в мире: выскакивает, висит и тает.
func word(at: Vector3, text: String, c: Color) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = Look.BOLD
	l.font_size = 72
	l.outline_size = 18
	l.outline_modulate = Color(0.03, 0.05, 0.09, 0.85)
	l.modulate = c
	l.pixel_size = 0.0062
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.scale = Vector3.ONE * 0.4
	_add(l, at)
	var tw := l.create_tween().set_ignore_time_scale()
	tw.tween_property(l, "scale", Vector3.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.45)
	tw.tween_property(l, "modulate:a", 0.0, 0.25)
	tw.parallel().tween_property(l, "outline_modulate:a", 0.0, 0.25)
	tw.tween_callback(l.queue_free)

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
	tail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(tail)
	var core := MeshInstance3D.new()
	core.mesh = shared("bolt_core", _crystal)
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(core)
	var g := MeshInstance3D.new()
	g.mesh = quad(Vector2(0.95, 0.95))
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(g)
	var l := OmniLight3D.new()
	l.light_energy = 1.6
	l.omni_range = 3.6
	root.add_child(l)
	var paint := func(k: Color) -> void:
		tail.material_override = shared("bolt%s" % k.to_html(), func() -> ShaderMaterial: return mat(SH_BOLT, {color = k, energy = 3.0}))
		core.material_override = shared("core%s" % k.to_html(), func() -> StandardMaterial3D: return _bright(k.lerp(Color.WHITE, 0.45), 2.6))
		g.material_override = shared("bglow%s" % k.to_html(), func() -> ShaderMaterial: return mat(SH_GLOW, {color = k, energy = 0.75}))
		l.light_color = k
	var hue := func() -> Color: return FIRE if p.tint > 0 else IceFx.of(p.source) if p.tint < 0 else _mana_of(p.source)
	paint.call(c if p.tint == 0 else hue.call())
	meets(p)
	# порыв развернул: теперь это снаряд того, кто дунул, и цвет его
	p.turned.connect(func() -> void: _turned(p); paint.call(hue.call()))
	p.burst.connect(func(at: Vector3, normal: Vector3, target: Fighter) -> void:
		var now: Color = hue.call()
		if p.burnt: fire_burst(at, 0.35, 7, 2.4, 0.45); glow(at, FIRE, 1.6, 0.2, 2.4)
		glow(at, now, 1.5 if target else 1.0, 0.18, 3.5)
		sparks(at, normal, now, 14 if target else 9, 7.0, 65.0)
		light(at, now, 3.0, 4.0, 0.2))

## Столкнулся в воздухе с чужим снарядом: короткая вспышка между ними, искры в стороны поперёк пути.
func meets(p: Projectile) -> void:
	p.steamed.connect(func(at: Vector3) -> void:
		IceGroundFx.steam(at, 0.6, 9, 0.7)
		Sfx.play("ice_hiss", at, -6.0, 1.2))
	p.clashed.connect(func(at: Vector3) -> void:
		var side := p.vel.normalized().cross(Vector3.UP)
		glow(at, Color.WHITE, 2.2, 0.12, 3.2)
		ring(Vector3(at.x, 0.05, at.z), 1.1, _mana_of(p.source), 0.22, 2.0)
		for s: float in [1.0, -1.0]: sparks(at, side * s, Color.WHITE.lerp(_mana_of(p.source), 0.5), 9, 10.0, 28.0, 1.1, 0.28)
		light(at, Color.WHITE, 4.0, 5.0, 0.16)
		Sfx.play("bolt_wall", at, 2.0, 1.35)
		add_shake(0.08))

func _mana_of(m: Fighter) -> Color: return MANA_HERO if m.is_player else MANA_FOE

func _turned(p: Projectile) -> void:
	glow(p.global_position, WIND, 1.8, 0.18, 2.6)
	sparks(p.global_position, p.vel.normalized(), WIND, 16, 9.0, 50.0, 1.1, 0.35)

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
	meets(p)
	p.turned.connect(func() -> void: _turned(p))
	p.grew.connect(func() -> void:
		fire_burst(p.global_position, p.radius * 1.6, 14, 4.5, 0.45)
		glow(p.global_position, FIRE, 1.6 + p.radius * 4.0, 0.22, 2.8)
		ring(Vector3(p.global_position.x, 0.05, p.global_position.z), 1.5, FIRE, 0.25, 2.2)
		Sfx.play("flame_start", p.global_position, 0.0, 0.85))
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
	p.burst.connect(func(at: Vector3, _n: Vector3, target: Fighter) -> void:
		# хвост догорает сам, без шара
		for q: GPUParticles3D in [trail, emb]:
			var was := q.global_position
			p.remove_child(q)
			_add(q, was)
			q.emitting = false
			_die(q, 0.8)
		if p.eaten: _swallowed(at, p.charge)
		else: explosion(at, p.blast(), minf(1.0, p.charge * p.boom), target != null))

## Фаербол вошёл в вихрь: ветер подхватил огонь, взрыва нет.
func _swallowed(at: Vector3, power: float) -> void:
	fire_burst(at, 0.5 + 0.4 * power, 16, 4.0, 0.45, 6.0)
	sparks(at, Vector3.UP, FIRE, 24, 9.0, 55.0, 1.2, 0.5, -4.0)
	glow(at, FIRE, 2.2 + power, 0.2, 2.6)
	light(at, FIRE, 6.0, 6.0, 0.35)

func explosion(at: Vector3, radius: float, power: float, direct := false) -> void:
	blast_stop(at, radius, power)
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
	var half := p.radius / 0.94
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
	pm.emission_ring_radius = p.radius
	pm.emission_ring_inner_radius = 0.2
	pm.emission_ring_height = 0.0
	var emb := particles(34, 0.5, quad(Vector2(0.05, 0.34)), spark_mat(FIRE), pm)
	p.add_child(emb)
	p.erupted.connect(func() -> void: _erupt(p, rune, rm, l, emb))

func _erupt(p: FirePillar, rune: MeshInstance3D, rm: ShaderMaterial, l: OmniLight3D, emb: GPUParticles3D) -> void:
	var r := p.radius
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
	lt.tween_interval(p.burn - 0.6)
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
	p.snuffed.connect(func() -> void:
		for q: GPUParticles3D in [f, f2]: if q: q.emitting = false
		l.visible = false
		rune.visible = false
		dust(at + Vector3.UP * 0.3, Vector3.UP, 12, 1.8, 1.2, 1.0, true)
		Sfx.play("fizzle", at, -5.0, 0.9))
	var rt := rune.create_tween()
	rm.set_shader_parameter("fill", 0.0)
	rt.tween_method(func(v: float) -> void: rm.set_shader_parameter("alpha", v), 0.8, 0.5, 0.35)
	rt.tween_interval(p.burn - 0.55)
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

# ------------------------------------------------------------ ветер
## Оттенок ветра по хозяину: у героя голубее, у врага сиреневый. Чужой вихрь идёт за тобой, и это надо видеть сразу.
func wind_of(m: Mage) -> Color: return WIND.lerp(MANA_HERO, 0.22) if m.is_player else WIND.lerp(MANA_FOE, 0.55)

## Серп в плоскости земли, остриём вперёд (-Z).
func _crescent() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 18
	for i in n + 1:
		var u := float(i) / n
		var a := lerpf(-1.25, 1.25, u)
		var thick := 0.10 + 0.55 * cos(a) * cos(a)
		for k in 2:
			st.set_uv(Vector2(u, k))
			st.add_vertex(Vector3(sin(a) * 0.95, 0, -cos(a) * 0.62 + 0.25 + thick * k))
	for i in n:
		var b := i * 2
		for q: int in [b, b + 2, b + 1, b + 1, b + 2, b + 3]: st.add_index(q)
	return st.commit()

## Дуга разреза: тонкая и длинная, остриём вперёд (-Z), от края до края две единицы.
func _sickle() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 28
	for i in n + 1:
		var u := 2.0 * i / n - 1.0
		for k in 2:
			st.set_uv(Vector2(float(i) / n, k))
			st.add_vertex(Vector3(u, 0, u * u * 0.42 + (0.03 + 0.30 * (1.0 - u * u)) * k))
	for i in n:
		var b := i * 2
		for q: int in [b, b + 2, b + 1, b + 1, b + 2, b + 3]: st.add_index(q)
	return st.commit()

## Разрез и волна. Весь полёт занимает миг, поэтому глаз видит не дугу, а рассечённый воздух за ней: он гаснет чуть позже.
func blade(p: Projectile) -> void:
	var color := [wind_of(p.source)]
	var big := p.kind == Projectile.Kind.WAVE
	var root := Node3D.new()
	root.basis = Basis.looking_at(p.vel.normalized())
	p.add_child(root)
	var paint: Array[ShaderMaterial] = []
	# вторая дуга чуть наклонена: сбоку разрез не превращается в линию. Волна стоит стеной из трёх дуг
	for q: Array in [[0.0, 9.0, 0.0], [0.05, 5.0, 0.42], [-0.05, 5.0, -0.42]] if big else [[0.0, 7.0, 0.0], [0.22, 3.0, 0.0]]:
		var m := MeshInstance3D.new()
		m.mesh = shared("sickle", _sickle)
		m.rotation.z = q[0]
		m.position = Vector3(0, q[2], absf(q[2]) * 0.35)
		var mt := mat(SH_BLADE, {color = color[0], energy = q[1]})
		m.material_override = mt
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(m)
		paint.append(mt)
	var l := OmniLight3D.new()
	l.light_color = color[0]
	l.light_energy = 5.0 if big else 2.4
	l.omni_range = 6.5 if big else 4.5
	root.add_child(l)
	if big:
		var pm := ParticleProcessMaterial.new()
		pm.direction = Vector3(0, 0.5, 1)
		pm.spread = 30.0
		pm.initial_velocity_max = 2.5
		pm.scale_min = 0.6
		pm.scale_max = 1.3
		pm.angle_min = -180.0
		pm.angle_max = 180.0
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.emission_box_extents = Vector3(0.9, 0.05, 0.1)
		var d := particles(40, 0.5, quad(Vector2.ONE), shared("dust", func() -> ShaderMaterial: return mat(SH_DUST, {color = Color(0.36, 0.35, 0.34), opacity = 0.30})) as ShaderMaterial, pm)
		d.visibility_aabb = AABB(Vector3(-12, -3, -12), Vector3(24, 9, 24))
		d.position.y = 0.2 - p.position.y
		root.add_child(d)
		p.weakened.connect(func() -> void:
			for i in paint.size(): paint[i].set_shader_parameter("energy", (9.0 if i == 0 else 5.0) * p.power)
			sparks(p.global_position, -p.vel.normalized(), color[0], 16, 8.0, 70.0, 1.1, 0.35))
	var trail: Array[MeshInstance3D] = [_cut(p, color[0])]
	var live := func(_dt: float) -> void:
		root.scale = Vector3(p.radius, 1.0, p.radius)
		var mt := trail[0].material_override as ShaderMaterial
		mt.set_shader_parameter("far", maxf(0.05, trail[0].global_position.distance_to(p.global_position)))
		mt.set_shader_parameter("wide_b", p.radius)
	var tick := Ticker.new()
	tick.each = live
	p.add_child(tick)
	live.call(0.0)
	# ветер сбил с пути: старый след остаётся где был, новый начинается отсюда
	p.turned.connect(func() -> void:
		_heal(trail[0])
		trail[0] = _cut(p, color[0])
		sparks(p.global_position, p.vel.normalized(), color[0], 14, 9.0, 50.0, 1.1, 0.3))
	_wear(p, color[0], func(c: Color) -> void:
		color[0] = c
		for mt in paint: mt.set_shader_parameter("color", c)
		(trail[0].material_override as ShaderMaterial).set_shader_parameter("color", c)
		l.light_color = c
		l.light_energy = 4.0 if c == FIRE else 5.0 if big else 2.4,
	func() -> Node:
		var pm := ParticleProcessMaterial.new()
		pm.direction = Vector3.UP
		pm.spread = 40.0
		pm.initial_velocity_max = 1.2
		pm.scale_min = 0.35
		pm.scale_max = 0.7
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.emission_box_extents = Vector3(0.9, 0.05, 0.12)
		var f := particles(90, 0.3, quad(Vector2.ONE), fire_mat(1.6, 0.1), pm)
		f.visibility_aabb = AABB(Vector3(-12, -3, -12), Vector3(24, 9, 24))
		root.add_child(f)
		return f,
	func() -> Node:
		var ice := IceGroundFx.crest(IceFx.of(p.source), big)
		root.add_child(ice)
		return ice)
	p.sliced.connect(func(m: Fighter) -> void:
		_slit(m, p.vel.normalized(), color[0], p.lit, big)
		if p.iced: IceFx.shards(m.chest(), p.vel.normalized() + Vector3.UP * 0.3, color[0], 26 if big else 14, 9.0, 45.0, 0.26, 0.6))
	p.burst.connect(func(at: Vector3, normal: Vector3, _t: Fighter) -> void:
		live.call(0.0)
		_heal(trail[0])
		# дуга не пропадает разом, а истончается
		p.remove_child(root)
		_add(root, at)
		var tw := root.create_tween().set_parallel()
		for mt in paint: tw.tween_method(func(k: float) -> void: mt.set_shader_parameter("fade", k), 1.0, 0.0, 0.13)
		tw.tween_property(l, "light_energy", 0.0, 0.13)
		tw.chain().tween_callback(root.queue_free)
		if normal != Vector3.UP: dust(at, normal, 8, 2.5, 0.9, 0.5))

## Разрез, волну и сверло на лету одевает огонь или лёд. paint красит всё в цвет, fire и ice надевают своё и отдают узел, который потом снимут.
## Лёд и огонь гасят друг друга через пар: сначала остаётся просто ветер.
func _wear(p: Projectile, own: Color, paint: Callable, fire: Callable, ice: Callable) -> void:
	var now := [0, null, null, null]                             # 0 ветер, 1 огонь, 2 лёд; что надето; след на земле
	var put := func(look: int) -> void:
		if now[0] == look: return
		now[0] = look
		if is_instance_valid(now[1]): (now[1] as Node).queue_free()
		if is_instance_valid(now[2]): (now[2] as IceGroundFx.Wake).end(); (now[2] as Node).queue_free()
		if is_instance_valid(now[3]): (now[3] as Node).queue_free()
		now[1] = null
		now[2] = null
		now[3] = null
		var c := IceFx.of(p.source)
		paint.call([own, FIRE, Color(c.r * 0.55, c.g * 0.80, c.b)][look])            # лёд берём синее самого льда: дуга яркая, иначе она просто белая
		if look == 1:
			fire_burst(p.global_position, 0.6, 12, 3.0, 0.4)
			now[1] = fire.call()
		elif look == 2:
			IceFx.mist(p.global_position, 0.5, 4, 0.6, c, 0.2)
			Sfx.play("wind_ice", p.global_position, -7.0 if p.kind == Projectile.Kind.BLADE else -3.0)
			now[1] = ice.call()
			now[2] = IceGroundFx.wake(p)
			if p.deep: now[3] = DeepWindFx.dress(p)
	if p.lit: put.call(1)
	elif p.iced: put.call(2)
	p.caught_fire.connect(put.bind(1))
	p.iced_over.connect(func() -> void:
		if now[0] != 2: IceFx.shards(p.global_position, p.vel.normalized() + Vector3.UP * 0.4, IceFx.of(p.source), 12, 8.0, 60.0, 0.2, 0.5)
		put.call(2))
	p.went_out.connect(func() -> void:
		put.call(0)
		IceGroundFx.steam(p.global_position, 0.7, 10, 0.8)
		Sfx.play("ice_steam", p.global_position, -5.0, 1.3))

func _cut(p: Projectile, c: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = shared("cut", func() -> PlaneMesh: var q := PlaneMesh.new(); q.size = Vector2.ONE; q.subdivide_width = 12; q.subdivide_depth = 6; return q)
	m.material_override = mat(SH_CUT, {color = c, wide_a = p.radius, wide_b = p.radius, far = 0.05})
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.extra_cull_margin = 9.0
	m.basis = Basis.looking_at(p.vel.normalized())
	_add(m, p.global_position)
	return m

## Рассечённый воздух смыкается.
func _heal(m: MeshInstance3D) -> void:
	var tw := m.create_tween()
	tw.tween_method(func(k: float) -> void: (m.material_override as ShaderMaterial).set_shader_parameter("fade", k), 1.0, 0.0, 0.2)
	tw.tween_callback(m.queue_free)

## Разрез прошёл сквозь мага. Сильный ещё и придерживает время.
func _slit(m: Fighter, dir: Vector3, c: Color, lit: bool, strong: bool) -> void:
	_gash(m.chest(), c)
	if strong: _gash(m.chest(), c)
	sparks(m.chest(), dir, c, 40 if strong else 22, 14.0 if strong else 12.0, 35.0, 1.3, 0.35)
	if lit: fire_burst(m.chest(), 0.5, 9, 3.0, 0.45)
	add_shake(0.3 if strong else 0.14)
	if strong: hit_stop(0.05)

## Сектор взмаха: внешний радиус единица, середина смотрит вперёд (-Z).
func _fan(angle := Balance.SWEEP_ANGLE, inner := 0.16) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 40
	for i in n + 1:
		var a := deg_to_rad(lerpf(-angle, angle, float(i) / n))
		for k in 2:
			st.set_uv(Vector2(float(i) / n, k))
			st.add_vertex(Vector3(sin(a), 0, -cos(a)) * (1.0 if k == 0 else inner))
	for i in n:
		var b := i * 2
		for q: int in [b, b + 2, b + 1, b + 1, b + 2, b + 3]: st.add_index(q)
	return st.commit()

## Взмах: режущий край проносится от плеча до плеча. hand: с какой стороны начал, 1 или -1.
func sweep(who: Mage, got: Array[Fighter], lit: bool, hand: float) -> void:
	var c := WindFx.tint(who, who.swept_with)
	var at := who.global_position + Vector3.UP * 1.05
	for i in 3:
		var m := MeshInstance3D.new()
		m.mesh = shared("fan", _fan)
		var mt := mat(SH_SWEEP, {color = c, energy = [4.6, 2.4, 1.6][i], head = 0.0})
		m.material_override = mt
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var size: float = Balance.SWEEP_RANGE * [1.0, 0.86, 0.70][i]
		m.basis = Basis.looking_at(who.facing()) * Basis(Vector3.BACK, [0.0, 0.10, -0.12][i]) * Basis.from_scale(Vector3(hand * size, 1.0, size))
		_add(m, at + Vector3.UP * [0.0, 0.18, -0.16][i])
		var tw := m.create_tween().set_parallel()
		tw.tween_method(func(k: float) -> void: mt.set_shader_parameter("head", k), 0.15, 1.0, 0.09 + 0.02 * i)
		tw.tween_method(func(k: float) -> void: mt.set_shader_parameter("fade", k), 1.0, 0.0, 0.20).set_delay(0.10 + 0.03 * i)
		tw.chain().tween_callback(m.queue_free)
	light(at + who.facing() * 2.0, c, 5.0, 7.0, 0.25)
	for i in 5:
		var d := who.facing().rotated(Vector3.UP, deg_to_rad(Balance.SWEEP_ANGLE) * (i - 2) / 2.2)
		sparks(at + d * Balance.SWEEP_RANGE * 0.8, d.cross(Vector3.UP) * -hand, c, 7, 9.0, 25.0, 1.2, 0.3, 2.0)
		dust(Vector3(at.x, 0.2, at.z) + d * 2.4, d, 4, 5.0, 1.2, 0.55)
		WindFx.shed(at + d * Balance.SWEEP_RANGE * 0.7, d + Vector3.UP * 0.4, who, who.swept_with)
	add_shake(0.16)
	for m in got: _slit(m, (m.global_position - who.global_position).normalized(), c, lit, true)

## Дуга стали: край проносится за время time и гаснет. way: куда смотрит середина дуги и в какой плоскости она лежит.
func _steel(at: Vector3, way: Basis, reach: float, angle: float, time: float, energy: float) -> void:
	var m := MeshInstance3D.new()
	m.mesh = shared("steel%d" % int(angle), func() -> ArrayMesh: return _fan(angle, 0.45))
	var mt := mat(SH_ARC, {color = STEEL, energy = energy, head = 0.0})
	m.material_override = mt
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.basis = way * Basis.from_scale(Vector3.ONE * reach)
	_add(m, at)
	var tw := m.create_tween().set_parallel()
	tw.tween_method(func(k: float) -> void: mt.set_shader_parameter("head", k), 0.0, 1.0, time)
	tw.tween_method(func(k: float) -> void: mt.set_shader_parameter("fade", k), 1.0, 0.0, 0.13).set_delay(time)
	tw.chain().tween_callback(m.queue_free)

## Взмах мечом. hand: с какой стороны начал, 1 справа, -1 слева.
func slash(who: Fighter, reach: float, angle: float, hand: float) -> void:
	var way := Basis.looking_at(who.facing()) * Basis(Vector3.BACK, 0.10 * hand) * Basis.from_scale(Vector3(-hand, 1.0, 1.0))
	_steel(who.global_position + Vector3.UP * 1.12 * who.tall(), way, reach, angle, 0.10, 1.7)

## Удар сверху: дуга от затылка до земли, в конце меч бьёт в камни.
func chop(who: Fighter, reach: float, time: float) -> void:
	var f := who.facing()
	var side := f.cross(Vector3.UP)
	# середина дуги смотрит вперёд и вверх, край идёт сверху вниз
	var mid := (f + Vector3.UP * 0.75).normalized()
	_steel(who.global_position + Vector3.UP * 0.95 * who.tall(), Basis(mid.cross(side), side, -mid), reach, 66.0, time, 2.2)
	get_tree().create_timer(time, false).timeout.connect(func() -> void:
		if world == null or not is_instance_valid(who): return
		var at := who.global_position + f * (reach - 0.35)
		dust(at + Vector3.UP * 0.1, f, 13, 4.2, 1.1, 0.6)
		sparks(at + Vector3.UP * 0.08, Vector3.UP, Color(1.0, 0.82, 0.55), 20, 7.5, 60.0, 1.0, 0.4, 12.0)
		ring(at, 1.25, STEEL, 0.24, 1.5)
		add_shake(0.22))

## Выпад: прямая черта за остриём, пока несёт рывок.
func thrust(k: Fighter, way: Vector3, long: float, time: float) -> void:
	var m := MeshInstance3D.new()
	m.mesh = quad(Vector2(0.55, 1.0))
	var mt := mat(SH_THRUST, {color = STEEL, energy = 1.6})
	m.material_override = mt
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.extra_cull_margin = 6.0
	var from := k.global_position + Vector3.UP * 1.16 + way * 0.8
	_add(m, from)
	var flat := Basis(way.cross(Vector3.UP), way, Vector3.UP)
	var tick := Ticker.new()
	var id := k.get_instance_id()
	var t := [0.0]
	tick.each = func(dt: float) -> void:
		t[0] += dt
		var who := instance_from_id(id) as Fighter
		if who == null: return
		# начало черты подтягивается за рыцарем, иначе она висит через всю арену
		var now := (who.global_position + Vector3.UP * 1.16 - from).dot(way) + 1.55
		var tail := maxf(0.0, now - minf(long, 0.9 + t[0] * 7.0))
		m.basis = flat * Basis.from_scale(Vector3(1.0, maxf(now - tail, 0.05), 1.0))
		m.position = from + way * (now + tail) * 0.5
	m.add_child(tick)
	var tw := m.create_tween()
	tw.tween_interval(time * 0.75)
	tw.tween_method(func(e: float) -> void: mt.set_shader_parameter("energy", e), 1.6, 0.0, 0.18)
	tw.tween_callback(m.queue_free)

## Меч попал. shield: в мана-щит, иначе в тело.
func sword_hit(at: Vector3, dir: Vector3, heavy: bool, shield: bool) -> void:
	if not shield: _gash(at, STEEL, 1.7 if heavy else 1.1, 3.0)
	glow(at, Color(1.0, 0.94, 0.86), 1.7 if heavy else 1.1, 0.12, 2.2)
	sparks(at, dir, Color(1.0, 0.84, 0.58), 24 if heavy else 13, 11.0 if heavy else 7.5, 48.0, 1.0, 0.32)
	add_shake(0.42 if heavy else 0.2)
	hit_stop(0.07 if heavy else 0.03)

## Блеск на клинке за миг до удара: дальше он уже не доворачивает.
func glint(at: Vector3, heavy: bool) -> void:
	var c := Color(1.0, 0.86, 0.62) if heavy else STEEL
	glow(at, c, 1.5 if heavy else 0.7, 0.16, 3.0 if heavy else 1.8)
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	for i in 2:
		var m := MeshInstance3D.new()
		m.mesh = quad(Vector2(0.11, 1.9 if heavy else 0.9))
		m.material_override = mat(SH_SPARK_STILL, {color = c, energy = 6.0 if heavy else 3.5})
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_add(m, at)
		m.global_basis = cam.global_basis * Basis(Vector3.BACK, PI * 0.5 * i + 0.3)
		var tw := m.create_tween()
		tw.tween_property(m, "scale", Vector3(0.05, 0.4, 1.0), 0.2).set_ease(Tween.EASE_IN)
		tw.tween_callback(m.queue_free)

## Рассечение: росчерк ветра (WindFx.rift), разрыв в воздухе (WindFx.tear) или, как было совсем раньше, щель на земле, из которой бьёт стена рассечённого воздуха.
func rift(r: Rift) -> void:
	match Balance.RIFT_LOOK:
		0: WindFx.rift(r); return
		1: WindFx.tear(r); return
	var c := wind_of(r.source)
	var way := Basis(r.along, Vector3.UP, r.along.cross(Vector3.UP))
	var half := r.long * 0.5
	var line := MeshInstance3D.new()
	line.mesh = shared("plane2", func() -> PlaneMesh: var q := PlaneMesh.new(); q.size = Vector2(2, 2); return q)
	line.basis = way * Basis.from_scale(Vector3(half, 1.0, 0.34))
	line.position.y = 0.07
	var lm := mat(SH_RIFT, {color = c, open = 0.0, thick = 0.25, energy = 5.0})
	line.material_override = lm
	line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	r.add_child(line)
	var tw := line.create_tween().set_parallel()
	tw.tween_method(func(k: float) -> void: lm.set_shader_parameter("open", k), 0.05, 1.0, 0.12).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_method(func(k: float) -> void: lm.set_shader_parameter("thick", k), 0.25, 0.7, Balance.RIFT_DELAY).set_ease(Tween.EASE_IN)
	var l := light(r.global_position + Vector3.UP * 0.8, c, 0.1, 6.0, Balance.RIFT_DELAY + 0.4)
	r.struck.connect(func(got: Array[Fighter]) -> void:
		var hue := WindFx.tint(r.source, WindFx.of_rift(r))
		lm.set_shader_parameter("color", hue)
		lm.set_shader_parameter("energy", 9.0)
		var out := r.create_tween().set_parallel()
		out.tween_method(func(k: float) -> void: lm.set_shader_parameter("thick", k), 1.0, 0.12, 0.55).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		out.tween_method(func(k: float) -> void: lm.set_shader_parameter("energy", k), 9.0, 0.0, 0.85)
		for i in 2:
			var m := MeshInstance3D.new()
			m.mesh = shared("quad_up", func() -> QuadMesh: var q := QuadMesh.new(); q.size = Vector2(2, 1); q.center_offset = Vector3(0, 0.5, 0); return q)
			var mt := mat(SH_RIFT, {color = hue, up = 1.0, energy = [6.0, 3.0][i]})
			m.material_override = mt
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			m.basis = way * Basis(Vector3.RIGHT, [0.0, 0.22][i])
			r.add_child(m)
			var up := m.create_tween().set_parallel()
			up.tween_method(func(k: float) -> void: m.scale = Vector3(half, k, 1.0), 0.5, 3.0 - 0.7 * i, 0.10).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
			up.tween_method(func(k: float) -> void: mt.set_shader_parameter("fade", k), 1.0, 0.0, 0.26).set_delay(0.06)
			up.chain().tween_callback(m.queue_free)
		l.light_energy = 8.0
		l.light_color = hue
		for i in 5:
			var at := r.global_position + r.along * half * (i - 2) * 0.42
			sparks(at + Vector3.UP * 0.3, Vector3.UP, hue, 9, 11.0, 22.0, 1.2, 0.4, 8.0)
			dust(at + Vector3.UP * 0.2, Vector3.UP, 4, 3.0, 1.1, 0.6)
			WindFx.shed(at + Vector3.UP * 0.5, Vector3.UP, r.source, WindFx.of_rift(r))
		add_shake(0.22)
		for m in got: _slit(m, Vector3.UP, hue, r.lit, true))

## Закрученная трубка воздуха: ей рисуются и само сверло, и след за ним, и заготовка в руках.
func twist(params: Dictionary) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = shared("tube", func() -> CylinderMesh:
		var c := CylinderMesh.new()
		c.height = 1.0
		c.radial_segments = 18
		c.rings = 20
		c.cap_top = false
		c.cap_bottom = false
		return c)
	m.material_override = mat(SH_TWIST, params)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.extra_cull_margin = Balance.DRILL_RANGE
	return m

## Сверло: витое остриё и короткий хвост с той же резьбой. Всё летит вместе и вместе исчезает, на арене ничего не висит.
func drill(p: Projectile) -> void:
	var c := [wind_of(p.source)]
	var k := p.charge
	var root := Node3D.new()
	root.basis = Basis.looking_at(p.vel.normalized())
	p.add_child(root)
	var long := lerpf(0.8, 1.5, k)
	var wide := lerpf(0.17, 0.32, k)
	var tail := lerpf(1.1, 2.4, k)
	var parts: Array[MeshInstance3D] = []
	for q: Dictionary in [
			{far = long, wide = wide, nose = 1.0, energy = lerpf(1.6, 2.3, k)},
			{far = long * 0.96, wide = wide * 0.8, nose = 1.0, solid = 1.0, energy = lerpf(0.5, 0.6, k)},
			{far = tail, wide = wide * 0.72, nose = -1.0, solid = 1.0, energy = lerpf(0.5, 0.6, k)},
			{far = tail, wide = wide * 0.2, nose = -1.0, solid = 1.0, energy = lerpf(0.9, 1.3, k)}]:
		q.merge({color = c[0], turns = 1.8, spin = 12.0, torn = 0.0})
		var m := twist(q)
		root.add_child(m)
		parts.append(m)
	var born := [p.global_position]
	# хвост не длиннее пути: иначе в первый миг он торчал бы у мага за спиной
	var stretch := func(_dt: float) -> void:
		var now := minf(tail, (born[0] as Vector3).distance_to(p.global_position))
		for i: int in [2, 3]:
			parts[i].position.z = now
			(parts[i].material_override as ShaderMaterial).set_shader_parameter("far", maxf(0.01, now))
	stretch.call(0.0)
	var tick := Ticker.new()
	tick.each = stretch
	p.add_child(tick)
	var l := OmniLight3D.new()
	l.light_color = c[0]
	l.light_energy = lerpf(2.0, 7.0, k)
	l.omni_range = 6.0
	root.add_child(l)
	p.turned.connect(func() -> void:
		born[0] = p.global_position
		root.basis = Basis.looking_at(p.vel.normalized())
		sparks(p.global_position, p.vel.normalized(), c[0], 18, 10.0, 50.0, 1.1, 0.3))
	_wear(p, c[0], func(hue: Color) -> void:
		c[0] = hue
		l.light_color = hue
		for m in parts: (m.material_override as ShaderMaterial).set_shader_parameter("color", hue),
	func() -> Node: return null,
	func() -> Node:
		var ice := IceGroundFx.auger(IceFx.of(p.source), long, wide)
		root.add_child(ice)
		return ice)
	p.sliced.connect(func(m: Fighter) -> void:
		_slit(m, p.vel.normalized(), c[0], p.lit, k > 0.5)
		if p.iced: IceFx.shards(m.chest(), p.vel.normalized() + Vector3.UP * 0.3, c[0], int(12 + 16 * k), 10.0, 40.0, 0.28, 0.6))
	p.burst.connect(func(at: Vector3, normal: Vector3, _t: Fighter) -> void:
		if normal == Vector3.UP: return
		# упёрлось в камень
		dust(at, normal, int(5 + 6 * k), 4.0, 0.9, 0.35)
		sparks(at, normal, c[0], int(10 + 18 * k), 11.0, 60.0, 1.2, 0.25)
		glow(at, c[0], 0.8 + 1.0 * k, 0.10, 3.0)
		add_shake(0.25 * k))

## След на том, кого рассекло: тонкая яркая черта наискосок, на миг.
func _gash(at: Vector3, c: Color, long := 2.6, energy := 7.0) -> void:
	var m := MeshInstance3D.new()
	m.mesh = quad(Vector2(0.16, long))
	m.material_override = mat(SH_SPARK_STILL, {color = c.lerp(Color.WHITE, 0.55), energy = energy})
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add(m, at)
	var cam := get_viewport().get_camera_3d()
	if cam: m.global_basis = cam.global_basis * Basis(Vector3.BACK, (1.0 if randf() < 0.5 else -1.0) * randf_range(0.8, 1.2))
	m.scale = Vector3(1.0, 0.3, 1.0)
	var tw := m.create_tween()
	tw.tween_property(m, "scale", Vector3(0.9, 1.0, 1.0), 0.05)
	tw.tween_property(m, "scale", Vector3(0.02, 1.15, 1.0), 0.16).set_ease(Tween.EASE_IN)
	tw.tween_callback(m.queue_free)

func vortex(v: Vortex) -> void:
	var air := wind_of(v.source)
	var skins: Array[ShaderMaterial] = []
	var body := Node3D.new()
	v.add_child(body)
	# три воронки одна в другой крутятся с разной скоростью
	for q: Array in [[1.0, 3.7, 1.0], [0.68, 3.3, 1.5], [0.40, 2.7, -1.2]]:
		var m := MeshInstance3D.new()
		m.mesh = shared("funnel%.2f" % q[0], func() -> CylinderMesh:
			var c := CylinderMesh.new()
			c.bottom_radius = 0.42 * q[0]
			c.top_radius = 1.12 * q[0]
			c.height = q[1]
			c.radial_segments = 28
			c.rings = 12
			c.cap_top = false
			c.cap_bottom = false
			return c)
		m.position.y = q[1] * 0.5 + 0.05
		var mt := mat(SH_WIND, {color = air, ice = IceFx.of(v.source), spin = q[2], grow = 0.0, energy = 1.0})
		m.material_override = mt
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.add_child(m)
		skins.append(mt)
	# граница на земле: внутри неё режет. Цвет у неё хозяйский, даже когда вихрь горит: огонь врага его не отбирает
	var rim := MeshInstance3D.new()
	rim.mesh = shared("plane2", func() -> PlaneMesh: var q := PlaneMesh.new(); q.size = Vector2(2, 2); return q)
	rim.position.y = 0.05
	var rm := mat(SH_RING, {color = air, energy = 1.8, t = 0.6})
	rim.material_override = rm
	rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	v.add_child(rim)
	var spin := func(n: int, life: float, mesh: Mesh, m: Material, lo: float, hi: float, high: float) -> GPUParticles3D:
		var pm := ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
		pm.emission_ring_axis = Vector3.UP
		pm.emission_ring_radius = 1.0
		pm.emission_ring_inner_radius = 0.6
		pm.emission_ring_height = 0.2
		pm.direction = Vector3.UP
		pm.spread = 12.0
		pm.initial_velocity_min = high * 0.4
		pm.initial_velocity_max = high
		pm.gravity = Vector3.ZERO
		pm.orbit_velocity_min = 0.7
		pm.orbit_velocity_max = 1.2
		pm.scale_min = lo
		pm.scale_max = hi
		pm.angle_min = -180.0
		pm.angle_max = 180.0
		pm.particle_flag_align_y = mesh == quad(Vector2(0.05, 0.34))
		var p := particles(n, life, mesh, m, pm)
		p.local_coords = true
		p.position.y = 0.15
		body.add_child(p)
		return p
	var dirt: GPUParticles3D = spin.call(22, 0.9, quad(Vector2.ONE), shared("dust", func() -> ShaderMaterial: return mat(SH_DUST, {color = Color(0.36, 0.35, 0.34), opacity = 0.30})), 0.6, 1.2, 1.4)
	var lines: GPUParticles3D = spin.call(34, 0.7, quad(Vector2(0.05, 0.34)), spark_mat(air, 2.2), 0.7, 1.5, 4.0)
	var fire: GPUParticles3D = spin.call(64, 0.6, quad(Vector2.ONE), fire_mat(1.2, 0.15), 0.28, 0.62, 5.0)
	fire.emitting = false
	var cold := IceFx.of(v.source)
	var ice: GPUParticles3D = spin.call(34, 0.9, IceFx.splinter(), IceFx.ice_shared(cold, 1.8), 0.22, 0.55, 3.0)
	ice.emitting = false
	var chilly := IceGroundFx.storm(v)
	var far := Balance.VORTEX_REACH
	var am := ParticleProcessMaterial.new()
	am.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	am.emission_ring_axis = Vector3.UP
	am.emission_ring_radius = far
	am.emission_ring_inner_radius = far * 0.6
	am.emission_ring_height = 0.5
	am.gravity = Vector3.ZERO
	am.radial_accel_min = -far * 3.6
	am.radial_accel_max = -far * 2.6
	am.tangential_accel_min = far * 0.9
	am.tangential_accel_max = far * 1.5
	am.scale_min = 0.8
	am.scale_max = 1.7
	am.particle_flag_align_y = true
	var draw := particles(int(18.0 * far), 0.62, quad(Vector2(0.05, 0.34)), spark_mat(air, 1.7), am)
	draw.local_coords = true
	draw.position.y = 0.4
	v.add_child(draw)
	var l := OmniLight3D.new()
	l.light_color = air
	l.light_energy = 1.2
	l.omni_range = 5.0
	l.position.y = 1.4
	v.add_child(l)
	# всё меняется вместе с жаром вихря, поэтому обновляем каждый кадр
	var live := func(dt: float) -> void:
		var grow := smoothstep(0.0, 0.35, v.age)
		var end := smoothstep(0.0, 0.5, v.time_left())
		var r := v.radius() / 1.12
		# полный фаербол внутри: воронка сжимается, вытягивается и белеет, сейчас рванёт
		var tight := pow(1.0 - v.fuse / Balance.VORTEX_FUSE, 1.5) if v.fuse >= 0.0 else 0.0
		if tight > 0.0: end = 1.0
		r *= lerpf(1.0, 0.45, tight)
		body.scale = Vector3(r, (1.0 + 0.25 * v.heat) * lerpf(1.0, 1.4, tight), r)
		rim.scale = Vector3.ONE * v.radius() / 0.83
		for mt in skins:
			mt.set_shader_parameter("grow", grow)
			mt.set_shader_parameter("fade", end)
			mt.set_shader_parameter("heat", v.heat)
			mt.set_shader_parameter("frost", v.frost)
			mt.set_shader_parameter("energy", 1.0 + 0.8 * tight)
		fire.emitting = v.heat > 0.12
		fire.amount_ratio = clampf(v.heat * 1.2, 0.05, 1.0)
		ice.emitting = v.frost > 0.12
		ice.amount_ratio = clampf(v.frost * 1.2, 0.05, 1.0)
		chilly.call(dt)
		l.light_color = air.lerp(FIRE, minf(1.0, v.heat * 1.6)).lerp(cold, v.frost)
		l.light_energy = (lerpf(1.2, 6.5, v.heat) + 1.8 * v.frost) * grow * end * (0.9 + 0.1 * sin(v.age * 31.0) * v.heat) + 12.0 * tight
		l.omni_range = lerpf(5.0, 9.0, v.heat) + 5.0 * tight
	var tick := Ticker.new()
	tick.each = live
	v.add_child(tick)
	live.call(0.0)
	v.armed.connect(func() -> void: rim.visible = false; _fuse(v))
	v.merged.connect(func(at: Vector3) -> void:
		ring(at, v.radius() * 1.8, air, 0.4, 2.6)
		glow(at + Vector3.UP * 1.2, air, 3.5, 0.25, 2.2)
		sparks(at + Vector3.UP * 0.8, Vector3.UP, air, 24, 9.0, 80.0, 1.4, 0.5)
		add_shake(0.16)
		Sfx.play("gust", at, 0.0, 0.7))
	v.swallowed.connect(func(by: Vortex) -> void: v.create_tween().tween_property(v, "global_position", by.global_position, 0.3))
	v.boomed.connect(func(at: Vector3, radius: float) -> void: body.visible = false; firestorm(at, radius))
	v.ended.connect(func() -> void:
		tick.queue_free()
		for p in [dirt, lines, fire, ice, draw]: p.emitting = false
		rim.visible = false
		var tw := v.create_tween().set_parallel()
		for mt in skins: tw.tween_method(func(k: float) -> void: mt.set_shader_parameter("fade", k), 0.6, 0.0, 0.35)
		tw.tween_property(body, "scale", Vector3(body.scale.x * 1.5, 0.7, body.scale.z * 1.5), 0.35)
		tw.tween_property(l, "light_energy", 0.0, 0.35)
		dust(v.global_position + Vector3.UP * 0.3, Vector3.UP, 10, 3.0, 1.2, 0.8))

## Вихрь сейчас рванёт: круг показывает, докуда достанет, а всё внутри тянет к середине.
func _fuse(v: Vortex) -> void:
	var far := v.boom_radius()
	var edge := MeshInstance3D.new()
	edge.mesh = shared("plane2", func() -> PlaneMesh: var q := PlaneMesh.new(); q.size = Vector2(2, 2); return q)
	edge.position.y = 0.06
	edge.scale = Vector3.ONE * far / 0.89
	edge.material_override = mat(SH_RING, {color = FIRE, energy = 9.0, t = 0.75})
	edge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	v.add_child(edge)
	v.boomed.connect(func(_at: Vector3, _r: float) -> void: edge.queue_free())
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_axis = Vector3.UP
	pm.emission_ring_radius = far
	pm.emission_ring_inner_radius = far * 0.45
	pm.emission_ring_height = 1.6
	pm.gravity = Vector3.ZERO
	pm.radial_accel_min = -far * 13.0
	pm.radial_accel_max = -far * 9.0
	pm.tangential_accel_min = far * 2.0
	pm.tangential_accel_max = far * 4.0
	pm.scale_min = 1.2
	pm.scale_max = 2.6
	pm.particle_flag_align_y = true
	var p := particles(110, 0.36, quad(Vector2(0.05, 0.34)), spark_mat(FIRE), pm)
	p.position.y = 0.9
	v.add_child(p)
	v.boomed.connect(func(_at: Vector3, _r: float) -> void: p.queue_free())

## Полный фаербол взорвал вихрь: столб огня из середины и огненный вал до самого края круга.
func firestorm(at: Vector3, radius: float) -> void:
	moment(at)
	var ground := Vector3(at.x, 0.0, at.z)
	explosion(at, radius * 0.62, 1.0)
	for k in 2:
		var c := MeshInstance3D.new()
		c.mesh = shared("storm%d" % k, func() -> CylinderMesh:
			var q := CylinderMesh.new()
			q.top_radius = 2.0 if k == 0 else 1.2
			q.bottom_radius = 1.5 if k == 0 else 0.9
			q.height = 9.0 if k == 0 else 7.5
			q.radial_segments = 32
			q.rings = 14
			q.cap_top = false
			q.cap_bottom = false
			return q)
		var pmat := mat(SH_PILLAR, {life = 0.0, twist = 2.4 if k == 0 else -2.0, energy = 1.9 if k == 0 else 2.6})
		c.material_override = pmat
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_add(c, ground + Vector3.UP * (4.4 if k == 0 else 3.7))
		var tw := c.create_tween().set_parallel()
		tw.tween_method(func(x: float) -> void: pmat.set_shader_parameter("life", x), 0.0, 1.0, 0.95)
		tw.tween_property(c, "scale", Vector3(1.5, 1.0, 1.5), 0.95).set_ease(Tween.EASE_OUT)
		tw.chain().tween_callback(c.queue_free)
	# вал закручен, как сам вихрь
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_axis = Vector3.UP
	pm.emission_ring_radius = 1.2
	pm.emission_ring_inner_radius = 0.4
	pm.emission_ring_height = 0.3
	pm.radial_velocity_min = radius * 1.3
	pm.radial_velocity_max = radius * 2.3
	pm.orbit_velocity_min = 0.10
	pm.orbit_velocity_max = 0.22
	pm.damping_min = radius * 3.3
	pm.damping_max = radius * 3.6
	pm.gravity = Vector3(0, 2.2, 0)
	pm.angle_min = -40.0
	pm.angle_max = 40.0
	pm.scale_min = 1.3
	pm.scale_max = 2.7
	pm.scale_curve = shared("cv_burst", func() -> CurveTexture: return curve([Vector2(0, 0.45), Vector2(0.25, 1), Vector2(1, 1.25)])) as CurveTexture
	var w := particles(110, 0.95, quad(Vector2.ONE), fire_mat(1.8, 0.45), pm)
	w.one_shot = true
	w.explosiveness = 0.9
	w.randomness = 0.4
	_add(w, ground + Vector3.UP * 0.7)
	w.emitting = true
	_die(w, 1.4)
	ring(ground, radius * 1.12, FIRE, 0.55, 5.0)
	ring(ground, radius * 1.3, WIND, 0.4, 1.3)
	sparks(at, Vector3.UP, FIRE, 110, 24.0, 85.0, 1.9, 1.2)
	glow(at + Vector3.UP, Color(1.0, 0.8, 0.5), radius * 3.0, 0.22, 3.4)
	light(at + Vector3.UP * 2.0, Color(1.0, 0.58, 0.25), 26.0, radius * 3.2, 0.9, true)
	scorch(at, radius * 0.95, 14.0)
	dust(ground + Vector3.UP * 0.4, Vector3.UP, 22, radius * 2.2, radius * 0.55, 1.6, true)
	add_shake(1.0)
	hit_stop(0.09)

## Вызывает функцию каждый кадр, пока жив.
class Ticker extends Node:
	var each: Callable
	func _process(dt: float) -> void: each.call(dt)

## Мага отбросило в стену или колонну.
func slam(at: Vector3, n: Vector3) -> void:
	dust(at, n, 16, 5.0, 1.3, 0.8)
	dust(Vector3(at.x, 0.2, at.z), n, 10, 3.5, 1.1, 0.9)
	sparks(at, n, Color(0.85, 0.80, 0.72), 26, 9.0, 70.0, 1.3, 0.6, 14.0)
	ring(at, 1.8, Color(0.9, 0.88, 0.82), 0.3, 1.6)
	glow(at, Color(1.0, 0.95, 0.85), 1.8, 0.14, 2.2)
	add_shake(0.4)
	hit_stop(0.05)

## Упёрся: порыв обтекает его, только пыль из-под ног.
func stand(at: Vector3, dir: Vector3) -> void:
	ring(at, 1.2, Color(0.9, 0.88, 0.82), 0.28, 1.8)
	for side: float in [-1.0, 1.0]: dust(at + Vector3.UP * 0.2 + dir.cross(Vector3.UP) * side * 0.4, (dir + dir.cross(Vector3.UP) * side * 0.6).normalized(), 7, 6.0, 1.0, 0.5)

## Порыв: веер полос от рук, а с горящей земли волна огня. В режиме он сам гонит пламя или снег.
func gust(who: Mage, at: Vector3, dir: Vector3, waves: Array[Vector3]) -> void:
	var air := WindFx.tint(who, who.gale())
	WindFx.drive(who, at, dir)
	for i in 3:
		var m := MeshInstance3D.new()
		m.mesh = shared("crescent", _crescent)
		var mt := mat(SH_BLADE, {color = air, energy = 1.5 - 0.3 * i})
		m.material_override = mt
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.basis = Basis.looking_at(dir) * Basis(Vector3.BACK, [0.25, -0.35, 0.05][i])
		_add(m, at)
		var time := 0.26 + 0.07 * i
		var tw := m.create_tween().set_parallel()
		tw.tween_property(m, "position", at + dir * (Balance.GUST_RANGE - 0.7 - 0.9 * i), time).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tw.tween_method(func(k: float) -> void: m.scale = Vector3.ONE * k, 0.7, 3.4 - 0.5 * i, time).set_ease(Tween.EASE_OUT)
		tw.tween_method(func(k: float) -> void: mt.set_shader_parameter("fade", k), 1.0, 0.0, time).set_ease(Tween.EASE_IN)
		tw.chain().tween_callback(m.queue_free)
	sparks(at, dir, air, 34, 17.0, Balance.GUST_ANGLE * 0.8, 1.5, 0.38, 0.0)
	dust(Vector3(at.x, 0.25, at.z) + dir, dir, 12, 9.0, 1.3, 0.6)
	add_shake(0.12)
	for w in waves:
		var wide := Balance.PILLAR_RADIUS
		for p in get_tree().get_nodes_in_group("pillars"): if (p as FirePillar).global_position.is_equal_approx(w): wide = (p as FirePillar).radius
		for i in 4:
			var far := wide * 0.4 + (wide * 0.6 + Balance.FAN_WAVE_LENGTH) * i / 3.0
			get_tree().create_timer(0.05 * i, false).timeout.connect(func() -> void:
				if world: fire_burst(w + dir * far + Vector3.UP * 0.5, 1.5, 14, 6.0, 0.55, 2.5))
		light(w + dir * 2.0 + Vector3.UP, FIRE, 9.0, 8.0, 0.5)
		add_shake(0.3)
