class_name FrostBody
extends Node3D
## Холод на теле бойца: иней, пар изо рта, ледяная глыба, лёд на ногах. Только слушает бойца, на бой не влияет.
## Модель может быть любой: иней ложится вторым слоем поверх её материалов, а поза замирает последней после всех анимаций.

const SH_FROST := preload("res://assets/shaders/frost.gdshader")
const SH_BLOCK := preload("res://assets/shaders/ice_block.gdshader")
const WARN := 0.35                    ## за столько секунд до конца лёд трещит и дрожит
const TALL := 2.15                    ## высота глыбы

var see: BodyVisual
var who: Fighter
var tint := Fx.ICE                    ## чей холод, такого оттенка и лёд

var _frost: ShaderMaterial
var _coat: Array[GeometryInstance3D] = []   ## на чём сейчас иней
var _breath: GPUParticles3D
var _still: Still
var _lean := Transform3D()
var _cloth: MageCape
var _stood := Vector3.ZERO            ## где замёрз
var _level := 0.0
var _inside := 0.0
var _left := 0.0                      ## сколько ещё стоять замёрзшим, каким видели в прошлый раз
var _t := 0.0

var _ice: Node3D                      ## глыба вокруг замёрзшего
var _ice_mat: ShaderMaterial
var _ice_base: ShaderMaterial
var _warned := false
var _feet: Node3D                     ## лёд на ногах
var _feet_mat: ShaderMaterial
var _tied := 0.0                      ## сколько ногам ещё стоять во льду, каким видели в прошлый раз
var _mute := false

func _ready() -> void:
	see = get_parent() as BodyVisual
	who = see.who
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_frost = Fx.mat(SH_FROST, {level = 0.0})
	_follow()
	_breath = _build_breath()
	add_child(_breath)
	who.hurt.connect(func(h: Hit, _d: float) -> void: if h.chill + h.bind + h.freeze > 0.0: tint = IceFx.of(h.source as Mage))
	who.froze.connect(func(_sec: float) -> void: _freeze())
	who.thawed.connect(_on_thawed)
	who.bound.connect(func(_sec: float) -> void: _bind())
	who.doused.connect(_on_doused)
	who.died.connect(func(h: Hit) -> void:
		if _ice: _smash(h)
		_let_go(false)
		_free_feet(true))

# ================================================================ события
func _freeze() -> void:
	if _ice: _ice.queue_free()
	_follow()
	_warned = false
	_left = who.frozen_left
	_still.hold = true
	_lean = see.tilt.transform
	_cape(false)
	_ice_mat = Fx.mat(SH_BLOCK, {color = tint, tall = TALL, grow = 0.0})
	_ice_base = IceFx.ice(tint, {energy = 1.15})
	_ice = Node3D.new()
	_ice.scale = Vector3.ONE * see._tall
	add_child(_ice)
	var hull := MeshInstance3D.new()
	hull.mesh = block(randi() % 3)
	hull.material_override = _ice_mat
	hull.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ice.add_child(hull)
	_grow(_ice, _ice_base, 8, 0.60, 0.95, 0.10)
	var tw := _ice.create_tween().set_parallel()
	tw.tween_method(func(k: float) -> void: _ice_mat.set_shader_parameter("grow", k), 0.0, 1.0, 0.14)
	tw.tween_property(hull, "scale", Vector3.ONE, 0.18).from(Vector3(1.25, 0.6, 1.25)).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	var l := OmniLight3D.new()
	l.light_color = tint
	l.light_energy = 6.0
	l.omni_range = 4.0
	l.position.y = 1.3
	_ice.add_child(l)
	l.create_tween().tween_property(l, "light_energy", 1.1, 0.35)
	var at := who.global_position
	IceFx.shards(at + Vector3.UP * 0.5, Vector3.UP, tint, 12, 5.5, 75.0, 0.26, 0.55)
	IceFx.mist(at + Vector3.UP * 0.2, 0.9, 9, 0.9, tint, 0.20)
	Fx.glow(who.chest(), tint.lerp(Color.WHITE, 0.4), 2.6, 0.16, 2.4)
	Fx.ring(at, 1.7, tint, 0.32, 2.6)
	Fx.add_shake(0.16)
	_say("freeze", who.chest())

