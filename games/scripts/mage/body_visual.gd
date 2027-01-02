class_name BodyVisual
extends Node3D
## Общая часть картинки бойца: модель, ходьба, наклон тела, вспышка от удара, огонь на теле, смерть.
## Только слушает бойца, на правила боя не влияет. Руки, оружие и заклинания добавляют наследники.

@export var model_scene: PackedScene

const SH_BODY := preload("res://assets/shaders/mage.gdshader")
const TO_BACK := deg_to_rad(115.0)     ## бежит дальше вбок, чем этот угол: пятится
const TO_FRONT := deg_to_rad(97.0)     ## пятился, и угол стал меньше: снова бежит лицом. Зазор, чтобы ноги не метались на границе
const RUN_LEN := 0.8                  ## все беговые анимации приводим к одной длине, чтобы ноги шли в такт

static var _made := {}                ## анимации, пересобранные под нас: у одинаковых моделей они общие

var who: Fighter
var model: Node3D                     ## сама модель, её можно сменить на ходу
var skel: Skeleton3D
var body: MeshInstance3D
var parts: Array[MeshInstance3D] = [] ## всё, что видно на теле: кожа, одежда, вещи в руках
var mat: ShaderMaterial               ## чем покрашено тело
var mats: Array[ShaderMaterial] = []  ## и всё остальное: у вещей бывает свой цвет
var pose: CastPose
var player: AnimationPlayer
var tree: AnimationTree
var tilt := Node3D.new()              ## наклон всего тела: рывок, разгон
var body_fire: GPUParticles3D
var body_light: OmniLight3D

var sway := Vector3.ZERO              ## сцена качнула его: куда и насколько, радианы
var _lean := Vector3.ZERO
var _backing := false                 ## пятится, а не бежит вперёд
var _gait := 0.0                      ## какие ноги играть: 1 бег вперёд, 0 стоит, -1 пятится
var _flash := 0.0
var _flash_color := Color.WHITE
var _dissolve := 0.0
var _burn := 0.0
var _t := 0.0
var _tall := 1.0

func _ready() -> void:
	who = get_parent() as Fighter
	_tall = who.tall()
	add_child(tilt)
	_put_model(model_scene)
	_build_burning()
	who.hurt.connect(_on_hurt)
	who.died.connect(_on_died)
	who.mended.connect(func(_x: float) -> void:
		_flash = 0.9; _flash_color = Fx.HEAL
		Fx.sparks(who.global_position + Vector3.UP * 0.3, Vector3.UP, Fx.HEAL, 24, 4.0, 35.0, 1.1, 0.9, -1.5)
		Fx.light(who.chest(), Fx.HEAL, 2.5, 3.5, 0.5))
	who.slammed.connect(func(at: Vector3, n: Vector3) -> void: Fx.slam(at, n))
	who.stood.connect(func(dir: Vector3) -> void: Fx.stand(who.global_position, dir))
	who.slowed.connect(func() -> void:
		Fx.ring(who.global_position, 1.5, Color(0.35, 0.65, 1.0), 0.5, 2.6)
		Fx.sparks(who.global_position + Vector3.UP * 0.2, Vector3.UP, Color(0.45, 0.7, 1.0), 22, 3.0, 80.0, 1.0, 0.7))
	add_child(FrostBody.new())            # иней, глыба льда, лёд на ногах

func _skin_mat() -> ShaderMaterial: return Fx.mat(SH_BODY)

## Ставит модель вместо прежней. Позу рук собираем заново: плечи у моделей стоят по-разному.
func _put_model(scene: PackedScene) -> void:
	if model:
		tilt.remove_child(model)
		model.queue_free()
	model_scene = scene
	model = scene.instantiate()
	tilt.add_child(model)
	skel = model.find_children("*", "Skeleton3D", true, false)[0]
	player = model.find_children("*", "AnimationPlayer", true, false)[0]
	parts.assign(model.find_children("*", "MeshInstance3D", true, false))
	body = parts[0]
	mat = _skin_mat()
	mats = [mat]
	for p in parts:
		p.material_override = mat
		p.extra_cull_margin = 2.0
	_build_animations()
	pose = CastPose.new()
	skel.add_child(pose)
	pose.bind()
	pose.influence = 1.0

