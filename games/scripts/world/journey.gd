class_name Journey
extends Node
## Ведёт героя по общей карте: сцена пробуждения, карниз, выход на свет, звуки места, откуда начинать после гибели.
## Саму карту строит maps/world.gd. В мастерской не включается.

const WAKE := 14.6                    ## сколько длится пробуждение
const STUMBLE := 4.4
const EVE := 20.0                     ## столько метров до шайки: пора сохраниться перед боем
const DRY := 100.0                    ## за столько секунд высыхает одежда

signal camped(id: String)             ## новое место возрождения после деревни: outpost костёр перед ним, outpost_hall его зал, village деревня

enum Scene { NONE, WAKE, STUMBLE }

var duel: Duel
var hero: Mage
var world: OpenWorld
var scene := Scene.NONE
var t := 0.0
var rest := -1                        ## самое дальнее место из OpenWorld.RESTS, до которого дошёл: погибнет, начнёт оттуда. -1: ещё нигде
var home_at := Vector2.INF             ## точка возрождения в отстроенной деревне, ставит сама деревня
var home_look := OpenWorld.HOME        ## и куда герой там смотрит
var checked: bool:                    ## дошёл до лагеря
	get: return rest >= 0
var stumbled := false
var wet := 0.0
var bands := Bands.new()              ## все шайки пути и тот, кого от них спасают
var guide := Guide.new()              ## огонёк, который ведёт в деревню
var map_ := MiniMap.new()
var day := 0.0                        ## сколько света вокруг
var eye := 0.0                        ## к какому свету привыкли глаза

var _due := false                     ## пора сохраниться, как только будет можно
var _eve := {}                        ## перед этими шайками уже сохранились

var _lids := ColorRect.new()
var _glare := ColorRect.new()
var _rise: RisePose
var _done := {}                       ## что в этой сцене уже случилось
var _from := Vector3.ZERO
var _loops := {}
var _drip := 2.0
var _bird := 1.0
var _drops: GPUParticles3D
var _rubble: Array[Array] = []

func setup(d: Duel, face: CanvasLayer) -> void:
	duel = d
	hero = d.hero
	add_child(bands)
	bands.setup(d, face)
	bands.saved_him.connect(func() -> void: _lead(BuiltArena.v3(OpenWorld.CART_FRIEND, 1.4)))
	bands.captured.connect(func(_id: String) -> void: _settle_at("outpost_hall"))
	d.village.came.connect(func() -> void: if on(): keep())
	add_child(guide)
	map_.setup(d)
	face.add_child(map_)
	face.move_child(map_, d.menu.get_index())
	for r: ColorRect in [_glare, _lids]:
		r.set_anchors_preset(Control.PRESET_FULL_RECT)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.hide()
		face.add_child(r)
		face.move_child(r, 0)
	var m := ShaderMaterial.new()
	m.shader = preload("res://assets/shaders/eyelids.gdshader")
	_lids.material = m

func on() -> bool: return is_instance_valid(world) and world == duel.arena and duel.state != Duel.State.TITLE
func busy() -> bool: return scene != Scene.NONE

## Игра с самого начала: всё, что герой успел, забыто.
func forget() -> void:
	rest = -1
	home_at = Vector2.INF
	Story.stage = Story.Stage.CAVE
	stumbled = false
	Story.potions = 0
	Purse.coins = 0
	duel.hud._coins = 0                                                # иначе экран покажет, будто их отняли
	Purse.owned.clear()
	Purse.save()
	Wardrobe.worn = {look = Wardrobe.worn.look}
	if Purse.keeps: Wardrobe._save()
	hero.equip()
	Level.forget()
	bands.forget()