func _on_thawed(cracked: bool) -> void:
	if _ice == null: return
	if cracked: _smash(null)
	elif _left > 0.12: _melt()
	else: _crumble()
	_let_go(true)
	_free_feet(false)

## Лёд разбили: крупные куски во все стороны.
func _smash(_h: Hit) -> void:
	var at := who.global_position
	_fly(1.9, 0.60)
	IceFx.shards(who.chest(), Vector3.UP, tint, 26, 11.0, 95.0, 0.62, 0.85)
	IceFx.shards(at + Vector3.UP * 0.3, Vector3.UP, tint, 14, 7.0, 80.0, 0.38, 0.7)
	IceFx.mist(at + Vector3.UP * 0.4, 1.1, 10, 0.8, tint, 0.20)
	Fx.glow(who.chest(), Color(0.80, 0.93, 1.0), 2.8, 0.13, 1.8)
	Fx.ring(at, 2.7, tint, 0.38, 2.4)
	Fx.light(who.chest(), tint, 6.0, 7.0, 0.4)
	Fx.add_shake(0.5)
	Fx.hit_stop(0.07)
	_say("ice_smash", who.chest(), 1.0)

## Время вышло: лёд осыпается сам.
func _crumble() -> void:
	_fly(0.45, 0.55)
	IceFx.shards(who.chest(), Vector3.UP, tint, 14, 3.4, 100.0, 0.34, 0.7)
	IceFx.mist(who.global_position + Vector3.UP * 0.2, 0.8, 7, 0.9, tint, 0.18)
	_say("ice_fall", who.chest())

## Огонь растопил: вместо осколков пар.
func _melt() -> void:
	var gone := _loose(_ice)
	var hull := _ice_mat
	var base := _ice_base
	var tw := gone.create_tween().set_parallel()
	tw.tween_method(func(k: float) -> void: hull.set_shader_parameter("fade", k), 1.0, 0.0, 0.30)
	tw.tween_method(func(k: float) -> void: base.set_shader_parameter("melt", k), 0.0, 1.0, 0.45)
	tw.tween_property(gone, "scale", Vector3(1.05, 0.55, 1.05) * see._tall, 0.45).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(gone.queue_free)
	_ice = null
	IceFx.mist(who.chest(), 1.1, 14, 1.2, Color(0.95, 1.0, 1.0), 0.26)
	_say("ice_hiss", who.chest())

func _on_doused() -> void:
	IceFx.mist(who.chest() + Vector3.DOWN * 0.2, 0.75, 12, 1.0, Color(0.95, 1.0, 1.0), 0.28)
	Fx.sparks(who.chest(), Vector3.UP, tint, 10, 4.0, 60.0, 0.7, 0.4, -2.0)
	_say("ice_hiss", who.chest())

## Ноги примёрзли: лёд вокруг ступней.
func _bind() -> void:
	if _feet: _feet.queue_free()
	_feet_mat = IceFx.ice(tint, {energy = 1.2})
	_feet = Node3D.new()
	add_child(_feet)
	_grow(_feet, _feet_mat, 9, 0.44, 0.62, 0.0)
	_grow(_feet, _feet_mat, 4, 0.22, 0.42, 0.0)
	var at := who.global_position
	IceFx.shards(at + Vector3.UP * 0.15, Vector3.UP, tint, 10, 4.5, 80.0, 0.22, 0.5)
	IceFx.mist(at + Vector3.UP * 0.1, 0.7, 6, 0.8, tint, 0.20)
	Fx.ring(at, 1.3, tint, 0.28, 2.6)
	_say("ice_grip", at)

