class_name ModeLook
extends Node3D
## Вид режима на маге. Огненный: кант мантии и ладони горят, вверх идут угольки, под ногами тлеют трещины.
## Ледяной: кант бело-голубой, с рук стекает холод, вокруг снежинки, под ногами проступает иней.
## Держится только на том, что уже есть в MageVisual. Чего там не окажется, то молча пропускает.

const SH_FLOOR := preload("res://assets/shaders/mode_floor.gdshader")
const SH_FLAKE := preload("res://assets/shaders/flake.gdshader")
const REACH := 1.25                   ## на столько метров от мага видно узор на земле

## Параметр чужого материала, который режим перекрашивает. Помнит, каким тот был, и возвращает.
class Dye:
	var m: ShaderMaterial
	var what := ""
	var home: Variant
	var mine: Variant
	func _init(m_: ShaderMaterial, what_: String) -> void: m = m_; what = what_
	func paint(to: Variant, k: float) -> void:
		if m == null or k <= 0.0 and mine == null: return
		var now: Variant = m.get_shader_parameter(what)
		if now == null: now = RenderingServer.shader_get_parameter_default(m.shader.get_rid(), what)
		if now == null: return
		if mine == null or now != mine: home = now                    # мага переодели, пока режим горел
		mine = null if k <= 0.0 else _between(home, to, k)
		m.set_shader_parameter(what, home if mine == null else mine)
	func _between(a: Variant, b: Variant, k: float) -> Variant:
		if a is Color and b is Vector3: b = Color(b.x, b.y, b.z)
		if a is Vector3 and b is Color: b = Vector3(b.r, b.g, b.b)
		return lerp(a, b, k)

var look: MageVisual
var mage: Mage
var _shown := Mage.Mode.NONE          ## какой режим сейчас на экране: гаснет чуть позже настоящего
var _k := 0.0
var _t := 0.0
var _deep := 0.0                      ## насколько виден двойной лёд
var _dyes := {}                       ## параметр: Dye
var _edge := Vector3.ONE              ## цвет каймы в самой модели
var _floor: MeshInstance3D
var _floor_mat: ShaderMaterial
var _light: OmniLight3D
var _palms: Array[MeshInstance3D] = []
var _palm_mat: ShaderMaterial
var _fire: Array[GPUParticles3D] = [] ## две ладони, потом угольки
var _ice: Array[GPUParticles3D] = []  ## две ладони, потом снег и холод у земли

func _ready() -> void:
	look = get_parent() as MageVisual
	mage = look.mage if look else null
	if mage == null: set_process(false); return
	_edge = _edge_of(look.body)
	for q: String in ["trim_tint", "windy_trim", "rim_color", "rim"]: _dyes[q] = Dye.new(look.mat, q)
	if look.cape: _dyes.hem = Dye.new(look.cape.mat, "trim")
	_build()
	mage.mode_changed.connect(_turn)

## Цвет светящейся каймы лежит в вершинах модели (альфа меньше половины). Модель сменят, и кайма всё равно выйдет нужного цвета.
static func _edge_of(b: MeshInstance3D) -> Vector3:
	if b == null or b.mesh == null: return Vector3.ONE
	var sum := Vector3.ZERO
	var n := 0
	for s in b.mesh.get_surface_count():
		var all: Variant = b.mesh.surface_get_arrays(s)[Mesh.ARRAY_COLOR]
		if all == null: continue
		for c: Color in all: if c.a < 0.5: sum += Vector3(pow(c.r, 2.2), pow(c.g, 2.2), pow(c.b, 2.2)); n += 1
	return (sum / n).max(Vector3.ONE * 0.01) if n > 0 else Vector3.ONE

## У огня цвет один на всех, а лёд врага с сиреневым отливом.
func _color(m: Mage.Mode) -> Color: return Fx.FIRE if m == Mage.Mode.FIRE else IceFx.of(mage)