## Герой выходит на карту. fresh: игра с самого начала, иначе ещё одна попытка. saved: сохранение, герой встаёт туда, где был.
func begin(fresh: bool, saved := {}) -> void:
	world = duel.arena as OpenWorld
	if world == null: return
	_stop_scene()
	_listen()
	for i: int in world.road.stones: (world.road.stones[i] as Road.Waystone).light(rest >= i)
	if not saved.is_empty():
		hero.reset(saved.at, saved.at + saved.facing)
		hero.visual().reset()
		hero.hp = clampf(saved.hp, 1.0, hero.hp_max)
		hero.mana = clampf(saved.mana, 0.0, hero.mana_max())
		hero.potions = clampi(saved.potions, 0, hero.potions_max)
		wet = saved.wet
	elif home_at != Vector2.INF:
		hero.reset(BuiltArena.v3(home_at), BuiltArena.v3(home_look))
		hero.visual().reset()
		wet = 0.0
	elif checked:
		var r: Dictionary = OpenWorld.RESTS[rest]
		hero.reset(BuiltArena.v3(r.at), BuiltArena.v3(r.look))
		hero.visual().reset()
		wet = 0.0
	else: wet = 1.0
	bands.begin(world)
	_shine(_light_at(hero.global_position))
	eye = day
	guide.rest()
	guide.hide()
	if Story.stage == Story.Stage.ROAD: _lead(hero.global_position + Vector3(1.0, 1.5, 0))
	_soak()
	_due = false
	_eve.clear()
	for b in bands.ahead(EVE): _eve[b.id] = true                         # здесь он уже сохранён
	if fresh: _start(Scene.WAKE)

## Сохраниться при первой возможности.
func keep() -> void: _due = true

func _keep_now() -> void:
	for b in bands.ahead(EVE): if not _eve.has(b.id): _eve[b.id] = true; _due = true
	if _due and Save.blocked(duel) == "": _due = false; duel.autosave()

## Ушёл на заставку.
func stop() -> void:
	_stop_scene()
	bands.stop()
	guide.rest()
	guide.hide()
	for n: AudioStreamPlayer3D in _loops.values(): if is_instance_valid(n): n.volume_linear = 0.0
	Sfx.breeze(1.0)
	_glare.hide()
	if is_instance_valid(world): _shine(0.0)
	wet = 0.0
	_soak()

## Огонёк ведёт героя к воротам деревни.
func _lead(from: Vector3) -> void:
	var way: Array[Vector2] = []
	for p in OpenWorld.TRAIL:
		if p.x > OpenWorld.GATE.x: break
		way.append(p)
	guide.lead(hero, way, from)

## Где герой начинает заново, когда деревня уже отстроена: там, где был последним. Имя -> [место, куда смотрит].
const CAMPS := {
	village = [OpenWorld.HOME + Hamlet.GUEST, OpenWorld.HOME + Hamlet.HEALER],
	outpost = [Wilds.CAMP, Wilds.FORT],
	outpost_hall = [Wilds.FORT + Vector2(0, -13.4), Wilds.FORT + Vector2(0, -22.9)],
}
func _settle_at(id: String) -> void:
	if home_at == CAMPS[id][0]: return
	home_at = CAMPS[id][0]
	home_look = CAMPS[id][1]
	camped.emit(id)
	keep()

func _wander() -> void:
	if Story.stage != Story.Stage.HOME or duel.homecoming.busy or bands.fighting(): return
	var p := BuiltArena.v2(hero.global_position)
	if Rect2(Hamlet.BOX.position + OpenWorld.HOME, Hamlet.BOX.size).has_point(p): _settle_at("village")
	elif Story.taken.has(Fort.ID):
		if p.distance_to(CAMPS.outpost_hall[0]) < 8.0: _settle_at("outpost_hall")
	elif p.distance_to(Wilds.CAMP) < 6.0 and home_at != Wilds.CAMP:
		_settle_at("outpost")
		duel.said.emit("Костёр у аванпоста", "Погибнешь, начнёшь отсюда. У огня заживают раны", 4.5)
		Sfx.play("rest", BuiltArena.v3(Wilds.CAMP_FIRE, 1.0))

