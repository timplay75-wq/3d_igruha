class_name MageVisual
extends BodyVisual
## Как маг выглядит: позы рук, плащ, заклинания в руках, щит. Модель, ходьба и смерть в BodyVisual.

@export var mana_color := Color(0.20, 0.62, 1.0)
@export var trim_color := Color(0.45, 0.6, 0.9)
@export var dressed := false          ## носит то, что выбрано в гардеробе

const HAIR: Array[StringName] = [&"Hair", &"HairTop"]   ## волосы отдельно: шлем прячет их все, шляпа только макушку
const SH_CAPE := preload("res://assets/shaders/cape.gdshader")
const SH_SHIELD := preload("res://assets/shaders/shield.gdshader")
const SH_SPIRIT := preload("res://assets/shaders/spirit.gdshader")
const OLD := preload("res://assets/models/mage_enemy.glb")
const FIRE := preload("res://assets/models/mage_fire.glb")
const WIND := preload("res://assets/models/mage_wind.glb")
const ICE := preload("res://assets/models/mage_ice.glb")
# у новых моделей свой цвет по уровню: ученик светлее, архимаг почти чёрный. У мага ветра отдельно одежда и шляпа
const FIRE_ROBE := [Vector3(1.75, 2.3, 2.1), Vector3.ONE, Vector3(0.20, 0.27, 0.30)]
const WIND_ROBE := [Vector3(1.25, 1.20, 1.05), Vector3.ONE, Vector3(0.22, 0.27, 0.36)]
const ICE_ROBE := [Vector3(0.90, 0.98, 1.08), Vector3(0.55, 0.68, 0.92), Vector3(0.16, 0.22, 0.40)]
const ICE_WEARS := {Face = 1, Shards = 2, Crown = 3}      ## что под цвет мантии не красим и с какого уровня надето: голова, лёд на плечах, корона
const COLD_ROBE := [Vector3(1.05, 1.25, 1.55), Vector3(0.80, 0.98, 1.45), Vector3(0.17, 0.25, 0.48)]      ## маг ветра и льда: одежда ветра, инеем
const COLD_HAT := [Vector3(1.05, 1.2, 1.5), Vector3(0.42, 0.62, 0.95), Vector3(0.07, 0.11, 0.24)]
const WIND_HAT := [Vector3(1.25, 1.15, 1.0), Vector3(0.45, 0.62, 0.60), Vector3(0.07, 0.09, 0.12)]

var mage: Mage
var cape: MageCape
var sit: SitPose
var _worn: Array[Node3D] = []         ## что прицеплено к рукам
var _right := ""                      ## как держит вещь в правой руке: blade, heavy, staff. Пусто: рука свободна
var _left := ""                       ## и в левой: shield, book
var _off_hand: Node3D                 ## сама вещь в левой руке
var _aim := Vector3(0.1, 0.6, 0.8)    ## куда смотрит оружие
var _aim2 := Vector3(-0.1, 0.5, 0.85) ## и второй кинжал в левой
var _swing: Array[KnightVisual.Frame_] = []     ## удар оружием, который сейчас идёт
var _from: KnightVisual.Frame_        ## поза, с которой он начался

var _hand := 1.0                      ## какой рукой следующий снаряд
var _thrust := [0.0, 0.0]             ## выброс руки вперёд: левая, правая
var _throw := 0.0
var _fling := 0.0                     ## волна: обе руки проносятся от бедра к другому боку
var _slam := 0.0
var _block := 0.0
var _ghost_in := 0.0
var _ghosts := 0
var _solid := {}                      ## чем покрашены части тела, пока герой прозрачный

# эффекты на теле
var orb: MeshInstance3D
var orb_mat: ShaderMaterial
var orb_glow: MeshInstance3D
var orb_glow_mat: ShaderMaterial
var orb_light: OmniLight3D
var orb_pull: GPUParticles3D
var orb_fire: GPUParticles3D
var drill: Array[MeshInstance3D] = [] ## заготовка сверла: тугая внутри, рыхлая снаружи
var drill_pull: GPUParticles3D
var _wind := 0.0                      ## на какой угол руки уже закрутили сверло
var hand_glow: Array[MeshInstance3D] = []
var hand_glow_mat: Array[ShaderMaterial] = []
var hand_fire: Array[GPUParticles3D] = []
var flame_root := Node3D.new()
var flame: GPUParticles3D
var flame_sparks: GPUParticles3D
var jet: MeshInstance3D
var jet_mat: ShaderMaterial
var _jet := 0.0
var flame_lights: Array[OmniLight3D] = []
var bubble: MeshInstance3D
var bubble_mat: ShaderMaterial
var bubble_light: OmniLight3D
var flask: Node3D
var acted := Callable()               ## сцена ставит руки сама: acted(pose, dt)
var palm := 0.0                       ## и зажигает ману на правой ладони
var _bubble_raise := 0.0
var _shatter := -1.0
var _hits: Array[Dictionary] = []
var _ready_ping := false
var _sharp_ping := false                ## сверло раскрутилось до пролома щита

func _ready() -> void:
	mage = get_parent() as Mage
	if dressed: model_scene = Wardrobe.model()
	super()
	_build_fx()
	add_child(ModeLook.new())
	add_child(RushLook.new())
	_listen()

func _skin_mat() -> ShaderMaterial: return Fx.mat(SH_BODY, {mana_color = mana_color, rim_color = trim_color})

func _put_model(scene: PackedScene) -> void:
	super(scene)
	sit = SitPose.new()
	skel.add_child(sit)
	skel.move_child(sit, pose.get_index())                            # сначала сел, потом руки
	_worn.clear()
	if dressed: _dress_up()

# ================================================================ одежда и вещи
## Надеть то, что сейчас в гардеробе. Смотрит только туда: второй такой же герой стоит в окне персонажа.
func wear() -> void:
	var scene := Wardrobe.model()
	if scene != model_scene: _put_model(scene)
	else: _dress_up()

func _dress_up() -> void:
	for n in _worn: n.queue_free()
	_worn.clear()
	if cape: cape.queue_free()
	cape = null
	mats = [mat]
	parts.assign(model.find_children("*", "MeshInstance3D", true, false).filter(func(p: Node) -> bool: return p.owner != null))
	var hidden: Array = Wardrobe.THINGS[Wardrobe.worn.head].get("hides", []) if Wardrobe.worn.has("head") else []
	for p in parts:
		p.material_override = mat
		p.visible = p == body or (HAIR.has(p.name) and not hidden.has(p.name))
	_right = ""
	_left = ""
	for place: String in Wardrobe.worn:
		var q: Dictionary = Wardrobe.THINGS[Wardrobe.worn[place]]
		if q.has("mesh"):
			for p in parts:
				# накидка плаща не лезет под наплечники
				if p.name == q.mesh and not (place == "back" and Wardrobe.worn.has("shoulders")):
					p.visible = true
					p.material_override = _colour(q)
		if q.has("cloth"):
			cape = MageCape.new()
			add_child(cape)
			cape.setup(skel, self, SH_CAPE)
			for i in 3: cape.mat.set_shader_parameter(["outer", "inner", "trim"][i], q.cloth[i])
		var pair: bool = Wardrobe.THINGS[Wardrobe.worn.get("right", "guy")].has("pair")
		if place == "left" and pair: continue                         # рука занята вторым кинжалом
		if q.has("file"): _give(place, q, Wardrobe.thing(Wardrobe.worn[place]))
		if q.has("pair"): _give("left", q, Wardrobe.thing(Wardrobe.worn[place]))
	_next_hand()

func _colour(q: Dictionary) -> ShaderMaterial:
	if not (q.has("tint") or q.has("glow") or q.has("cloth")): return mat
	var m := _skin_mat()
	m.set_shader_parameter("tint", q.get("tint", Vector3.ONE))
	m.set_shader_parameter("trim_tint", q.get("glow", Vector3.ONE))
	if q.has("cloth"):
		# накидка белая, её красим под ткань плаща; 1.04 и 0.72 это яркость белого после шейдера
		for w: Array in [["tint", q.cloth[0], 1.04], ["trim_tint", q.cloth[2], 0.72]]:
			var c := (w[1] as Color).srgb_to_linear()
			m.set_shader_parameter(w[0], Vector3(c.r, c.g, c.b) / w[2])
	mats.append(m)
	return m