# ================================================================ каждый кадр
func _process(dt: float) -> void:
	_t += dt
	_follow()
	# новый бой начался, пока лёд ещё стоял: сигнала не было, убираем молча
	if _ice and not who.frozen(): _ice.queue_free(); _let_go(false)
	if _feet:
		if who.bound_left > 0.0: _tied = who.bound_left
		else: _free_feet(_tied > 0.1 and who.burn_left <= 0.0)
	var want := 1.0 if who.frozen() else who.chill
	_level = move_toward(_level, want, dt * (5.0 if want > _level else 4.0 if who.burn_left > 0.0 else 1.3))
	_dress(_level > 0.01)
	_inside = move_toward(_inside, 1.0 if _ice else 0.0, dt * 6.0)
	if _level > 0.01: _frost.set_shader_parameter("level", _level); _frost.set_shader_parameter("inside", _inside)
	_breath.emitting = _level > 0.12 and who.alive()
	if _breath.emitting: _breath.amount_ratio = clampf(_level * 1.2, 0.2, 1.0)
	_still.active = _level > 0.01 or _still.hold or _still.k > 0.0
	if _ice: _shiver(dt)
	if _feet and who.bound_left < WARN:
		var k := 1.0 - who.bound_left / WARN
		_feet_mat.set_shader_parameter("cracks", k)
		_feet.position = Vector3(sin(_t * 83.0), 0, sin(_t * 71.0)) * 0.012 * (0.5 + k)

## Пока стоит во льду, поза и наклон те же, что в миг заморозки. Перед концом лёд трескается и дрожит.
func _shiver(_dt: float) -> void:
	see.tilt.transform = _lean
	if _cloth: _cloth.position = see.get_global_transform_interpolated().origin - _stood
	_left = who.frozen_left
	if _left > WARN: return
	var k := 1.0 - _left / WARN
	if not _warned:
		_warned = true
		_say("ice_creak", who.chest())
		IceFx.shards(who.chest() + Vector3.UP * 0.3, Vector3.UP, tint, 5, 3.0, 90.0, 0.18, 0.5)
	_ice_mat.set_shader_parameter("cracks", 0.35 + 0.65 * k)
	_ice_base.set_shader_parameter("cracks", k)
	var off := Vector3(sin(_t * 91.0), 0.0, sin(_t * 77.0 + 1.0)) * (0.015 + 0.03 * k)
	_ice.position = off
	see.tilt.position += off * 0.6

# ================================================================ помощь
## Модель могли сменить на ходу: тогда скелет другой, и одежда на нём новая.
func _follow() -> void:
	if is_instance_valid(_still) and _still.get_parent() == see.skel: return
	_still = Still.new()
	_still.active = false
	_still.hold = _ice != null
	see.skel.add_child(_still)
	_coat.clear()

func _say(n: String, at: Vector3, vol := 0.0, pitch := 1.0) -> void: if not _mute: Sfx.play(n, at, vol, pitch)

## Иней на всех частях тела и на плаще. Что надето на бойца, узнаём, только когда он озяб.
func _dress(on: bool) -> void:
	if on == not _coat.is_empty(): return
	if on:
		for n in see.tilt.find_children("*", "MeshInstance3D", true, false): _coat.append(n as MeshInstance3D)
		for n in see.get_children(): if n is MageCape: _coat.append(n as MageCape)
		_frost.set_shader_parameter("tall", 1.95 * see._tall)
		_frost.set_shader_parameter("color", tint)
	for m in _coat: if is_instance_valid(m): m.material_overlay = _frost if on else null
	if not on: _coat.clear()

## Плащ висит в мире сам по себе: на морозе он встаёт колом и едет вместе с телом, если его толкнули.
func _cape(on: bool) -> void:
	if _cloth == null: for n in see.get_children(): if n is MageCape: _cloth = n as MageCape
	if _cloth == null or _cloth.is_processing() == on: return
	_cloth.set_process(on)
	if on and _cloth.position.length() > 0.3: _cloth.snap()
	_cloth.position = Vector3.ZERO
	_stood = see.get_global_transform_interpolated().origin

## Больше не держит: поза плавно уходит в обычную, soft нет, если боец упал или начался новый бой.
func _let_go(soft: bool) -> void:
	_ice = null
	_left = 0.0
	_cape(true)
	_still.hold = false
	if not soft: _still.k = 0.0