## Дошёл до следующего места, откуда можно начать заново.
func _reach() -> void:
	for i in range(OpenWorld.RESTS.size() - 1, rest, -1):
		var at: Vector2 = OpenWorld.RESTS[i].at
		var p := hero.global_position
		var here := p.z < at.y + 1.0 and p.x < 20.0 if i == 0 else bands.saved if i == 1 else p.x > at.x - 0.5
		if not here: continue
		rest = i
		keep()
		for k: int in world.road.stones:
			var s: Road.Waystone = world.road.stones[k]
			if k > i or s.lit: continue
			s.light(true)
			if k < i: continue
			Sfx.play("mana_wake", s.global_position + Vector3.UP, 1.0, 0.8, 0.0)
			Fx.ring(s.global_position + Vector3.UP * 0.05, 2.6, Road.VEIN, 0.8, 1.6)
			Fx.sparks(s.global_position + Vector3.UP * 1.2, Vector3.UP, Road.VEIN, 16, 2.4, 60.0, 0.8, 0.9, 1.0)
		return

func _shine(k: float) -> void:
	day = k
	world.shine(k, (duel.get_node("WorldEnvironment") as WorldEnvironment).environment, duel.get_node("Moon") as DirectionalLight3D)

# ================================================================ каждый кадр
func _process(dt: float) -> void:
	if not on(): return
	_look_around(dt)
	_sounds(dt)
	if wet > 0.0: wet = maxf(0.0, wet - dt / DRY); _soak()
	for q in _rubble:
		q[1] += Vector3.DOWN * 9.0 * dt
		(q[0] as Node3D).position += q[1] * dt
		(q[0] as Node3D).rotate_x(dt * 5.0)
	if hero.alive(): _reach(); _wander(); _keep_now()
	if Story.stage == Story.Stage.HOME: guide.rest()
	guide.shy = bands.fighting()
	if guide.shy:
		var n := 0
		var sum := Vector3.ZERO
		for f in duel.enemies(): if f.alive() and bands.awake(f): sum += f.global_position; n += 1
		if n > 0: guide.foes_at = sum / n
	match scene:
		Scene.WAKE: t += dt; _wake()
		Scene.STUMBLE: t += dt; _stumble()
		_: if not stumbled and hero.control and hero.alive() and BuiltArena.v2(hero.global_position).distance_to(OpenWorld.STUMBLE) < 1.35: _start(Scene.STUMBLE)

func _light_at(p: Vector3) -> float: return smoothstep(25.5, 31.5, p.x) if p.z < -34.0 or p.x > 33.0 else 0.0

## Свет меняется по пути к выходу, а глаза привыкают не сразу: сначала слепит, потом видно луг.
func _look_around(dt: float) -> void:
	var p := hero.global_position
	var k := _light_at(p)
	if absf(k - day) > 0.002: _shine(k)
	eye = move_toward(eye, k, dt * 0.30)
	var over := k - eye
	_glare.visible = absf(over) > 0.01
	_glare.color = Color(1.0, 0.97, 0.90, clampf(over * 1.35, 0.0, 1.0)) if over > 0.0 else Color(0.0, 0.0, 0.01, clampf(-over * 0.8, 0.0, 0.8))

func _soak() -> void:
	hero.visual()._paint_all("wet", smoothstep(0.0, 0.6, wet))
	if _drops == null and wet > 0.0:
		var pm := ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.emission_box_extents = Vector3(0.24, 0.35, 0.16)
		pm.direction = Vector3.DOWN
		pm.initial_velocity_max = 0.3
		pm.gravity = Vector3(0, -8.0, 0)
		pm.scale_min = 0.5
		_drops = Fx.particles(9, 0.42, Fx.quad(Vector2(0.03, 0.09)), Fx.spark_mat(Color(0.5, 0.78, 1.0), 0.9), pm)
		_drops.position.y = 0.95
		hero.add_child(_drops)
	if _drops: _drops.emitting = wet > 0.35 and not (scene == Scene.WAKE and t < 9.0)

# ================================================================ звуки места
func _listen() -> void:
	if not _loops.is_empty() and is_instance_valid(_loops.values()[0]): return
	_loops.clear()
	for q: Array in [["stream", "stream_loop", Vector3(0, 0, -4.2)], ["spring", "stream_loop", Vector3(6.0, 0.5, -8.0)], ["fall", "waterfall_loop", Vector3(22.6, -4, -30)], ["lake", "waterfall_loop", Vector3(24, -9, -14)], ["meadow", "meadow_loop", Vector3(50, 1, -42)]]:
		var at := Node3D.new()
		world.add_child(at)
		at.position = q[2]
		_loops[q[0]] = Sfx.loop(q[1], at)