func _build() -> void:
	_floor_mat = Fx.mat(SH_FLOOR, {k = 0.0})
	_floor = MeshInstance3D.new()
	_floor.mesh = Fx.shared("plane2", func() -> PlaneMesh: var q := PlaneMesh.new(); q.size = Vector2(2, 2); return q) as PlaneMesh
	_floor.material_override = _floor_mat
	_floor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_floor.scale = Vector3(REACH, 1.0, REACH)
	_floor.position.y = 0.035
	_floor.visible = false
	add_child(_floor)
	_light = OmniLight3D.new()
	_light.light_energy = 0.0
	_light.omni_range = 3.4
	_light.position.y = 0.55
	add_child(_light)
	_palm_mat = Fx.mat(Fx.SH_GLOW, {energy = 0.0})
	for i in 2:
		var g := MeshInstance3D.new()
		g.mesh = Fx.quad(Vector2.ONE)
		g.material_override = _palm_mat
		g.scale = Vector3.ONE * 0.58
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_palms.append(_held(g) as MeshInstance3D)
	for i in 2: _fire.append(_held(Fx.particles(14, 0.36, Fx.quad(Vector2.ONE), Fx.fire_mat(1.5, 0.1), look._small_fire(0.04, 0.16, 0.36))) as GPUParticles3D)
	var up := ParticleProcessMaterial.new()
	up.direction = Vector3.UP
	up.spread = 14.0
	up.initial_velocity_min = 0.7
	up.initial_velocity_max = 2.0
	up.gravity = Vector3(0, 0.6, 0)
	up.scale_min = 0.6
	up.scale_max = 1.25
	up.particle_flag_align_y = true
	_around(up, 0.62, 0.30, 0.1)
	_fire.append(_apart(Fx.particles(20, 1.15, Fx.quad(Vector2(0.05, 0.34)), Fx.spark_mat(Fx.FIRE), up), 0.15))
	var c := _color(Mage.Mode.ICE)
	for i in 2:
		var pour := look._small_fire(0.05, 0.22, 0.46)
		pour.gravity = Vector3(0, -2.2, 0)
		pour.initial_velocity_max = 0.6
		_ice.append(_held(Fx.particles(10, 0.55, Fx.quad(Vector2.ONE), IceFx.mist_mat(c, 0.34), pour)) as GPUParticles3D)
	var snow := ParticleProcessMaterial.new()
	snow.direction = Vector3(0, -1, 0)
	snow.spread = 70.0
	snow.initial_velocity_min = 0.25
	snow.initial_velocity_max = 0.75
	snow.gravity = Vector3(0, -0.25, 0)
	snow.scale_min = 0.05
	snow.scale_max = 0.14
	_around(snow, 0.95, 0.45, 1.5)
	var flake := Fx.shared("flake" + c.to_html(), func() -> ShaderMaterial: return Fx.mat(SH_FLAKE, {color = c.lerp(Color.WHITE, 0.55), energy = 2.0})) as ShaderMaterial
	_ice.append(_apart(Fx.particles(54, 1.5, Fx.quad(Vector2.ONE), flake, snow), 1.35))
	var creep := ParticleProcessMaterial.new()
	creep.direction = Vector3.RIGHT
	creep.spread = 180.0
	creep.flatness = 0.95
	creep.initial_velocity_min = 0.2
	creep.initial_velocity_max = 0.6
	creep.gravity = Vector3.ZERO
	creep.angle_min = -180.0
	creep.angle_max = 180.0
	creep.scale_min = 0.5
	creep.scale_max = 0.95
	_around(creep, 0.6, 0.2, 0.05)
	_ice.append(_apart(Fx.particles(9, 1.1, Fx.quad(Vector2.ONE), IceFx.mist_mat(c, 0.22), creep), 0.14))
	for p: GPUParticles3D in _fire + _ice: p.emitting = false

func _around(pm: ParticleProcessMaterial, r: float, inner: float, high: float) -> void:
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_axis = Vector3.UP
	pm.emission_ring_radius = r
	pm.emission_ring_inner_radius = inner
	pm.emission_ring_height = high

## Висит на ладони.
func _held(n: Node3D) -> Node3D:
	n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(n)
	return n

func _apart(p: GPUParticles3D, y: float) -> GPUParticles3D:
	p.position.y = y
	add_child(p)
	return p