## Вешает вещь на руку. Рукоять у всех вещей в начале координат, остриё вверх, поэтому место в кулаке одно на всех.
## Щит держится на предплечье: ремень у локтя, ручка в кулаке.
func _give(place: String, q: Dictionary, scene: PackedScene) -> void:
	var side := ".R" if place == "right" else ".L"
	var on_arm: bool = q.hold == "shield"
	var at := BoneAttachment3D.new()
	at.bone_idx = CastPose._bone(skel, ("LowerArm" if on_arm else "Wrist") + side)
	at.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	skel.add_child(at)
	at.bone_name = skel.get_bone_name(at.bone_idx)
	var thing := scene.instantiate() as Node3D
	at.add_child(thing)
	# место считаем в позе покоя: рука вытянута в сторону, ладонь вниз, большой палец вперёд
	var out := -1.0 if place == "right" else 1.0
	var knuckle := _rest_at("Middle2" + side)
	var fist := Vector3(knuckle.x - out * 0.024, knuckle.y - 0.033, (_rest_at("Index2" + side).z + _rest_at("Pinky2" + side).z) * 0.5)
	var hold := Transform3D(Basis(Vector3(out, 0, 0), Vector3(0, 0, 1), Vector3(0, -out, 0)), fist)
	match q.hold:
		"shield": hold = Transform3D(Basis(Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)), Vector3(fist.x - 0.105, fist.y + 0.078, fist.z))
		# книга на раскрытой ладони, низом к читателю
		"book": hold = Transform3D(Basis(Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(0, -1, 0)), knuckle + Vector3(-0.045, -0.047, 0.0))
	thing.transform = skel.get_bone_global_rest(at.bone_idx).affine_inverse() * hold * Transform3D(Basis.from_scale(Vector3.ONE * q.get("size", 1.0)), Vector3.ZERO)
	for p: MeshInstance3D in thing.find_children("*", "MeshInstance3D", true, false) + ([thing] if thing is MeshInstance3D else []):
		p.material_override = _colour(q)
		p.extra_cull_margin = 1.0
		parts.append(p)
	_worn.append(at)
	if place == "right": _right = q.hold
	else: _left = q.hold; _off_hand = thing

func _rest_at(bone: String) -> Vector3: return skel.get_bone_global_rest(CastPose._bone(skel, bone)).origin

# ================================================================ анимации
func _own_animations(lib: AnimationLibrary) -> void:
	# удар долетает на 0.10 с, как в правилах; замах почти срезан, иначе кулаки были бы вялыми
	var jab := _curve_warp([Vector2(0, 0.24), Vector2(0.10, 0.52), Vector2(0.17, 0.56), Vector2(0.42, 0.80)])
	var big := _curve_warp([Vector2(0, 0.17), Vector2(0.05, 0.24), Vector2(0.11, 0.53), Vector2(0.26, 0.57), Vector2(0.60, 0.83)])
	lib.add_animation("Jab_R", _warp(player.get_animation("Punch_Right"), 0.42, jab))
	lib.add_animation("Jab_L", _warp(player.get_animation("Punch_Left"), 0.42, jab))
	lib.add_animation("Hook", _warp(player.get_animation("Punch_Right"), 0.60, big))

func _shots() -> Array: return super() + [["punch", "m/Jab_R", 0.03, 0.12]]
func _upper_from() -> String: return "m/Jab_R"

# ================================================================ эффекты на теле
func _sprite(size: float, m: ShaderMaterial) -> MeshInstance3D:
	var g := MeshInstance3D.new()
	g.mesh = Fx.quad(Vector2.ONE)
	g.material_override = m
	g.scale = Vector3.ONE * size
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return g

func _build_fx() -> void:
	# шар в руках
	orb_mat = Fx.mat(Fx.SH_ORB, {power = 0.0})
	orb = MeshInstance3D.new()
	orb.mesh = Fx.orb_mesh()
	orb.material_override = orb_mat
	orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	orb.visible = false
	orb.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(orb)
	orb_glow_mat = Fx.mat(Fx.SH_GLOW, {color = Fx.FIRE, energy = 1.0})
	orb_glow = _sprite(1.0, orb_glow_mat)
	orb_glow.visible = false
	orb_glow.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(orb_glow)
	orb_light = OmniLight3D.new()
	orb_light.light_color = Color(1.0, 0.52, 0.2)
	orb_light.light_energy = 0.0
	orb_light.omni_range = 5.0
	orb_light.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(orb_light)
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE_SURFACE
	pm.emission_sphere_radius = 1.05
	pm.radial_velocity_min = -3.4
	pm.radial_velocity_max = -2.2
	pm.gravity = Vector3.ZERO
	pm.particle_flag_align_y = true
	pm.scale_min = 0.35
	pm.scale_max = 0.85
	pm.scale_curve = Fx.curve([Vector2(0, 0), Vector2(0.4, 1), Vector2(1, 0.3)])
	orb_pull = Fx.particles(40, 0.36, Fx.quad(Vector2(0.05, 0.34)), Fx.spark_mat(Fx.FIRE), pm)
	orb_pull.local_coords = true
	orb_pull.emitting = false
	orb_pull.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(orb_pull)
	orb_fire = Fx.particles(26, 0.42, Fx.quad(Vector2.ONE), Fx.fire_mat(1.5, 0.12), _small_fire(0.12, 0.28, 0.7))
	orb_fire.emitting = false
	orb_fire.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(orb_fire)
	# сверло в руках
	for q: Array in [[5.0, 1.0, 1.5], [2.4, 0.55, 1.1]]:
		var d := Fx.twist({color = Fx.wind_of(mage), energy = q[0], nose = q[1], turns = q[2], spin = 0.0})
		d.visible = false
		d.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(d)
		drill.append(d)
	var dm := pm.duplicate() as ParticleProcessMaterial
	dm.emission_sphere_radius = 1.3
	dm.tangential_accel_min = 14.0
	dm.tangential_accel_max = 22.0
	drill_pull = Fx.particles(36, 0.4, Fx.quad(Vector2(0.05, 0.34)), Fx.spark_mat(Fx.wind_of(mage), 3.0), dm)
	drill_pull.local_coords = true
	drill_pull.emitting = false
	drill_pull.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(drill_pull)
	# ладони
	for i in 2:
		var gm := Fx.mat(Fx.SH_GLOW, {color = mana_color, energy = 0.0})
		var g := _sprite(0.55, gm)
		g.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(g)
		hand_glow.append(g)
		hand_glow_mat.append(gm)
		var f := Fx.particles(16, 0.32, Fx.quad(Vector2.ONE), Fx.fire_mat(1.6, 0.1), _small_fire(0.05, 0.20, 0.42))
		f.emitting = false
		f.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(f)
		hand_fire.append(f)
	_build_flame()
	# щит
	bubble_mat = Fx.mat(SH_SHIELD, {color = mana_color, raise = 0.0})
	bubble = MeshInstance3D.new()
	bubble.mesh = HexDome.get_mesh()
	bubble.material_override = bubble_mat
	bubble.scale = Vector3(1.05, 1.22, 1.05)
	bubble.position.y = 0.92
	bubble.visible = false
	bubble.top_level = false
	bubble.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bubble)
	bubble_light = OmniLight3D.new()
	bubble_light.light_color = mana_color
	bubble_light.light_energy = 0.0
	bubble_light.omni_range = 4.0
	bubble_light.position.y = 1.0
	add_child(bubble_light)
	# фляга
	flask = _build_flask()
	flask.visible = false
	flask.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(flask)