func _sounds(dt: float) -> void:
	var p := hero.global_position
	var out := smoothstep(27.0, 34.0, p.x)
	var near := func(n: String, reach: float) -> float: return pow(clampf(1.0 - (_loops[n] as Node3D).global_position.distance_to(p) / reach, 0.0, 1.0), 1.3)
	var hush := 0.55 if scene == Scene.WAKE and t < 3.0 else 1.0
	_loops.stream.volume_linear = 1.3 * near.call("stream", 21.0) * hush
	_loops.spring.volume_linear = 0.9 * near.call("spring", 14.0) * hush
	_loops.fall.volume_linear = 2.0 * near.call("fall", 30.0) * (1.0 - out)
	_loops.lake.volume_linear = 1.0 * near.call("lake", 26.0) * (1.0 - out)
	_loops.meadow.volume_linear = out * 1.6
	(_loops.meadow as Node3D).global_position = p + Vector3(3, 2, -4)
	Sfx.breeze(0.15 + 0.85 * out)
	_drip -= dt
	if _drip <= 0.0:
		_drip = randf_range(0.8, 3.4)
		if out < 0.5: Sfx.play("drip", p + Vector3(randf_range(-9, 9), 1, randf_range(-8, 4)), randf_range(-12.0, -2.0), 1.0, 0.2)
	_bird -= dt
	if _bird <= 0.0:
		_bird = randf_range(0.7, 3.2)
		if out > 0.35: Sfx.play("bird", p + Vector3(randf_range(-12, 14), 5, randf_range(-12, 4)), randf_range(-14.0, -3.0), 1.0, 0.12)

# ================================================================ сцены
func _start(s: Scene) -> void:
	scene = s
	t = 0.0
	_done.clear()
	_from = hero.global_position
	hero.control = false
	hero.intent.clear()
	duel.hud.hide()
	var v := hero.visual()
	if s == Scene.WAKE:
		hero.yaw = atan2(1.0, 0.62)
		_rise = RisePose.new()
		v.skel.add_child(_rise)
		v.skel.move_child(_rise, 0)
		v.acted = _rise.arms
		_lids.show()
	else:
		stumbled = true
		v.acted = _flail
	duel.camera.hold = 1.0 if s == Scene.WAKE else 0.0
	_play_scene()

func _play_scene() -> void:
	if scene == Scene.WAKE: _wake()
	else: _stumble()

func _stop_scene() -> void:
	if scene == Scene.NONE: return
	scene = Scene.NONE
	var v := hero.visual()
	v.acted = Callable()
	v.palm = 0.0
	v.sway = Vector3.ZERO
	if _rise: _rise.queue_free(); _rise = null
	_lids.hide()
	duel.camera.hold = 0.0
	duel.hud.show()
	for q in _rubble: (q[0] as Node).queue_free()
	_rubble.clear()

func _finish() -> void:
	_stop_scene()
	hero.control = hero.alive()

## Любая клавиша пропускает сцену.
func _input(e: InputEvent) -> void:
	if not busy() or not on() or e.is_echo() or not e.is_pressed(): return
	if not (e is InputEventKey or e is InputEventMouseButton or e is InputEventJoypadButton): return
	if t < 0.35: return                                                 # это ещё нажатие, которым начали игру
	get_viewport().set_input_as_handled()
	if scene == Scene.STUMBLE: hero.global_position = _from; hero.reset_physics_interpolation()
	_finish()

func _once(at: float, what: Callable) -> void:
	if t < at or _done.has(at): return
	_done[at] = true
	what.call()

static func _k(x: float, a: float, b: float) -> float: return smoothstep(a, b, x)