## Режим сменился: вспышка в цвет стихии, а погас, лёгкий выдох.
func _turn(m: Mage.Mode) -> void:
	var was := _shown
	if m != Mage.Mode.NONE: _shown = m; _k = 0.0
	if not mage.alive() or not mage.control or Fx.world == null: return
	var at := mage.global_position
	var c := _color(m if m != Mage.Mode.NONE else was)
	match m:
		Mage.Mode.FIRE:
			Fx.fire_burst(at + Vector3.UP * 0.35, 0.6, 16, 3.4, 0.5, 5.5)
			Fx.sparks(at + Vector3.UP * 0.2, Vector3.UP, c, 28, 7.0, 38.0, 1.3, 0.7, -2.0)
		Mage.Mode.ICE:
			IceFx.mist(at + Vector3.UP * 0.4, 0.85, 12, 0.9, c, 0.26)
			IceFx.shards(at + Vector3.UP * 0.3, Vector3.UP, c, 12, 4.6, 55.0, 0.24, 0.65)
		Mage.Mode.NONE:
			if was == Mage.Mode.FIRE: Fx.sparks(at + Vector3.UP * 0.6, Vector3.UP, c, 12, 3.0, 80.0, 0.9, 0.6, 3.0)
			elif was == Mage.Mode.ICE: IceFx.mist(at + Vector3.UP * 0.4, 0.6, 6, 0.7, c, 0.2)
			return
	Fx.ring(at, 2.1, c, 0.42, 2.8)
	Fx.glow(at + Vector3.UP, c, 3.2, 0.24, 1.6)
	Fx.light(at + Vector3.UP, c, 5.0, 5.0, 0.4)

func _process(dt: float) -> void:
	_t += dt
	_k = move_toward(_k, 1.0 if mage.mode != Mage.Mode.NONE and mage.alive() else 0.0, dt * 4.0)
	_show(_k)

func _show(k: float) -> void:
	var hot := _shown == Mage.Mode.FIRE
	var on := k > 0.0
	for i in _fire.size(): _fire[i].emitting = hot and k > 0.3
	for i in _ice.size(): _ice[i].emitting = not hot and _shown != Mage.Mode.NONE and k > 0.3
	_floor.visible = on
	var c := _color(_shown)
	_light.light_color = Color(1.0, 0.5, 0.2) if hot else c
	_light.light_energy = k * (1.5 + 0.25 * sin(_t * 19.0) + 0.15 * sin(_t * 31.0) if hot else 1.2)
	_palm_mat.set_shader_parameter("color", c)
	_palm_mat.set_shader_parameter("energy", k * (1.1 if hot else 1.0))
	for i in 2:
		_palms[i].visible = on
		if look.hand_glow.size() <= i: continue
		for q: Node3D in [_palms[i], _fire[i], _ice[i]]: q.position = look.hand_glow[i].position
	# двойной лёд: узор на земле шире и ярче, снега больше
	_deep = move_toward(_deep, 1.0 if mage.deep() else 0.0, 0.06)
	_floor.scale = Vector3(REACH, 1.0, REACH) * lerpf(1.0, 1.5, _deep)
	if _ice.size() > 2: _ice[2].amount_ratio = lerpf(0.55, 1.0, _deep)
	if on:
		_floor_mat.set_shader_parameter("k", k)
		_floor_mat.set_shader_parameter("cold", 0.0 if hot else 1.0)
		_floor_mat.set_shader_parameter("color", c)
		_floor_mat.set_shader_parameter("energy", 1.25 if hot else lerpf(0.85, 1.7, _deep))
	# кайма: сколько бы ни было цвета в модели, выходит нужный
	var glow := Vector3(1.25, 0.40, 0.05) if hot else Vector3(c.r * 0.85, c.g * 1.05, c.b * 1.10)
	_paint("trim_tint", glow / _edge, k)
	_paint("windy_trim", 0.0, k)
	_paint("rim_color", Color(1.0, 0.45, 0.12) if hot else c.lerp(Color.WHITE, 0.35), k)
	_paint("rim", 1.1 if hot else 1.0, k)
	_paint("hem", Color(1.0, 0.52, 0.14) if hot else c.lerp(Color.WHITE, 0.3), k)

func _paint(what: String, to: Variant, k: float) -> void: if _dyes.has(what): (_dyes[what] as Dye).paint(to, k)

## Показать оба вида разом на несколько кадров: видеокарта соберёт шейдеры заранее.
func warm() -> void:
	_bare(true)
	for i in 10: await get_tree().process_frame
	_bare(false)

func _bare(on: bool) -> void:
	set_process(not on)
	_floor.visible = on
	_floor_mat.set_shader_parameter("k", 1.0 if on else 0.0)
	for g in _palms: g.visible = on
	for p: GPUParticles3D in _fire + _ice:
		if not on: p.restart()              # летящие угольки и снежинки стереть: иначе их видно на заставке
		p.emitting = on