# ================================================================ анимации
## Пересобирает анимацию с новым временем: warp отвечает, какой момент исходной показать в момент t.
func _warp(src: Animation, length: float, warp: Callable, loop := false) -> Animation:
	var out := Animation.new()
	out.length = length
	out.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	var n := maxi(2, int(ceil(length * 30.0)))
	for i in src.get_track_count():
		var type := src.track_get_type(i)
		if type != Animation.TYPE_ROTATION_3D and type != Animation.TYPE_POSITION_3D: continue
		var k := out.add_track(type)
		out.track_set_path(k, src.track_get_path(i))
		for s in n + 1:
			var t := length * s / n
			var from: float = warp.call(t)
			if type == Animation.TYPE_ROTATION_3D: out.rotation_track_insert_key(k, t, src.rotation_track_interpolate(i, from))
			else: out.position_track_insert_key(k, t, src.position_track_interpolate(i, from))
	return out

func _curve_warp(pts: Array) -> Callable:
	return func(t: float) -> float:
		for i in range(1, pts.size()):
			if t <= pts[i].x: return lerpf(pts[i - 1].y, pts[i].y, (t - pts[i - 1].x) / (pts[i].x - pts[i - 1].x))
		return pts[-1].y

## Стойка, пока стоит на месте.
func _idle() -> String: return "Idle_Neutral"
## Свои анимации наследника.
func _own_animations(_lib: AnimationLibrary) -> void: pass
## Короткие анимации верхней части тела поверх ходьбы: имя, с чего начинать, появление, уход.
func _shots() -> Array: return [["hit", "m/Hit", 0.03, 0.16]]
## По дорожкам этой анимации решаем, какие кости считать верхом.
func _upper_from() -> String: return "m/Hit"

func _build_animations() -> void:
	var key := [get_script(), model_scene]
	if not _made.has(key): _made[key] = _build_library()
	player.add_animation_library("m", _made[key])
	var bt := AnimationNodeBlendTree.new()
	var sp := AnimationNodeBlendSpace1D.new()
	sp.sync = true
	sp.min_space = -1.0
	sp.max_space = 1.0
	# вбок и наискосок отдельных анимаций нет: ноги по ходу поворачивает _steer
	for q: Array in [["Run_Back", -1.0], ["Idle", 0.0], ["Run", 1.0]]:
		var an := AnimationNodeAnimation.new()
		an.animation = "m/" + q[0]
		sp.add_blend_point(an, q[1], -1, q[0])
	bt.add_node("move", sp)
	bt.add_node("speed", AnimationNodeTimeScale.new())
	bt.connect_node("speed", 0, "move")
	var prev := "speed"
	var upper := player.get_animation(_upper_from())
	for s: Array in _shots():
		var an := AnimationNodeAnimation.new()
		an.animation = s[1]
		bt.add_node(s[0] + "_a", an)
		var one := AnimationNodeOneShot.new()
		one.fadein_time = s[2]
		one.fadeout_time = s[3]
		one.filter_enabled = true
		for t in upper.get_track_count():
			var path := upper.track_get_path(t)
			var b := String(path.get_concatenated_subnames())
			if not (b.begins_with("Root") or b.begins_with("Body") or b.begins_with("Hips") or b.contains("Leg") or b.contains("Foot") or b.begins_with("PT")): one.set_filter_path(path, true)
		bt.add_node(s[0], one)
		bt.connect_node(s[0], 0, prev)
		bt.connect_node(s[0], 1, s[0] + "_a")
		prev = s[0]
	bt.connect_node("output", 0, prev)
	tree = AnimationTree.new()
	tree.tree_root = bt
	player.get_parent().add_child(tree)
	tree.anim_player = tree.get_path_to(player)
	tree.active = true

func _build_library() -> AnimationLibrary:
	var lib := AnimationLibrary.new()
	for n: String in ["Run", "Run_Back"]:
		var a := player.get_animation(n)
		lib.add_animation(n, _warp(a, RUN_LEN, func(t: float) -> float: return t / RUN_LEN * a.length, true))
	var idle := player.get_animation(_idle())
	lib.add_animation("Idle", _warp(idle, 2.4, func(t: float) -> float: return t / 2.4 * idle.length, true))
	lib.add_animation("Hit", _warp(player.get_animation("HitRecieve"), 0.42, _curve_warp([Vector2(0, 0.06), Vector2(0.10, 0.20), Vector2(0.42, 0.54)])))
	lib.add_animation("Hit2", _warp(player.get_animation("HitRecieve_2"), 0.42, _curve_warp([Vector2(0, 0.06), Vector2(0.10, 0.20), Vector2(0.42, 0.54)])))
	lib.add_animation("Death", _warp(player.get_animation("Death"), 1.15, func(t: float) -> float: return minf(t, 1.04)))
	_own_animations(lib)
	return lib