var _long := 1.0                      ## какой доли обычной длины сейчас струя
func _build_flame() -> void:
	flame_root.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(flame_root)
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 0, 1)
	pm.spread = 10.5
	pm.initial_velocity_min = 16.0
	pm.initial_velocity_max = 21.0
	pm.damping_min = 25.0
	pm.damping_max = 30.0
	pm.gravity = Vector3(0, 2.2, 0)
	pm.scale_min = 1.05
	pm.scale_max = 1.75
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	pm.scale_curve = Fx.curve([Vector2(0, 0.16), Vector2(0.45, 0.72), Vector2(1, 1.0)])
	pm.collision_mode = ParticleProcessMaterial.COLLISION_RIGID
	pm.collision_friction = 0.5
	pm.collision_bounce = 0.05
	flame = Fx.particles(150, 0.52, Fx.quad(Vector2.ONE), Fx.fire_mat(1.25, 0.18), pm)
	flame.emitting = false
	flame.fixed_fps = 60
	flame.collision_base_size = 0.25
	# струя бьёт вперёд; больше 32 стен рядом видеокарта частицам не считает, поэтому лишнего вокруг не берём
	flame.visibility_aabb = AABB(Vector3(-4, -3, -3), Vector3(8, 7, 12))
	flame_root.add_child(flame)
	var sm := pm.duplicate() as ParticleProcessMaterial
	sm.spread = 15.0
	sm.initial_velocity_max = 25.0
	sm.scale_min = 0.5
	sm.scale_max = 1.1
	sm.angle_min = 0.0
	sm.angle_max = 0.0
	sm.scale_curve = null
	sm.particle_flag_align_y = true
	flame_sparks = Fx.particles(36, 0.55, Fx.quad(Vector2(0.05, 0.34)), Fx.spark_mat(Fx.FIRE), sm)
	flame_sparks.emitting = false
	flame_sparks.collision_base_size = 0.05
	flame_sparks.visibility_aabb = flame.visibility_aabb
	flame_root.add_child(flame_sparks)
	# сплошное ядро струи у ладоней, дальше его сменяют клубы
	jet = MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.62
	cone.bottom_radius = 0.07
	cone.height = 1.0
	cone.radial_segments = 20
	cone.rings = 10
	cone.cap_top = false
	cone.cap_bottom = false
	jet.mesh = cone
	jet_mat = Fx.mat(Fx.SH_PILLAR, {life = 0.0, energy = 2.0, twist = 0.6})
	jet.material_override = jet_mat
	jet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	jet.visible = false
	flame_root.add_child(jet)
	for i in 2:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.48, 0.16)
		l.light_energy = 0.0
		l.omni_range = [5.0, 6.5][i]
		l.shadow_enabled = i == 1
		flame_root.add_child(l)
		flame_lights.append(l)

func _build_flask() -> Node3D:
	var n := Node3D.new()
	var glass := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.075
	s.height = 0.15
	s.radial_segments = 8
	s.rings = 4
	glass.mesh = s
	glass.material_override = Fx._bright(Color(0.35, 1.0, 0.35), 1.7)
	n.add_child(glass)
	var neck := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.026
	c.bottom_radius = 0.026
	c.height = 0.10
	c.radial_segments = 6
	neck.mesh = c
	neck.position.y = 0.10
	neck.material_override = Fx._bright(Color(0.5, 0.42, 0.3), 0.5)
	n.add_child(neck)
	return n

# ================================================================ события боя
func _listen() -> void:
	mage.act_started.connect(_on_act)
	mage.bolt_fired.connect(func(p: Projectile) -> void:
		var i := 0 if _hand > 0.0 else 1
		_thrust[i] = 1.0
		_next_hand()
		Fx.bolt(p, mana_color)
		Fx.glow(p.global_position, mana_color, 0.9, 0.1, 3.0))
	mage.fireball_thrown.connect(func(p: Projectile) -> void:
		_throw = 1.0
		Fx.fireball(p)
		Fx.glow(p.global_position, Fx.FIRE, 1.2 + 1.5 * p.charge, 0.15, 2.5)
		Fx.add_shake(0.14 * p.charge))
	mage.pillar_placed.connect(func(p: FirePillar) -> void:
		_slam = 1.0
		Fx.pillar(p))
	mage.blade_fired.connect(func(p: Projectile) -> void:
		if p.kind == Projectile.Kind.BLADE: _thrust[0 if _hand > 0.0 else 1] = 1.0
		elif p.kind == Projectile.Kind.WAVE: _fling = 1.0
		else: _throw = 1.0
		_next_hand()
		if p.kind == Projectile.Kind.DRILL: Fx.drill(p); Fx.add_shake(0.3 * p.charge)
		else: Fx.blade(p)
		if p.kind == Projectile.Kind.WAVE: WindFx.wave(p))
	mage.swept.connect(func(got: Array[Fighter], lit: bool) -> void: Fx.sweep(mage, got, lit, _hand))
	mage.rift_placed.connect(func(r: Rift) -> void: Fx.rift(r))
	mage.vortex_placed.connect(func(v: Vortex) -> void:
		_slam = 1.0
		Fx.vortex(v))
	mage.gusted.connect(func(waves: Array[Vector3]) -> void:
		_throw = 1.0
		Fx.gust(mage, mage.muzzle(), mage.facing(), waves))
	mage.spell_cast.connect(func(_id: String) -> void: _next_hand())
	mage.mode_changed.connect(func(_m: Mage.Mode) -> void: _stretch_flame())
	mage.dashed.connect(func(d: Vector3) -> void:
		_ghosts = 3
		_ghost_in = 0.0
		Fx.dust(mage.global_position + Vector3.UP * 0.15, -d, 10, 4.0, 1.0, 0.55))
	mage.mana_dashed.connect(func() -> void:
		_ghosts = 7)
	mage.punch_swung.connect(func(i: int) -> void:
		if not _armed(): _play_shot("punch", ["Jab_R", "Jab_L", "Hook"][i]); return
		_from = KnightVisual.Frame_.new(0.0, pose.right.pos, _aim, pose.twist, pose.bend, pose.left.pos, pose.sink)
		var g := _wield(Mage.Act.NONE, Vector3.ZERO, Vector3.ZERO)
		_swing = Swing.frames(mage.gear.weapon, i, KnightVisual.Frame_.new(0.0, g[0], g[1], 0.0, 0.0, Vector3(0.27, 1.08, 0.30))))
	mage.blow_fell.connect(func(i: int) -> void:
		if not _armed(): return
		var w := mage.gear.weapon
		if w.look == "slash" and i == 2: Fx.chop(mage, w.reach + 0.1, 0.07)
		elif w.look == "slash": Fx.slash(mage, w.reach + 0.2, w.arc, -1.0 if i == 1 else 1.0)
		elif w.look == "thrust": Fx.thrust(mage, mage.facing(), 2.6 if i == 2 else 2.0, 0.09)
		elif i == 0: Fx.thrust(mage, mage.facing(), 1.0, 0.06)
		else: Fx.slash(mage, w.reach, w.arc, -1.0))
	mage.punch_landed.connect(func(m: Fighter, i: int) -> void:
		var d := (m.global_position - mage.global_position).normalized()
		var w := mage.gear.weapon
		if not _armed() or w.blunt:
			Fx.punch_hit(m.chest() + Vector3.UP * 0.2 - d * 0.35, d, i == 2)
			if i == 2: Fx.hit_stop(0.045)
		else: Fx.sword_hit(m.chest() - d * m.hit_radius() * 0.6, d, i == 2, m.shielded())
		if w.mana[i] > 0.0 and mage.against(m):
			# мана течёт из врага к посоху
			Fx.sparks(m.chest(), -d, mana_color, 14 if i == 2 else 8, 8.0, 28.0, 1.1, 0.4, 0.0)
			Fx.glow(m.chest() - d * 0.3, mana_color, 1.3, 0.16, 2.4))
	mage.cast_broken.connect(func(a: Mage.Act) -> void:
		if a == Mage.Act.DRINK: return
		Fx.fizzle(orb.global_position if a == Mage.Act.CHARGE else mage.muzzle(), mana_color if a == Mage.Act.BOLT else (hand_glow_mat[0].get_shader_parameter("color") if a == Mage.Act.SPELL else Fx.WIND if a >= Mage.Act.BLADE else Fx.FIRE), 0.3 if a == Mage.Act.DRILL else orb.scale.x))
	mage.shield_raised.connect(func() -> void: _shatter = -1.0; _hits.clear(); _bubble_raise = 0.0; _block = 1.0)
	mage.shield_hit.connect(func(h: Hit) -> void:
		_add_ripple(h)
		_block = 1.0
		if not h.drips():
			Fx.sparks(h.pos, (h.pos - mage.chest()).normalized(), mana_color, 12, 6.0, 70.0)
			Fx.glow(h.pos, mana_color, 1.1, 0.14, 2.6))
	mage.shield_broken.connect(func(h: Hit) -> void:
		_add_ripple(h)
		_shatter = 0.0
		Fx.sparks(mage.chest(), Vector3.UP, mana_color, 46, 10.0, 180.0, 1.4, 0.7, 6.0)
		Fx.glow(mage.chest(), mana_color, 4.0, 0.22, 2.2)
		Fx.ring(mage.global_position, 2.6, mana_color, 0.35, 3.0)
		Fx.light(mage.chest(), mana_color, 8.0, 7.0, 0.35)
		Fx.add_shake(0.35)
		Fx.hit_stop(0.05))
	mage.backfired.connect(func(power: float) -> void:
		Fx.explosion(mage.muzzle(), Balance.fireball_blast(power) * mage.size(Spells.School.FIRE) * 0.6, power * 0.7, true))
	mage.healed.connect(func(_x: float) -> void:
		_flash = 0.7; _flash_color = Fx.HEAL
		Fx.sparks(mage.global_position + Vector3.UP * 0.4, Vector3.UP, Fx.HEAL, 26, 4.5, 40.0, 0.9, 0.9, -1.0)
		Fx.light(mage.chest(), Fx.HEAL, 2.5, 4.0, 0.5))