## Камера: стоит в точке at (от героя), смотрит в точку to.
func _view(at: Vector3, to: Vector3, deg: float) -> void:
	var o := _from
	duel.camera.shot = Transform3D(Basis.IDENTITY, o + at).looking_at(o + to, Vector3.UP if absf((to - at).normalized().y) < 0.97 else Vector3.FORWARD)
	duel.camera.shot_fov = deg

# ------------------------------------------------------------ пробуждение
func _wake() -> void:
	_rise.t = t
	var v := hero.visual()
	_once(0.5, func() -> void: Sfx.play("drip", _from + Vector3(1, 1, 0), 2.0))
	_once(1.4, func() -> void: Sfx.play("drip", _from + Vector3(-1, 1, 1), 4.0, 0.9))
	_once(2.1, func() -> void: Sfx.play("drip", _from + Vector3(0, 1, 0.5), 5.0, 1.1))
	_once(4.55, func() -> void: Sfx.play("cough", _from + Vector3.UP, 3.0))
	_once(7.0, func() -> void: Sfx.play("cough", _from + Vector3.UP, 0.0, 0.96))
	_once(9.0, func() -> void: Sfx.play("gasp", _from + Vector3.UP, 0.0))
	_once(10.7, func() -> void: Sfx.play("mana_wake", _from + Vector3.UP, 1.0, 1.0, 0.0))
	_once(11.55, func() -> void:
		var at := v.to_global(v.tilt.transform * v.pose.right.hand) + Vector3.UP * 0.1
		Fx.light(at, Fx.MANA_HERO, 1.5, 7.0, 1.6)
		Fx.glow(at, Fx.MANA_HERO, 0.55, 0.45, 0.8)
		Fx.sparks(at, Vector3.UP, Fx.MANA_HERO, 16, 2.2, 50.0, 0.7, 0.8, 1.0))
	# кашель толчками
	_rise.shiver = 0.0
	for c: float in [4.62, 4.92, 5.24, 7.06, 7.42]: _rise.shiver += exp(-pow((t - c) * 9.0, 2.0))
	# веки: приоткрыл, зажмурился, открыл
	var open := 0.34 * _k(t, 2.4, 3.1) - 0.32 * _k(t, 3.2, 3.5) + 0.98 * _k(t, 3.6, 4.4)
	(_lids.material as ShaderMaterial).set_shader_parameter("open", open)
	_lids.visible = open < 0.99
	v.palm = 1.0 * _k(t, 10.9, 11.6) * (1.0 - _k(t, 13.0, 14.0)) * (0.85 + 0.15 * sin(t * 23.0))
	# лежит головой назад: лицо в 0.95 м за спиной
	var face := hero.facing()
	var side := face.cross(Vector3.UP)
	var head := -face * 1.24 + Vector3.UP * 0.20
	if t < 4.6:
		_view(head + Vector3(0, 1.02 - 0.09 * t, 0) + face * 0.40 + side * 0.10, head, 34.0)
	elif t < 10.5:
		var k := _k(t, 4.6, 10.5)
		_view(Vector3(2.3, 0.85, 2.3).lerp(Vector3(2.0, 1.25, 2.2), k), (-face * 0.45 + Vector3.UP * 0.35).lerp(Vector3.UP * 0.95, _k(t, 7.6, 10.0)), 38.0)
	else: _view(Vector3(1.05, 1.62, 1.35).lerp(Vector3(0.9, 1.72, 1.2), _k(t, 10.5, 13.0)), face * 0.18 + Vector3.UP * 1.30, 36.0)
	duel.camera.hold = 1.0 - _k(t, 12.6, WAKE)
	if t >= 13.4: v.acted = Callable()
	if t >= WAKE: _finish()