## Глыба разлетается. force: насколько далеко, м.
func _fly(force: float, time: float) -> void:
	var gone := _loose(_ice)
	var hull := _ice_mat
	var base := _ice_base
	hull.set_shader_parameter("grow", 1.0)
	hull.set_shader_parameter("cracks", 1.0)
	hull.set_shader_parameter("force", force)
	base.set_shader_parameter("cracks", 1.0)
	var tw := gone.create_tween().set_parallel()
	tw.tween_method(func(k: float) -> void: hull.set_shader_parameter("burst", k), 0.02, 1.0, time).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD if force > 1.0 else Tween.TRANS_SINE)
	tw.tween_method(func(k: float) -> void: base.set_shader_parameter("melt", k), 0.0, 1.0, time * (0.45 if force > 1.0 else 1.0))
	tw.chain().tween_callback(gone.queue_free)
	_ice = null

## Лёд больше не едет за бойцом, остаётся в мире и там пропадает.
func _loose(n: Node3D) -> Node3D:
	n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	n.reparent(Fx.world)
	return n

func _free_feet(quiet: bool) -> void:
	if _feet == null: return
	var gone := _feet
	var m := _feet_mat
	_feet = null
	_loose(gone)
	var tw := gone.create_tween()
	tw.tween_method(func(k: float) -> void: m.set_shader_parameter("melt", k), 0.0, 1.0, 0.35)
	tw.tween_callback(gone.queue_free)
	if quiet: return
	IceFx.shards(who.global_position + Vector3.UP * 0.2, Vector3.UP, tint, 14, 4.0, 85.0, 0.26, 0.55)
	_say("ice_fall", who.global_position, -5.0, 1.25)

## Кристаллы венком: растут из земли наружу. far: радиус венка, high: высота, wait: через сколько начинают.
func _grow(to: Node3D, m: ShaderMaterial, n: int, far: float, high: float, wait: float) -> void:
	var turn := randf() * TAU
	for i in n:
		var a := turn + TAU * (i + randf_range(-0.25, 0.25)) / n
		var out := Vector3(cos(a), 0, sin(a))
		var k := MeshInstance3D.new()
		k.mesh = IceFx.crystal(randi() % 6)
		k.material_override = m
		var h := high * randf_range(0.55, 1.1)
		var way := Basis(out.cross(Vector3.UP).normalized(), -randf_range(0.22, 0.55)) * Basis(Vector3.UP, randf() * TAU)
		k.basis = way * Basis.from_scale(Vector3(h * 0.75, 0.02, h * 0.75))
		k.position = out * far * randf_range(0.85, 1.15)
		to.add_child(k)
		var tw := k.create_tween()
		tw.tween_interval(wait * randf())
		tw.tween_property(k, "basis", way * Basis.from_scale(Vector3(h * 0.75, h, h * 0.75)), randf_range(0.09, 0.17)).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)

## Пар изо рта и холод, стекающий с плеч.
func _build_breath() -> GPUParticles3D:
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, -0.2, 1)
	pm.spread = 40.0
	pm.initial_velocity_min = 0.2
	pm.initial_velocity_max = 0.8
	pm.gravity = Vector3(0, -0.45, 0)
	pm.damping_min = 0.4
	pm.damping_max = 0.9
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	pm.scale_min = 0.28
	pm.scale_max = 0.62
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(0.30, 0.12, 0.10)
	pm.scale_curve = Fx.shared("cv_dust", func() -> CurveTexture: return Fx.curve([Vector2(0, 0.35), Vector2(1, 1)])) as CurveTexture
	var p := Fx.particles(16, 1.0, Fx.quad(Vector2.ONE), IceFx.mist_mat(Fx.ICE, 0.30), pm)
	p.position = Vector3(0, 1.48, 0.10)
	p.emitting = false
	return p