func _on_act(a: Mage.Act) -> void:
	match a:
		Mage.Act.CHARGE, Mage.Act.DRILL: _ready_ping = false; _sharp_ping = false
		Mage.Act.WAVE: WindFx.gather(mage, self, _hand)
		Mage.Act.DASH: tree.set("parameters/punch/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)

func _shows_hit() -> bool: return mage.act != Mage.Act.PUNCH

func _on_died(h: Hit) -> void:
	super(h)
	if h.push.length() > 0.5: Fx.sparks(mage.chest(), h.push.normalized(), mana_color, 30, 8.0, 60.0, 1.2, 0.8)

## Струя огнемёта на экране той же длины, что бьёт: в режиме длиннее или короче.
func _stretch_flame() -> void:
	_long = mage.flame_kept()
	var k := mage.size(Spells.School.FIRE) * _long
	for q: Array in [[flame, 21.0], [flame_sparks, 25.0]]:
		var pm := (q[0] as GPUParticles3D).process_material as ParticleProcessMaterial
		pm.initial_velocity_min = 16.0 * k
		pm.initial_velocity_max = q[1] * k
		pm.damping_min = 25.0 * k
		pm.damping_max = 30.0 * k

## Вид противника: модель по стихии, цвет одежды и рост по уровню.
func dress(l: AILevel) -> void:
	var cold := l.school == AILevel.School.COLD
	var wind := l.school == AILevel.School.WIND or cold
	var ice := l.school == AILevel.School.ICE
	var scene: PackedScene = (WIND if wind else ICE if ice else FIRE) if Balance.MAGE_MEN else OLD
	if scene != model_scene: _put_model(scene)
	mats = [mat]
	mat.set_shader_parameter("tint", l.robe)
	mat.set_shader_parameter("trim_tint", l.trim)
	# у мага двух стихий бирюзовая только кайма, а прежний маг ветра был перекрашенным магом огня
	mat.set_shader_parameter("windy", 1.0 if (wind or ice) and scene == OLD else 0.0)
	mat.set_shader_parameter("windy_trim", 0.0 if l.school == AILevel.School.FIRE or scene == WIND or scene == ICE else 1.0)
	if scene != OLD: mat.set_shader_parameter("tint", (COLD_ROBE if cold else WIND_ROBE if wind else ICE_ROBE if ice else FIRE_ROBE)[l.rank - 1])
	elif ice: mat.set_shader_parameter("tint", l.robe * Vector3(0.9, 0.8, 1.7))
	if scene == ICE:
		for p in parts:
			if not ICE_WEARS.has(String(p.name)): continue
			p.visible = l.rank >= int(ICE_WEARS[String(p.name)])
			p.material_override = _colour({tint = Vector3.ONE * 0.8})
		for m in mats: m.set_shader_parameter("rim_color", Color(0.40, 0.68, 1.0))
	if scene == WIND:
		for p in parts: if p != body: p.material_override = _colour({tint = (COLD_HAT if cold else WIND_HAT)[l.rank - 1]})
		for m in mats: m.set_shader_parameter("rim_color", Color(0.45, 0.80, 1.0) if cold else Color(0.25, 0.75, 0.62))
	tilt.scale = Vector3.ONE * l.tall
	_tall = l.tall

func reset() -> void:
	super()
	_shatter = -1.0; _bubble_raise = 0.0; _hits.clear()
	_thrust = [0.0, 0.0]; _throw = 0.0; _fling = 0.0; _slam = 0.0; _block = 0.0; _ghosts = 0
	if cape: cape.snap.call_deferred()

func _add_ripple(h: Hit) -> void:
	var d := bubble.global_transform.basis.inverse() * (h.pos - bubble.global_position)
	_hits.push_front({dir = d.normalized(), age = 0.0})
	if _hits.size() > 4: _hits.pop_back()

func warm(on: bool) -> void:
	super(on)
	for n: Node3D in [orb, orb_glow, bubble, jet, flask, drill[0], drill[1]]: n.visible = on
	for p: GPUParticles3D in [orb_pull, orb_fire, drill_pull, flame, flame_sparks, hand_fire[0], hand_fire[1]]: p.emitting = on
	bubble_mat.set_shader_parameter("raise", 1.0)

# ================================================================ каждый кадр
func _process(dt: float) -> void:
	super(dt)
	_arms(dt)
	_cast_fx(dt)
	_shield_fx(dt)
	_dash_fx(dt)

func _darting() -> bool: return mage.act == Mage.Act.DASH
func _leaning(v: Vector3) -> Vector3: return v.normalized() * 0.42 if _darting() else super(v)

## Правая рука с мечом или посохом: где кулак и куда смотрит остриё. Обычные позы рассчитаны на открытую ладонь.
## Посох и меч сами ничего не делают, поэтому просто повторяют то, что колдует рука.
func _wield(act: Mage.Act, pos: Vector3, dir: Vector3) -> Array[Vector3]:
	var staff := _right == "staff"
	var go := clampf(mage.velocity.length() / Balance.SPEED, 0.0, 1.0)
	var at := Vector3(-0.31, 1.04 + sin(_t * 2.0) * 0.012, 0.26 - 0.06 * go)
	var aim := Vector3(0.22, 0.42 - 0.12 * go, 0.88)
	if staff:
		at = Vector3(-0.42, 1.06 + sin(_t * 2.0) * 0.008, 0.18 - 0.06 * go)
		aim = Vector3(-0.07, 1.0, 0.05 - 0.28 * go)
	elif _right == "spear":
		at = Vector3(-0.38, 1.02 + sin(_t * 2.0) * 0.008, 0.06 - 0.06 * go)
		aim = Vector3(0.10, 0.30 + 0.15 * go, 0.95)
	elif _right == "heavy":
		at = Vector3(-0.27, 1.32, 0.22)                               # лежит на плече: локоть внизу, кулак перед плечом
		aim = Vector3(-0.10, 0.40, -0.91)
	match act:
		Mage.Act.CHARGE, Mage.Act.DRILL:
			# остриём в шар или в сверло: сила копится на конце
			at = Vector3(-0.27, 1.02, 0.16) if act == Mage.Act.CHARGE else Vector3(-0.17, 1.17, 0.20)
			aim = Vector3(0.30, 0.42, 0.72) if act == Mage.Act.CHARGE else Vector3(0.12, 0.06, 1.0)
		Mage.Act.FLAME: at = Vector3(-0.42, 1.12, 0.06); aim = Vector3(-0.22, 0.95, 0.25)
		Mage.Act.PILLAR: at = Vector3(-0.36, 1.05, 0.24); aim = Vector3(-0.05, 1.0, 0.30)
		Mage.Act.VORTEX:
			var turn := mage.act_time * 17.0
			at = Vector3(-0.30 + cos(turn) * 0.08, 1.20, 0.30 + sin(turn) * 0.08)
			aim = Vector3(cos(turn) * 0.45, 1.0, 0.25 + sin(turn) * 0.45)
		Mage.Act.GUST: if mage.act_time < Balance.GUST_WINDUP: at = Vector3(-0.32, 1.16, 0.02); aim = Vector3(-0.10, 0.80, -0.55)
		Mage.Act.BLADE, Mage.Act.SWEEP, Mage.Act.WAVE, Mage.Act.RIFT: at = pos; aim = dir
		Mage.Act.BOLT: at = Vector3(-0.34, 1.18, 0.04); aim = Vector3(-0.05, 0.95, -0.25) if staff else Vector3(0.05, 0.55, 0.80)
		Mage.Act.DASH: at = Vector3(-0.36, 1.00, -0.08); aim = Vector3(-0.15, 0.45, -0.88) if staff else Vector3(-0.30, -0.05, -0.95)
	if _slam > 0.0 and (act == Mage.Act.PILLAR or act == Mage.Act.VORTEX or act == Mage.Act.NONE):
		var f := smoothstep(0.0, 0.5, _slam)
		at = at.lerp(Vector3(-0.32, 1.58, 0.20), f)
		aim = aim.lerp(Vector3(0.0, 1.0, 0.15), f)
	if _throw > 0.0 and (act == Mage.Act.NONE or act == Mage.Act.BOLT or act == Mage.Act.GUST):
		var f := smoothstep(0.0, 0.6, _throw)
		at = at.lerp(Vector3(-0.14, 1.20, 0.50), f)
		aim = aim.lerp(Vector3(0.05, 0.40, 0.90), f)
	if _thrust[1] > 0.0:
		var f := smoothstep(0.0, 0.55, _thrust[1])
		at = at.lerp(Vector3(-0.10, 1.25, 0.52), f)
		aim = aim.lerp(Vector3(0.05, 0.62, 0.78) if staff else Vector3(0.04, 0.12, 1.0), f)
	return [at, aim.normalized()]

## Бьёт ли оружием. Если вещи выбраны «только для вида», в руке меч, а бьёт кулаками, как раньше.
func _armed() -> bool: return _right != "" and not mage.gear.weapon.fists()

## Колдуют по очереди обеими руками, а если одна занята, то свободной или той, что с оружием.
func _next_hand() -> void: _hand = -1.0 if _right != "" or _left != "" else -_hand

## Куда поставить руки. Для каждого действия своя поза, между ними плавный переход.
func _arms(dt: float) -> void:
	if acted.is_valid(): acted.call(pose, dt); return
	for i in 2: _thrust[i] = maxf(0.0, _thrust[i] - dt * 5.0)
	_throw = maxf(0.0, _throw - dt * 3.2)
	_fling = maxf(0.0, _fling - dt * 3.0)
	_slam = maxf(0.0, _slam - dt * 2.6)
	_block = maxf(0.0, _block - dt * 2.4)
	var twist := 0.0
	var bend := 0.0
	var nod := 0.0
	var sink := 0.0
	var k := 14.0
	var act := mage.act
	var c := mage.charge
	if act == Mage.Act.DRILL: _wind += dt * lerpf(6.0, 19.0, c)
	if act == Mage.Act.PUNCH and _armed() and not _swing.is_empty(): _strike(dt); return
	var shiver := Vector3(sin(_t * 61.0), sin(_t * 53.0 + 1.0), sin(_t * 47.0 + 2.0))
	for a: CastPose.Arm in [pose.left, pose.right]:
		var s := a.side
		var i := 0 if s > 0.0 else 1
		var breathe := sin(_t * 2.0 + s) * 0.012
		# готов к бою: руки приподняты, ладони вперёд
		var pos := Vector3(s * 0.27, 1.08 + breathe, 0.30)
		var dir := Vector3(-s * 0.15, 0.55, 0.85)
		var palm := Vector3(-s * 0.55, -0.35, 0.5)
		var pole := Vector3(s * 0.75, -0.8, -0.45)
		var weight := 0.85 - 0.45 * clampf(mage.velocity.length() / Balance.SPEED, 0.0, 1.0)
		var curl := 0.35
		if mage.shield:
			if s > 0.0:
				pos = Vector3(0.20, 1.34, 0.40 + 0.10 * _block)
				dir = Vector3(0.0, 1.0, 0.12); palm = Vector3(0, 0, 1)
				weight = 1.0; curl = 0.05
			bend += 0.03
		if mage.seated > 0.0:
			# сидит, руки на подлокотниках, смотрит в карту на столе
			pos = pos.lerp(Vector3(s * 0.37, 0.86, 0.06), mage.seated); dir = Vector3(0, -0.25, 1); palm = Vector3(0, -1, 0); pole = Vector3(s * 0.6, -0.3, -1.0)
			weight = lerpf(weight, 1.0, mage.seated); curl = 0.45
			nod = 0.22 * mage.seated
		match act:
			Mage.Act.BLADE:
				# замах от другого плеча, потом рука режет поперёк
				if (i == 0) == (_hand > 0.0):
					pos = Vector3(-s * 0.16, 1.32, 0.24); dir = Vector3(-s * 0.7, 0.5, 0.3); palm = Vector3(s * 0.6, -0.3, 0.5); weight = 1.0; curl = 0.05
					twist = s * 0.45
				k = 34.0
			Mage.Act.GUST:
				if mage.act_time < Balance.GUST_WINDUP:
					pos = Vector3(s * 0.26, 1.14, 0.08); dir = Vector3(0, 0.8, 0.4); palm = Vector3(0, 0, 1); weight = 1.0; curl = 0.05
					bend = -0.10
				k = 40.0
			Mage.Act.VORTEX:
				# раскручивает руками: кисти ходят по кругу навстречу
				var turn := mage.act_time * 17.0 + (0.0 if s > 0.0 else PI)
				pos = Vector3(cos(turn) * 0.20, 1.12 + 0.18 * mage.act_time / Balance.VORTEX_CAST, 0.38 + sin(turn) * 0.13)
				dir = Vector3(-s * 0.4, 0.4, 0.8); palm = Vector3(-s, 0, 0.1); weight = 1.0; curl = 0.15
				k = 30.0
			Mage.Act.SWEEP:
				# весь корпус уходит в замах, потом рука проносится от плеча до плеча
				var done := mage.act_time >= Balance.SWEEP_WINDUP
				if (i == 0) == (_hand > 0.0):
					pos = Vector3(s * 0.62, 1.16, 0.26) if done else Vector3(-s * 0.32, 1.34, 0.10)
					dir = Vector3(s * 0.9, 0.1, 0.4) if done else Vector3(-s * 0.8, 0.5, 0.1); palm = Vector3(s * 0.5, -0.4, 0.6); weight = 1.0; curl = 0.0
					twist = -s * 0.60 if done else s * 0.75
				k = 40.0 if done else 20.0
			Mage.Act.WAVE:
				# обе руки уходят к бедру за спину, корпус скручен: там копится серп
				var f := smoothstep(0.0, 0.6, mage.act_time / Balance.WAVE_WINDUP)
				pos = Vector3(_hand * lerpf(0.28, 0.46, f) + s * 0.11, lerpf(1.16, 1.02, f), lerpf(0.26, -0.12, f)); dir = Vector3(_hand * 0.75, 0.25, 0.1); palm = Vector3(-_hand * 0.2, 0.1, 1); weight = 1.0; curl = 0.1
				twist = -_hand * 0.85 * f; bend = 0.10 * f
				k = 30.0
			Mage.Act.RIFT:
				# рука вверх и рубит сверху вниз
				var chop := mage.act_time >= Balance.RIFT_CAST
				if (i == 0) == (_hand > 0.0):
					pos = Vector3(s * 0.08, 0.98, 0.58) if chop else Vector3(s * 0.18, 1.86, 0.08)
					dir = Vector3(0, -0.1, 1) if chop else Vector3(0, 1, -0.2); palm = Vector3(-s, 0, 0.1); weight = 1.0; curl = 0.0
				bend = 0.24 if chop else -0.12
				k = 44.0 if chop else 26.0
			Mage.Act.SPELL:
				if mage.casting:
					var q := mage.casting.pose(s, (i == 0) == (_hand > 0.0))
					pos = q.get("pos", pos); dir = q.get("dir", dir); palm = q.get("palm", palm); pole = q.get("pole", pole)
					weight = q.get("weight", 1.0 if q.has("pos") else weight); curl = q.get("curl", curl)
					twist += q.get("twist", 0.0); bend = q.get("bend", bend); nod = q.get("nod", nod); k = q.get("k", 24.0)
					sink = q.get("sink", 0.0)
			Mage.Act.DRILL:
				# ладони ходят вокруг сверла: чем туже закручено, тем быстрее и ближе
				var a2 := _wind + (0.0 if s > 0.0 else PI)
				var r := lerpf(0.25, 0.15, c)
				pos = Vector3(cos(a2) * r, 1.22 + 0.06 * c + sin(a2) * r, 0.38 + 0.06 * c) + shiver * 0.010 * c * c
				dir = Vector3(-cos(a2) * 0.4, 0.5 - sin(a2) * 0.4, 0.8); palm = Vector3(-cos(a2), -sin(a2), 0.1); weight = 1.0; curl = 0.2
				bend = -0.14 * c; nod = 0.10 * c
				k = 36.0
			Mage.Act.BOLT:
				var mine := (i == 0) == (_hand > 0.0)
				if mine:
					pos = Vector3(s * 0.30, 1.22, 0.06); dir = Vector3(0, 0.7, 0.7); palm = Vector3(0, -0.3, 1); weight = 1.0; curl = 0.2
					twist = -s * 0.30
				k = 42.0
			Mage.Act.CHARGE:
				var r := lerpf(0.10, 0.36, c)
				pos = Vector3(s * (r + 0.06), 1.22 + 0.16 * c, 0.40 + 0.10 * c) + shiver * 0.012 * c * c
				dir = Vector3(-s * 0.1, 0.5, 0.75); palm = Vector3(-s, 0.05, 0.1); pole = Vector3(s * 1.0, -0.45, -0.3)
				weight = 1.0; curl = 0.18
				bend = -0.16 * c; nod = 0.12 * c
				k = 16.0
			Mage.Act.FLAME:
				pos = Vector3(s * 0.11, 1.17, 0.47) + shiver * 0.010
				dir = Vector3(-s * 0.05, 0.75, 0.55); palm = Vector3(-s * 0.15, -0.15, 1); pole = Vector3(s, -0.7, -0.2)
				weight = 1.0; curl = 0.10
				bend = 0.14; nod = -0.05
				k = 22.0
			Mage.Act.PILLAR:
				var f := clampf(mage.act_time / Balance.PILLAR_CAST, 0.0, 1.0)
				if mage.act_time < Balance.PILLAR_CAST:
					# черпает огонь снизу
					pos = Vector3(s * lerpf(0.36, 0.26, f), lerpf(0.88, 0.98, f), lerpf(0.22, 0.36, f)) + shiver * 0.008 * f
					dir = Vector3(0, 0.05, 1); palm = Vector3(-s * 0.2, 1, 0); weight = 1.0; curl = 0.35
					bend = 0.22 * f; nod = -0.1
					k = 18.0
			Mage.Act.DRINK:
				if s == _sip():
					var up := smoothstep(0.0, 0.32, mage.act_time) * (1.0 - smoothstep(0.88, 1.1, mage.act_time))
					pos = Vector3(s * 0.22, 1.05, 0.30).lerp(Vector3(s * 0.05, 1.56, 0.24), up)
					dir = Vector3(-s * 0.7, 0.35, 0.3); palm = Vector3(-s * 0.3, -0.2, -1); weight = 1.0; curl = 0.85
					nod = -0.42 * up; bend = -0.08 * up
				k = 16.0
			Mage.Act.DASH:
				pos = Vector3(s * 0.34, 0.98, -0.16); dir = Vector3(s * 0.2, -0.7, -0.6); palm = Vector3(0, 0, -1); weight = 0.9; curl = 0.4
				k = 24.0
			Mage.Act.PUNCH, Mage.Act.STAGGER: weight = 0.0; k = 40.0
			Mage.Act.DEAD: weight = 0.0; k = 20.0
		# выброс руки после снаряда
		if _thrust[i] > 0.0 and act != Mage.Act.PUNCH and act != Mage.Act.DEAD and act != Mage.Act.STAGGER:
			var f := smoothstep(0.0, 0.55, _thrust[i])
			pos = pos.lerp(Vector3(s * 0.07, 1.27, 0.56), f); dir = Vector3(0, 0.75, 0.6); palm = Vector3(0, -0.1, 1); weight = maxf(weight, f); curl = 0.0
			twist += s * 0.34 * f * -1.0 * -1.0
			k = 50.0
		# бросок фаербола: обе руки вперёд, корпус следом
		if _throw > 0.0 and (act == Mage.Act.NONE or act == Mage.Act.BOLT or act == Mage.Act.GUST):
			var f := smoothstep(0.0, 0.6, _throw)
			pos = pos.lerp(Vector3(s * 0.15, 1.18, 0.55), f); dir = Vector3(-s * 0.1, 0.6, 0.8); palm = Vector3(0, -0.2, 1); weight = maxf(weight, f); curl = 0.0
			bend = 0.26 * f
			k = 46.0
		# волна: руки и корпус проносятся к другому боку вслед за серпом
		if _fling > 0.0 and (act == Mage.Act.NONE or act == Mage.Act.BOLT):
			var f := smoothstep(0.0, 0.6, _fling)
			pos = pos.lerp(Vector3(_hand * 0.34 + s * 0.13, 1.20, 0.44), f); dir = Vector3(_hand * 0.7, 0.2, 0.7); palm = Vector3(_hand * 0.2, -0.3, 1); weight = maxf(weight, f); curl = 0.0
			twist -= _hand * 0.55 * f; bend = 0.18 * f
			k = 44.0
		# столб: руки рывком вверх, огонь следом
		if _slam > 0.0 and (act == Mage.Act.PILLAR or act == Mage.Act.NONE):
			var f := smoothstep(0.0, 0.5, _slam)
			pos = pos.lerp(Vector3(s * 0.30, 1.86, 0.22), f); dir = Vector3(s * 0.1, 1, 0.1); palm = Vector3(-s * 0.3, 0, 1); pole = Vector3(s, -0.3, 0.2); weight = maxf(weight, f); curl = 0.1
			bend = -0.16 * f; nod = -0.16 * f
			k = 34.0
		if not mage.control and act == Mage.Act.NONE: weight *= 0.35
		var e := _ease(k, dt)
		if s < 0.0 and _right != "" and weight > 0.0:
			var g := _wield(act, pos, dir)
			_aim = (_aim if _aim.dot(g[1]) > -0.95 else (_aim + Vector3.UP * 0.3).normalized()).slerp(g[1], e).normalized()
			a.pos = a.pos.lerp(g[0], e)
			# клинок уходит назад через плечо: предплечье смотрит вверх, туда же и кисть, иначе запястье ломается
			var up := smoothstep(0.2, 0.7, -_aim.z) if _right == "heavy" and act != Mage.Act.DASH else 0.0
			_hold(a, _aim, (a.pos - Vector3(-0.153, 1.43, 0.06)).lerp(Vector3(-0.05, 0.4, 0.1), up))
			a.pole = a.pole.lerp(Vector3(-0.8, -0.7, -0.35), e)
			a.weight = lerpf(a.weight, 1.0, _ease(maxf(k, 18.0), dt))
			a.curl = lerpf(a.curl, 0.92, e)
			continue
		if s > 0.0 and _left == "shield" and (act == Mage.Act.NONE or act == Mage.Act.BOLT or act == Mage.Act.BLADE or act == Mage.Act.SWEEP or act == Mage.Act.RIFT) and weight > 0.0:
			# поднял щит маны, поднял и этот
			# предплечье лежит поперёк груди, запястье прямое
			pos = Vector3(0.06, 1.30, 0.34 - 0.05 * _block) if mage.shield else Vector3(0.10, 1.18, 0.32)
			dir = Vector3(-0.92, 0.12, 0.36) if mage.shield else Vector3(-0.84, 0.02, 0.54)
			palm = -dir.cross(Vector3.DOWN); pole = Vector3(0.55, -1.0, -0.1); weight = 1.0; curl = 0.95
		if s > 0.0 and _left == "book" and weight > 0.0 and not (act == Mage.Act.DRINK and s == _sip()):
			pos = Vector3(0.20, 1.12, 0.34); dir = Vector3(-0.25, 0.12, 0.95); palm = Vector3(0.10, 1.0, -0.35); pole = Vector3(0.8, -0.8, -0.3); weight = 1.0; curl = 0.25
		if s > 0.0 and _left == "blade" and weight > 0.0 and act != Mage.Act.DRINK:
			_aim2 = _aim2.slerp(Vector3(-0.22, 0.42, 0.88).normalized() if act == Mage.Act.NONE else (dir + Vector3(0, 0.01, 0)).normalized(), e).normalized()
			a.pos = a.pos.lerp(pos, e)
			_hold(a, _aim2, a.pos - Vector3(0.153, 1.43, 0.06))
			a.pole = a.pole.lerp(Vector3(0.8, -0.7, -0.35), e)
			a.weight = lerpf(a.weight, 1.0, _ease(maxf(k, 18.0), dt))
			a.curl = lerpf(a.curl, 0.92, e)
			continue
		a.pos = a.pos.lerp(pos, e)
		a.dir = a.dir.lerp(dir, e)
		a.palm = a.palm.lerp(palm, e)
		a.pole = a.pole.lerp(pole, e)
		a.weight = lerpf(a.weight, weight, _ease(maxf(k, 18.0), dt))
		a.curl = lerpf(a.curl, curl, e)
	var e2 := _ease(20.0, dt)
	pose.twist = lerpf(pose.twist, twist, e2)
	pose.bend = lerpf(pose.bend, bend, e2)
	pose.nod = lerpf(pose.nod, nod, e2)
	pose.sink = lerpf(pose.sink, sink, e2)
	sit.sit = mage.seated

## Удар оружием: обе руки и корпус идут точно по кадрам, без запаздывания.
func _strike(dt: float) -> void:
	var f := Swing.at(_swing, _from, mage.act_time + Engine.get_physics_interpolation_fraction() / Engine.physics_ticks_per_second)
	pose.twist = f.twist; pose.bend = f.bend; pose.nod = -f.bend * 0.45; pose.sink = f.low
	var turn := func(shoulder: Vector3) -> Vector3: return shoulder.rotated(Vector3.UP, f.twist)
	var r := pose.right
	_aim = f.blade.normalized()
	r.pos = f.hand
	_hold(r, _aim, r.pos - turn.call(Vector3(-0.153, 1.43, 0.06)))
	r.pole = Vector3(-0.8, -0.7, -0.35)
	r.curl = 0.92
	r.weight = lerpf(r.weight, 1.0, _ease(40.0, dt))
	var l := pose.left
	var e := _ease(30.0, dt)
	l.weight = lerpf(l.weight, 1.0, e)
	l.pole = Vector3(0.8, -0.8, -0.3)
	if _left == "blade":
		var hits := mage.punch_index > 0
		_aim2 = _aim2.slerp((Vector3(-0.15, 0.0, 0.98) if hits else Vector3(-0.1, 0.5, 0.85)).normalized(), e).normalized()
		l.pos = f.off
		_hold(l, _aim2, l.pos - turn.call(Vector3(0.153, 1.43, 0.06)))
		l.curl = 0.92
		return
	if _left == "book": f.off = Vector3(0.24, 1.10, 0.28)
	elif _right == "heavy": f.off = f.hand - _aim * 0.13                # вторая рука на рукояти
	l.pos = l.pos.lerp(f.off, e if _right != "heavy" else 1.0)
	if _right == "heavy":
		_hold(l, _aim, l.pos - turn.call(Vector3(0.153, 1.43, 0.06)))
		l.curl = 0.92
	elif _left == "book":
		l.dir = Vector3(-0.25, 0.12, 0.95); l.palm = Vector3(0.10, 1.0, -0.35)
	else:
		l.dir = (l.pos - turn.call(Vector3(0.153, 1.43, 0.06))).normalized() + Vector3(0, 0.25, 0.2)
		l.palm = Vector3(-0.8, -0.4, 0.1)
		l.curl = lerpf(l.curl, 0.6, e)

func _skin(dt: float) -> void:
	_melt(mage.ghostly())
	super(dt)
	var e := clampf(mage.mana / mage.mana_max(), 0.0, 1.0) if mage.alive() else 0.0
	_paint_all("energy", e)
	if cape:
		cape.mat.set_shader_parameter("energy", e)
		cape.mat.set_shader_parameter("flash", Color(_flash_color, _flash * 0.5))
		cape.transparency = _dissolve
		cape.visible = _dissolve < 0.95

## В мана-рывке герой полупрозрачный и синеватый.
func _melt(on: bool) -> void:
	if on == not _solid.is_empty(): return
	if on:
		var m := Fx.mat(SH_SPIRIT, {color = mana_color})
		for p: MeshInstance3D in parts + ([cape] if cape else []): _solid[p] = p.material_override; p.material_override = m
		return
	for p: Variant in _solid: if is_instance_valid(p): (p as MeshInstance3D).material_override = _solid[p]
	_solid.clear()

func _cast_fx(dt: float) -> void:
	var hl := tilt.transform * pose.left.hand
	var hr := tilt.transform * pose.right.hand
	hand_glow[0].position = hl + Vector3(0, 0.06, 0.06)
	hand_glow[1].position = hr + Vector3(0, 0.06, 0.06)
	hand_fire[0].position = hand_glow[0].position
	hand_fire[1].position = hand_glow[1].position
	var act := mage.act
	var charging := act == Mage.Act.CHARGE
	var pil := act == Mage.Act.PILLAR and mage.act_time < Balance.PILLAR_CAST
	for i in 2:
		var want := 0.0
		var col := mana_color
		if charging: want = 0.0
		elif palm > 0.0: want = palm * i
		elif act == Mage.Act.FLAME: want = 1.6; col = Fx.FIRE
		elif pil: want = 0.6 + 1.6 * mage.act_time / Balance.PILLAR_CAST; col = Fx.FIRE
		elif act == Mage.Act.SPELL and mage.casting: col = mage.casting.hands()[0]; want = mage.casting.hands()[1]
		elif act == Mage.Act.GUST: want = 2.2; col = Fx.WIND
		elif act == Mage.Act.VORTEX: want = 0.8 + 2.0 * mage.act_time / Balance.VORTEX_CAST; col = Fx.WIND
		elif act == Mage.Act.WAVE: want = 1.0 + 2.4 * mage.act_time / Balance.WAVE_WINDUP; col = Fx.WIND
		elif act == Mage.Act.DRILL: want = 0.3 + 1.0 * mage.charge; col = Fx.WIND
		elif (act == Mage.Act.BLADE or act == Mage.Act.SWEEP or act == Mage.Act.RIFT) and (i == 0) == (_hand > 0.0): want = 3.0; col = Fx.WIND
		elif act == Mage.Act.BOLT and (i == 0) == (_hand > 0.0): want = 3.0
		elif _thrust[i] > 0.0: want = 2.4 * _thrust[i]
		elif mage.alive() and mage.control: want = 0.25 * mage.mana / mage.mana_max()
		if col == Fx.WIND: col = WindFx.hue(mage)
		var was: float = hand_glow_mat[i].get_shader_parameter("energy")
		hand_glow_mat[i].set_shader_parameter("energy", lerpf(was, want, _ease(26.0, dt)))
		hand_glow_mat[i].set_shader_parameter("color", col)
		hand_fire[i].emitting = pil or act == Mage.Act.FLAME
	# шар фаербола между ладонями
	orb.visible = charging and mage.act_time > 0.03
	orb_glow.visible = orb.visible
	orb_pull.emitting = charging and mage.charge < 0.999 and mage.act_time > 0.06
	orb_fire.emitting = charging and mage.charge > 0.12
	if charging:
		var c := mage.charge
		var full := c >= 0.999
		var r := lerpf(0.09, Balance.fireball_radius(1.0) * mage.size(Spells.School.FIRE) * 0.82, pow(c, 0.8)) * (1.0 + (0.06 * sin(_t * 34.0) if full else 0.02 * sin(_t * 21.0)))
		var mid := (hl + hr) * 0.5
		var at := Vector3(mid.x * 0.5, mid.y + 0.08, mid.z + 0.10 + r * 0.75)
		orb.position = at
		orb.scale = Vector3.ONE * r
		orb_mat.set_shader_parameter("power", c)
		orb_glow.position = at
		orb_glow.scale = Vector3.ONE * r * (7.5 if full else 6.0)
		orb_glow_mat.set_shader_parameter("energy", lerpf(0.5, 1.5, c) * (1.0 + (0.25 * sin(_t * 34.0) if full else 0.0)))
		orb_pull.position = at
		orb_fire.position = at
		orb_light.position = at + Vector3.UP * 0.2
		orb_light.light_energy = lerpf(0.8, 5.5, c) * (0.9 + 0.1 * sin(_t * 29.0))
		orb_light.omni_range = lerpf(3.0, 7.5, c)
		if full and not _ready_ping:
			_ready_ping = true
			var gp := orb.global_position
			Fx.glow(gp, Color(1.0, 0.8, 0.45), 2.8, 0.22, 3.0)
			Fx.ring(mage.global_position, 1.8, Fx.FIRE, 0.35, 2.4)
	elif act != Mage.Act.DRILL: orb_light.light_energy = lerpf(orb_light.light_energy, 0.0, _ease(18.0, dt))
	_drill_fx(act == Mage.Act.DRILL, (hl + hr) * 0.5)
	if mage.casting: mage.casting.frame(dt, to_global((hl + hr) * 0.5))
	# струя огнемёта
	flame.emitting = mage.flaming
	flame_sparks.emitting = mage.flaming
	if mage.flaming and absf(mage.flame_kept() - _long) > 0.03: _stretch_flame()
	_jet = move_toward(_jet, 1.0 if mage.flaming else 0.0, dt * 9.0)
	jet.visible = _jet > 0.01
	if jet.visible:
		var long := minf(4.2 * mage.size(Spells.School.FIRE), maxf(0.5, mage.flame_reach)) * _jet
		jet.basis = Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(0.6 + 0.4 * _jet, long, 0.6 + 0.4 * _jet))
		jet.position = Vector3(0, 0, long * 0.5)
		jet_mat.set_shader_parameter("life", 0.12 + 0.3 * (1.0 - _jet))
	flame_root.position = Vector3(0, (hl.y + hr.y) * 0.5 + 0.03, maxf(hl.z, hr.z) + 0.12)
	for i in 2:
		var l := flame_lights[i]
		var reach := maxf(0.6, mage.flame_reach - 0.8)
		l.position = Vector3(0, 0.25, minf([1.2, 4.0][i], reach))
		var want: float = ([3.0, 5.5][i] if mage.flaming else 0.0) * (0.85 + 0.15 * sin(_t * 31.0 + i) + 0.1 * sin(_t * 47.0))
		l.light_energy = lerpf(l.light_energy, want, _ease(16.0, dt))
	# фляга
	flask.visible = act == Mage.Act.DRINK and mage.act_time > 0.08
	if _left == "book" or _left == "blade": _off_hand.visible = not (act == Mage.Act.DRINK and _sip() > 0.0)
	if flask.visible:
		var s := _sip()
		flask.position = (hl if s > 0.0 else hr) + Vector3(-s * 0.05, 0.07, 0.03)
		flask.rotation = Vector3(-1.1 * smoothstep(0.2, 0.45, mage.act_time), 0, -s * 0.3)