# ------------------------------------------------------------ чуть не оступился
func _stumble() -> void:
	var v := hero.visual()
	var out := Vector3(16.02, 0, OpenWorld.STUMBLE.y)
	var back := Vector3(15.1, 0, OpenWorld.STUMBLE.y - 0.2)
	_once(0.0, _crumble)
	_once(0.5, func() -> void: Sfx.play("gasp", hero.global_position + Vector3.UP, 4.0, 1.1); Fx.add_shake(0.35))
	hero.yaw = lerp_angle(hero.yaw, PI - 0.35 * _k(t, 0.0, 0.5) + 0.9 * _k(t, 1.9, 2.5) * (1.0 - _k(t, 3.2, 4.0)) * -1.0, 0.12)
	hero.global_position = _from.lerp(out, _k(t, 0.0, 0.55)).lerp(back, _k(t, 1.75, 2.35))
	# повело к пропасти, замер, отшатнулся
	v.sway = Vector3(0.62 * _k(t, 0.1, 0.8) + 0.06 * sin(t * 9.0) * _k(t, 0.5, 0.8) - 0.86 * _k(t, 1.55, 2.0) + 0.24 * _k(t, 2.2, 2.9), 0, 0) if t < 2.9 else Vector3.ZERO
	_view(Vector3(0.5, 5.6, 2.9), Vector3(1.5, -0.6, -0.5), 46.0)
	duel.camera.hold = _k(t, 0.0, 0.6) * (1.0 - _k(t, 3.2, STUMBLE))
	if t >= STUMBLE - 0.5: v.acted = Callable()
	if t >= STUMBLE: _finish()

## Руки ловят равновесие, потом он переводит дух, упершись в колени.
func _flail(pose: CastPose, dt: float) -> void:
	var wild := _k(t, 0.1, 0.4) * (1.0 - _k(t, 1.8, 2.3))
	var tired := _k(t, 2.2, 2.7) * (1.0 - _k(t, 3.3, 3.9))
	var e := 1.0 - exp(-20.0 * dt)
	pose.bend = lerpf(pose.bend, 0.55 * tired + 0.12 * wild, e)
	pose.nod = lerpf(pose.nod, 0.25 * tired + 0.35 * wild, e)
	pose.sink = lerpf(pose.sink, 0.14 * tired + 0.12 * wild, e)
	pose.twist = lerpf(pose.twist, 0.25 * sin(t * 8.0) * wild, e)
	for a: CastPose.Arm in [pose.left, pose.right]:
		var s := a.side
		var w := t * 11.0 + (0.0 if s > 0.0 else PI)
		var to := Vector3(s * 0.62, 1.42 + 0.26 * sin(w), 0.05 + 0.24 * cos(w)).lerp(Vector3(s * 0.20, 0.66, 0.26), tired)
		if wild + tired < 0.2: to = Vector3(s * 0.27, 1.0, 0.24)
		a.pos = a.pos.lerp(to, e)
		a.dir = a.dir.lerp(Vector3(s, 0.3, 0.1) if wild > tired else Vector3(0, -0.4, 1), e)
		a.palm = a.palm.lerp(Vector3(0, -1, 0.2), e)
		a.pole = a.pole.lerp(Vector3(s * 0.5, -1, -0.4), e)
		a.weight = lerpf(a.weight, 1.0, e)
		a.curl = lerpf(a.curl, 0.15, e)

## Край осыпается вниз.
func _crumble() -> void:
	var at := Vector3(16.3, -0.05, OpenWorld.STUMBLE.y)
	Sfx.play("crumble", at, 3.0, 1.0, 0.03)
	Fx.dust(at, Vector3.RIGHT, 9, 1.6, 0.7, 0.8, true)
	if not world.kit.on: return
	for i in 16:
		var b := MeshInstance3D.new()
		var m := BoxMesh.new()
		m.size = Vector3(randf_range(0.06, 0.2), randf_range(0.05, 0.14), randf_range(0.06, 0.2))
		b.mesh = m
		b.material_override = Fx.shared("rubble", func() -> StandardMaterial3D: var q := StandardMaterial3D.new(); q.albedo_color = Color("4b5261"); q.roughness = 0.95; return q)
		b.rotation = Vector3(randf() * TAU, randf() * TAU, 0)
		b.position = at + Vector3(randf_range(-0.05, 0.25), 0, randf_range(-0.7, 0.7))
		world.add_child(b)
		_rubble.append([b, Vector3(randf_range(0.2, 1.5), randf_range(0.0, 1.0), randf_range(-0.4, 0.4))])