## Глыба: один большой неровный кристалл вокруг тела, скошенная верхушка. Три разных. Что лежит в UV и цвете, написано в шейдере.
static func block(kind := 0) -> ArrayMesh:
	return Fx.shared("ice_block%d" % (kind % 3), func() -> ArrayMesh:
		var rng := RandomNumberGenerator.new()
		rng.seed = 40 + kind % 3
		var n := 6
		var side: Array[Vector2] = []                                 # угол и насколько грань дальше от середины
		for i in n: side.append(Vector2(TAU * i / n + rng.randf_range(-0.22, 0.22), rng.randf_range(0.88, 1.12)))
		var rows: Array[PackedVector3Array] = []
		for q: Vector3 in [Vector3(-0.02, 0.60, 0.0), Vector3(0.80, 0.76, 0.18), Vector3(1.62, 0.60, 0.20)]:
			var row := PackedVector3Array()
			for i in n: row.append(Vector3(cos(side[i].x) * q.y * side[i].y, q.x + rng.randf_range(-q.z, q.z), sin(side[i].x) * q.y * side[i].y))
			rows.append(row)
		var tip := Vector3(rng.randf_range(-0.2, 0.2), TALL, rng.randf_range(-0.2, 0.2))
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		# inner: сторона bc лежит внутри грани, её не светим
		var face := func(a: Vector3, b: Vector3, c: Vector3, luck: float, inner: bool) -> void:
			var mid := (a + b + c) / 3.0
			var corner := [Color(1, 0, 0), Color(1.0 if inner else 0.0, 1, 0), Color(1.0 if inner else 0.0, 0, 1)]
			for v: Vector3 in [a, b, c]:
				st.set_color(corner.pop_front())
				st.set_normal((c - a).cross(b - a).normalized())
				st.set_uv(Vector2(mid.x, mid.y))
				st.set_uv2(Vector2(mid.z, luck))
				st.add_vertex(v)
		for i in n:
			var j := (i + 1) % n
			for k in 2:
				var luck := rng.randf()
				face.call(rows[k][i], rows[k + 1][i], rows[k][j], luck, true)
				face.call(rows[k + 1][j], rows[k][j], rows[k + 1][i], luck, true)
			face.call(rows[2][i], tip, rows[2][j], rng.randf(), false)
		return st.commit()) as ArrayMesh

## Иней сбили разом: его унёс удар, а не тепло.
static func shed(m: Fighter) -> void:
	if m.visual() == null: return
	for n in m.visual().get_children(): if n is FrostBody: (n as FrostBody)._level = 0.0

## Показать всё разом под чёрным экраном: видеокарта собирает шейдеры заранее. Потом само уберётся.
static func warm_up(m: Mage) -> void:
	for n in m.visual().get_children(): if n is FrostBody:
		var q := n as FrostBody
		q.set_process(false)
		q._mute = true
		q._freeze()
		q._bind()
		q._tied = 1.0
		q._dress(true)
		q._frost.set_shader_parameter("level", 1.0)
		q._breath.emitting = true
		for i in 12: await q.get_tree().process_frame
		q._mute = false
		q.set_process(true)

## Последним, после всех анимаций, ставит кости так, как они стояли в миг заморозки.
class Still extends SkeletonModifier3D:
	var hold := false
	var k := 0.0                      ## насколько держит: 1 замер, 0 только запоминает
	var _turn: Array[Quaternion] = []
	var _at: Array[Vector3] = []
	func _process_modification_with_delta(dt: float) -> void:
		var s := get_skeleton()
		if s == null: return
		var n := s.get_bone_count()
		var fresh := _turn.size() != n
		if fresh: _turn.resize(n); _at.resize(n)
		k = 1.0 if hold else maxf(0.0, k - dt * 7.0)
		if fresh or k <= 0.0:
			for i in n: _turn[i] = s.get_bone_pose_rotation(i); _at[i] = s.get_bone_pose_position(i)
			return
		for i in n:
			s.set_bone_pose_rotation(i, s.get_bone_pose_rotation(i).slerp(_turn[i], k))
			s.set_bone_pose_position(i, s.get_bone_pose_position(i).lerp(_at[i], k))