## Из какой руки пить: в правой может быть оружие. 1 левая, -1 правая. Книгу на это время убирает.
func _sip() -> float: return 1.0 if _right != "" else -1.0

## Сверло между ладонями: воздух затягивает внутрь, и чем дольше крутишь, тем оно длиннее и туже.
func _drill_fx(on: bool, mid: Vector3) -> void:
	drill_pull.emitting = on and mage.charge < 0.999
	for d in drill: d.visible = on and mage.act_time > 0.03
	orb_light.light_color = Fx.wind_of(mage) if on else Color(1.0, 0.52, 0.2)
	if not on: return
	var c := mage.charge
	var full := c >= 0.999
	var at := Vector3(mid.x * 0.5, mid.y, mid.z - 0.10)
	for i in 2:
		var mt := drill[i].material_override as ShaderMaterial
		drill[i].transform = Transform3D(Basis(Vector3.UP, PI), at)
		mt.set_shader_parameter("far", lerpf([0.35, 0.60][i], [1.55, 1.35][i], c))
		mt.set_shader_parameter("wide", lerpf([0.16, 0.62][i], [0.24, 0.34][i], c) * (1.0 + (0.08 * sin(_t * 40.0) if full else 0.0)))
		mt.set_shader_parameter("turned", _wind * [0.42, -0.30][i])
		mt.set_shader_parameter("loose", (1.0 - c) * 0.3)
		mt.set_shader_parameter("energy", lerpf([1.3, 0.9][i], [3.0, 1.5][i], c))
	drill_pull.position = at + Vector3(0, 0, 0.5)
	orb_light.position = at + Vector3(0, 0.2, 0.5)
	orb_light.light_energy = lerpf(0.5, 4.5, c)
	orb_light.omni_range = lerpf(3.0, 6.5, c)
	if c >= Balance.DRILL_HEAVY_AT and not _sharp_ping:
		_sharp_ping = true
		Fx.glow(drill[0].global_position + mage.facing() * 0.7, Color(0.85, 1.0, 0.95), 1.3, 0.14, 2.2)
	if full and not _ready_ping:
		_ready_ping = true
		Fx.glow(drill[0].global_position + mage.facing() * 1.2, Color(0.85, 1.0, 0.95), 2.4, 0.22, 3.0)
		Fx.ring(mage.global_position, 1.8, Fx.wind_of(mage), 0.35, 2.4)

