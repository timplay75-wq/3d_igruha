class_name DummyLook
extends Node3D
## Как манекен выглядит: столб, мешок с соломой, перекладина, у второго щит. От удара качается.

const SH_BODY := preload("res://assets/shaders/mage.gdshader")

var who: Dummy
var mat: ShaderMaterial
var _sway := Vector2.ZERO             ## наклон в мировых осях
var _speed := Vector2.ZERO
var _flash := 0.0
var _color := Color.WHITE
var _burn := 0.0
var _body := Node3D.new()
var _shield: MeshInstance3D
var _aside := 0.0                     ## 1 щит отброшен
var _fire: GPUParticles3D

func _ready() -> void:
	who = get_parent() as Dummy
	mat = Fx.mat(SH_BODY, {lift = 1.0, rim = 0.12})
	add_child(_part(_stand()))
	add_child(_body)
	_body.position.y = 0.55
	_body.add_child(_part(_straw()))
	if who.buckler:
		_shield = _part(_board())
		_body.add_child(_shield)
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 25.0
	pm.initial_velocity_min = 0.4
	pm.initial_velocity_max = 1.4
	pm.gravity = Vector3(0, 2.4, 0)
	pm.scale_min = 0.35
	pm.scale_max = 0.85
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(0.24, 0.5, 0.2)
	_fire = Fx.particles(26, 0.5, Fx.quad(Vector2.ONE), Fx.fire_mat(1.5, 0.3), pm)
	_fire.position.y = 1.1
	_fire.emitting = false
	add_child(_fire)
	who.hurt.connect(_on_hurt)
	who.blocked.connect(func(h: Hit) -> void:
		if h.drips(): return
		FoeFx.guard(h.pos, who.facing())
		Sfx.play("guard", h.pos))
	who.opened.connect(func(h: Hit) -> void:
		FoeFx.guard_open(who.chest() + who.facing() * 0.45, h.push.normalized() if h.push.length() > 0.1 else -who.facing())
		Sfx.play("guard_open", who.chest()))

func _part(m: Mesh) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.mesh = m
	i.material_override = mat
	return i

static func _kit() -> MapKit:
	var k := MapKit.new()
	k.rng.seed = 5
	return k

static func _beam(k: MapKit, a: Vector3, b: Vector3, r: float, hex: String, sides := 7) -> void:
	k.drum(Transform3D(Basis(Quaternion(Vector3.UP, (b - a).normalized())), a), r, r * 0.92, a.distance_to(b), MapKit.tint(hex), sides)

## Крестовина и столб: они не качаются.
static func _stand() -> ArrayMesh:
	var k := _kit()
	for a: float in [0.4, 0.4 + PI * 0.5]: k.stone(Transform3D(Basis(Vector3.UP, a), Vector3(0, 0.08, 0)), Vector3(1.25, 0.15, 0.18), MapKit.tint("5b4430"), 0.02)
	for i in 4:
		var d := Vector3(cos(PI * 0.5 * i - 0.4), 0, sin(PI * 0.5 * i - 0.4))
		_beam(k, d * 0.46 + Vector3.UP * 0.12, Vector3.UP * 0.55, 0.05, "6b5139", 5)
	_beam(k, Vector3.ZERO, Vector3.UP * 0.62, 0.09, "4d3a2a")
	return k.mesh()

static func _straw() -> ArrayMesh:
	var k := _kit()
	_beam(k, Vector3.DOWN * 0.05, Vector3.UP * 0.4, 0.08, "4d3a2a")
	# туловище из мешковины, перетянуто верёвкой
	k.drum(Transform3D(Basis.IDENTITY, Vector3(0, 0.16, 0)), 0.24, 0.33, 0.30, MapKit.tint("a5855a"), 10)
	k.drum(Transform3D(Basis.IDENTITY, Vector3(0, 0.46, 0)), 0.33, 0.35, 0.30, MapKit.tint("b08f62"), 10)
	k.drum(Transform3D(Basis.IDENTITY, Vector3(0, 0.76, 0)), 0.35, 0.17, 0.17, MapKit.tint("a5855a"), 10)
	for y: float in [0.43, 0.74]: k.drum(Transform3D(Basis.IDENTITY, Vector3(0, y, 0)), 0.365, 0.365, 0.05, MapKit.tint("5f4a30"), 10)
	# нарисованная мишень на груди
	for q: Array in [[0.21, 0.345, "b8402f"], [0.14, 0.36, "e6dcc4"], [0.07, 0.375, "b8402f"]]: k.drum(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.58, q[1] - 0.04)), q[0], q[0], 0.045, MapKit.tint(q[2]), 14)
	_beam(k, Vector3(-0.72, 0.72, 0), Vector3(0.72, 0.72, 0), 0.055, "6b5139", 6)
	for s: float in [-1.0, 1.0]:
		k.drum(Transform3D(Basis(Vector3.BACK, s * PI * 0.5), Vector3(-s * 0.36, 0.72, 0)), 0.11, 0.085, 0.26, MapKit.tint("a5855a"), 8)
		for i in 7: _beam(k, Vector3(s * 0.62, 0.72, 0), Vector3(s * k.r(0.78, 0.88), 0.72 + k.r(-0.12, 0.10), k.r(-0.1, 0.1)), 0.013, "d9b765", 3)
	# голова: мешок, завязан на шее
	k.drum(Transform3D(Basis.IDENTITY, Vector3(0, 0.90, 0)), 0.10, 0.13, 0.08, MapKit.tint("5f4a30"), 8)
	k.rock(Vector3(0, 1.13, 0), 0.215, MapKit.tint("c3a273"), 1.08)
	for s: float in [-1.0, 1.0]: k.drum(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(s * 0.075, 1.17, 0.165)), 0.03, 0.03, 0.05, MapKit.tint("2c2118"), 6)
	for i in 22:
		var a := k.r(0, TAU)
		_beam(k, Vector3(sin(a) * 0.2, 0.2, cos(a) * 0.2), Vector3(sin(a) * 0.3, k.r(-0.06, 0.08), cos(a) * 0.3), 0.012, "d9b765", 3)
	return k.mesh()

