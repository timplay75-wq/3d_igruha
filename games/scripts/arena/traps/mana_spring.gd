class_name ManaSpring
extends Trap
## Источник маны: стоишь в круге, и мана копится быстрее. Работает и для вражеского мага, так что за него стоит драться.

const MORE := 12.5                    ## прибавка в секунду: ровно вдвое быстрее обычного

var radius := 1.8
var _glow: ShaderMaterial
var _light: OmniLight3D
var _full := 0.0

func _ready() -> void: if _seen(): _paint()

func _physics_process(dt: float) -> void:
	var busy := false
	for m in _living():
		var g := m as Mage
		if g == null or Vector2(g.global_position.x - global_position.x, g.global_position.z - global_position.z).length() > radius: continue
		if g.mana < Balance.MANA: g.mana = minf(Balance.MANA, g.mana + MORE * dt); busy = true
	_full = move_toward(_full, 1.0 if busy else 0.0, dt * 3.0)
	if _light: _light.light_energy = 1.6 + 2.6 * _full; _glow.set_shader_parameter("power", 0.5 + 0.9 * _full)

func _paint() -> void:
	var m := MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = Vector2.ONE * radius * 2.0
	m.mesh = q
	m.position.y = 0.045
	_glow = Fx.mat(preload("res://assets/shaders/spring.gdshader"), {power = 0.5})
	m.material_override = _glow
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	_light = OmniLight3D.new()
	_light.light_color = Color(0.3, 0.65, 1.0)
	_light.light_energy = 1.6
	_light.omni_range = radius * 2.6
	_light.position.y = 0.8
	add_child(_light)
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 4.0
	pm.initial_velocity_min = 0.4
	pm.initial_velocity_max = 1.3
	pm.gravity = Vector3.ZERO
	pm.scale_min = 0.5
	pm.particle_flag_align_y = true
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_axis = Vector3.UP
	pm.emission_ring_radius = radius * 0.9
	pm.emission_ring_inner_radius = 0.1
	pm.emission_ring_height = 0.0
	var p := Fx.particles(26, 1.5, Fx.quad(Vector2(0.05, 0.2)), Fx.spark_mat(Fx.MANA_HERO, 4.0), pm)
	p.preprocess = 1.5
	add_child(p)