func _play_shot(shot: String, anim: String) -> void:
	((tree.tree_root as AnimationNodeBlendTree).get_node(shot + "_a") as AnimationNodeAnimation).animation = "m/" + anim
	tree.set("parameters/%s/request" % shot, AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)

# ================================================================ огонь на теле
func _small_fire(r: float, smin: float, smax: float) -> ParticleProcessMaterial:
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 25.0
	pm.initial_velocity_min = 0.4
	pm.initial_velocity_max = 1.4
	pm.gravity = Vector3(0, 2.4, 0)
	pm.scale_min = smin
	pm.scale_max = smax
	pm.angle_min = -60.0
	pm.angle_max = 60.0
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = r
	pm.scale_curve = Fx.shared("cv_small", func() -> CurveTexture: return Fx.curve([Vector2(0, 0.6), Vector2(0.2, 1), Vector2(1, 0.3)])) as CurveTexture
	return pm

func _build_burning() -> void:
	var bm := _small_fire(0.30, 0.35, 0.85)
	bm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	bm.emission_box_extents = Vector3(0.24, 0.65, 0.20)
	body_fire = Fx.particles(26, 0.5, Fx.quad(Vector2.ONE), Fx.fire_mat(1.5, 0.3), bm)
	body_fire.position.y = 0.95
	body_fire.emitting = false
	add_child(body_fire)
	body_light = OmniLight3D.new()
	body_light.light_color = Color(1.0, 0.5, 0.2)
	body_light.light_energy = 0.0
	body_light.omni_range = 3.5
	body_light.position.y = 1.2
	add_child(body_light)

# ================================================================ события боя
func _on_hurt(h: Hit, dealt: float) -> void:
	if h.kind == Hit.Kind.BURN: return
	if h.kind == Hit.Kind.POISON:
		Fx.sparks(who.chest(), Vector3.UP, Fx.POISON, 5, 2.2, 70.0, 0.9, 0.5, -1.5)
		return
	if h.kind == Hit.Kind.FLAME:
		_flash = maxf(_flash, 0.25); _flash_color = Color(1.0, 0.5, 0.2)
		return
	if h.kind == Hit.Kind.VORTEX:
		_flash = maxf(_flash, 0.3); _flash_color = Color(1.0, 0.5, 0.2) if h.burns else Fx.WIND
		Fx.sparks(h.pos, Vector3.UP, Fx.FIRE if h.burns else Fx.WIND, 5, 5.0, 80.0, 0.8, 0.3)
		return
	if h.kind == Hit.Kind.ICE and h.drips():
		_flash = maxf(_flash, 0.2); _flash_color = Fx.ICE
		return
	if h.fanned: Fx.fire_burst(who.chest(), 0.75, 14, 4.5, 0.55); Fx.light(who.chest(), Fx.FIRE, 5.0, 5.0, 0.35)
	_flash = clampf(0.35 + dealt / 40.0, 0.4, 0.9)
	_flash_color = Color(1.0, 0.9, 0.8)
	if _shows_hit(): _play_shot("hit", "Hit" if randf() < 0.5 else "Hit2")
	if dealt >= 25.0: Fx.hit_stop(0.06)

## Вздрагивает ли от удара посреди того, чем занят.
func _shows_hit() -> bool: return true

func _on_died(_h: Hit) -> void:
	Fx.hit_stop(0.12)
	Fx.add_shake(0.5)
	tree.active = false
	player.play("m/Death", 0.08)

## Вернуть бойца в исходный вид перед новым боем.
func reset() -> void:
	player.stop()
	tree.active = true
	for s: Array in _shots(): tree.set("parameters/%s/request" % s[0], AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)
	_flash = 0.0; _dissolve = 0.0; _burn = 0.0; _lean = Vector3.ZERO; sway = Vector3.ZERO
	_backing = false; _gait = 0.0; pose.stride = 0.0
	rotation.y = who.yaw
	reset_physics_interpolation()