## Круглый щит из досок, лицом вперёд.
static func _board() -> ArrayMesh:
	var k := _kit()
	var face := Basis(Vector3.RIGHT, PI * 0.5)
	k.drum(Transform3D(face, Vector3(0, 0, -0.02)), 0.47, 0.47, 0.05, MapKit.tint("4a4c52"), 20)
	for i in 5:
		var x := -0.34 + 0.17 * i
		k.stone(Transform3D(Basis.IDENTITY, Vector3(x, 0, 0.045)), Vector3(0.16, 2.0 * sqrt(0.43 * 0.43 - x * x), 0.04), MapKit.tint(["7a5a3a", "6b4d31", "835f3b"][i % 3]), 0.01)
	k.drum(Transform3D(face, Vector3(0, 0, 0.05)), 0.13, 0.08, 0.10, MapKit.tint("8b8f98"), 12)
	for i in 8: k.rock(Vector3(sin(TAU * i / 8.0) * 0.445, cos(TAU * i / 8.0) * 0.445, 0.04), 0.03, MapKit.tint("8b8f98"))
	return k.mesh()

func _on_hurt(h: Hit, dealt: float) -> void:
	var way := h.push if h.push.length() > 0.3 else (who.global_position - h.pos)
	var force := (0.25 if h.drips() else clampf(1.2 + dealt * 0.09, 1.2, 5.0)) * (0.4 if h.held else 1.0)
	_speed += Vector2(way.x, way.z).normalized() * force
	_color = Color(1.0, 0.5, 0.2) if h.burns or h.kind == Hit.Kind.BURN or h.kind == Hit.Kind.FLAME else Fx.ICE if h.kind == Hit.Kind.ICE else Color(1.0, 0.9, 0.8)
	_flash = maxf(_flash, 0.2 if h.drips() or h.held else clampf(0.35 + dealt / 40.0, 0.4, 0.9))
	if h.drips() or h.held: return
	Sfx.play("punch", who.chest(), -8.0, 0.8)
	Fx.dust(who.chest(), way.normalized(), 4, 2.0, 0.4, 0.4)

func _process(dt: float) -> void:
	rotation.y = who.yaw
	dt = minf(dt, 0.05)
	# пружина: качнулся и вернулся. Замёрзший не качается
	if not who.frozen():
		_speed += (-_sway * 90.0 - _speed * 5.0) * dt
		_sway = (_sway + _speed * dt).limit_length(0.55)
	var tilt := Vector3(_sway.x, 0, _sway.y).rotated(Vector3.UP, -who.yaw)
	_body.basis = Basis(Vector3(tilt.z, 0, -tilt.x).normalized(), tilt.length()) if tilt.length() > 0.002 else Basis()
	_flash = maxf(0.0, _flash - dt * 6.0)
	_burn = move_toward(_burn, 1.0 if who.burn_left > 0.0 else 0.0, dt * 5.0)
	_fire.emitting = who.burn_left > 0.0
	mat.set_shader_parameter("burn", _burn)
	var cold := 0.55 if who.frozen() else who.chill * 0.3
	mat.set_shader_parameter("flash", Color(_color, _flash * 0.8) if _flash > cold else Color(Fx.ICE, cold))
	if _shield == null: return
	_aside = move_toward(_aside, 1.0 if who.flung() else 0.0, dt * (7.0 if who.flung() else 3.0))
	_shield.transform = Transform3D(Basis(Vector3.UP, _aside * 1.5), Vector3(0.0, 0.62, 0.46).lerp(Vector3(0.75, 0.70, 0.05), _aside))