func _shield_fx(dt: float) -> void:
	_bubble_raise = move_toward(_bubble_raise, 1.0 if mage.shield else 0.0, dt * (5.5 if mage.shield else 8.0))
	if _shatter >= 0.0:
		_shatter += dt * 2.4
		if _shatter >= 1.0: _shatter = -1.0; _bubble_raise = 0.0
	bubble.visible = _shatter >= 0.0 or _bubble_raise > 0.01
	bubble_light.light_energy = lerpf(bubble_light.light_energy, (0.9 + _block * 1.6) if mage.shield else 0.0, _ease(14.0, dt))
	if not bubble.visible: return
	bubble.global_rotation = Vector3.ZERO
	bubble_mat.set_shader_parameter("raise", 1.0 if _shatter >= 0.0 else _bubble_raise)
	bubble_mat.set_shader_parameter("shatter", maxf(0.0, _shatter))
	bubble_mat.set_shader_parameter("strength", clampf(mage.mana / mage.mana_max(), 0.0, 1.0))
	var dirs := PackedVector3Array()
	var ages := PackedFloat32Array()
	for i in 4:
		if i < _hits.size():
			_hits[i].age += dt
			dirs.append(_hits[i].dir); ages.append(_hits[i].age)
		else: dirs.append(Vector3.UP); ages.append(9.0)
	bubble_mat.set_shader_parameter("hit_dir", dirs)
	bubble_mat.set_shader_parameter("hit_age", ages)

func _dash_fx(dt: float) -> void:
	if _ghosts <= 0 or DisplayServer.get_name() == "headless": return
	_ghost_in -= dt
	if _ghost_in > 0.0: return
	_ghost_in = 0.055 if not mage.ghostly() else 0.028
	_ghosts -= 1
	var gm := Fx.mat(Fx.SH_GHOST, {color = mana_color, seen = 0.8})
	var all := Node3D.new()
	Fx.world.add_child(all)
	for p in parts:
		if not p.visible: continue
		var g := MeshInstance3D.new()
		g.mesh = p.bake_mesh_from_current_skeleton_pose() if p.skin else p.mesh
		g.material_override = gm
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		all.add_child(g)
		g.global_transform = p.get_global_transform_interpolated()
	var tw := all.create_tween()
	tw.tween_method(func(v: float) -> void: gm.set_shader_parameter("seen", v), 0.8, 0.0, 0.26)
	tw.tween_callback(all.queue_free)