## Показать разом всё, что обычно спрятано: видеокарта готовит шейдеры заранее, а не посреди боя.
func warm(on: bool) -> void:
	body_fire.emitting = on
	set_process(not on)

# ================================================================ каждый кадр
func _physics_process(_dt: float) -> void:
	rotation.y = who.yaw

func _process(dt: float) -> void:
	_t += dt
	_locomotion(dt)
	_skin(dt)

static func _ease(k: float, dt: float) -> float: return 1.0 - exp(-k * dt)

## Одно и то же всем кускам картинки: вспышка от удара видна и на доспехах, и на мече.
func _paint_all(what: String, v: Variant) -> void: for m in mats: m.set_shader_parameter(what, v)

## Кулак вокруг рукояти: клинок выходит со стороны большого пальца, пальцы стараются идти вслед за рукой.
static func _hold(a: CastPose.Arm, blade: Vector3, along: Vector3) -> void:
	var f := along - blade * along.dot(blade)
	if f.length_squared() < 0.004: f = Vector3.DOWN - blade * Vector3.DOWN.dot(blade)
	a.dir = f.normalized()
	a.palm = blade.cross(a.dir) if a.side < 0.0 else a.dir.cross(blade)

## Наклон тела вперёд: чуть при беге, сильно в рывке.
func _leaning(v: Vector3) -> Vector3: return v / Balance.SPEED * 0.07
func _darting() -> bool: return false

## Ноги бегут ровно туда, куда движется тело. Смешивать бег вперёд с бегом вбок нельзя: ступни идут крест-накрест
## и не достают до земли. Поэтому играем один бег, вперёд или назад, а таз с ногами поворачивает CastPose.stride.
func _steer(w: Vector2, dt: float) -> void:
	var fast := w.length()
	var want := 0.0
	if fast > 0.05:
		var ang := atan2(w.x, w.y)
		_backing = absf(ang) > (TO_FRONT if _backing else TO_BACK)
		want = (wrapf(ang + PI, -PI, PI) if _backing else ang) * smoothstep(0.05, 0.3, fast)
	_gait = lerpf(_gait, -fast if _backing else fast, _ease(16.0, dt))
	pose.stride = lerpf(pose.stride, want, _ease(16.0, dt))
	tree.set("parameters/move/blend_position", _gait)

func _locomotion(dt: float) -> void:
	var v := who.velocity if who.alive() else Vector3.ZERO
	var local := v.rotated(Vector3.UP, -who.yaw)
	var w := Vector2(local.x, local.z) / Balance.SPEED
	if _darting(): w = w.limit_length(0.9)
	w = w.limit_length(1.0)
	_steer(w, dt)
	tree.set("parameters/speed/scale", 1.0 if w.length() < 0.05 else lerpf(1.15, 1.55, w.length()) * clampf(Balance.SPEED / 5.4, 0.7, 1.1))
	_lean = _lean.lerp(_leaning(v) if who.alive() else Vector3.ZERO, _ease(26.0 if _darting() else 11.0, dt))
	var ll := (_lean + sway).rotated(Vector3.UP, -who.yaw)
	var ang := ll.length()
	tilt.basis = (Basis(Vector3(ll.z, 0, -ll.x).normalized(), ang) if ang > 0.002 else Basis()).scaled(Vector3.ONE * _tall)
	tilt.position.y = -0.10 * smoothstep(0.1, 0.4, ang)

func _skin(dt: float) -> void:
	_flash = maxf(0.0, _flash - dt * 6.0)
	_burn = move_toward(_burn, 1.0 if who.burn_left > 0.0 else 0.0, dt * 5.0)
	if not who.alive(): _dissolve = clampf((who.act_time - 1.5) / 1.6, 0.0, 1.0)
	if who.poison_left > 0.0 and who.alive() and _flash < 0.2: _paint_all("flash", Color(Fx.POISON, 0.16 + 0.07 * sin(_t * 7.0)))
	else: _paint_all("flash", Color(_flash_color, _flash * 0.8))
	_paint_all("burn", _burn)
	_paint_all("dissolve", _dissolve)
	model.visible = _dissolve < 0.99
	body_fire.emitting = who.burn_left > 0.0
	body_light.light_energy = _burn * (1.3 + 0.3 * sin(_t * 23.0) + 0.2 * sin(_t * 37.0))
