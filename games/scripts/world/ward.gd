class_name Ward
extends Node3D
## Купол амулета: лекарь сидит под ним, гоблины колотят снаружи. Не пускает никого, снаряды об него гаснут.

const COLOR := Color(1.0, 0.72, 0.28)
const R := 1.05

var up := false
var _raise := 0.0
var _mat: ShaderMaterial
var _hits: Array[Dictionary] = []
var _light: OmniLight3D
var _body: StaticBody3D

func _ready() -> void:
	if DisplayServer.get_name() == "headless": return
	_mat = Fx.mat(preload("res://assets/shaders/shield.gdshader"), {color = COLOR, raise = 0.0, strength = 0.55})
	var m := MeshInstance3D.new()
	m.mesh = HexDome.get_mesh()
	m.material_override = _mat
	m.scale = Vector3(R, 1.25, R)
	m.position.y = 0.92
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	_light = OmniLight3D.new()
	_light.light_color = COLOR
	_light.omni_range = 4.5
	_light.position.y = 1.0
	add_child(_light)

func raise(on: bool) -> void:
	if on == up: return
	up = on
	var map := get_parent() as BuiltArena
	if not on:
		_body.queue_free()
		_body = null
		map.free_way("ward")
		return
	_raise = 1.0
	_body = StaticBody3D.new()
	_body.collision_layer = map._body.collision_layer
	_body.collision_mask = 0
	var c := CollisionShape3D.new()
	var s := CylinderShape3D.new()
	s.radius = R; s.height = 3.0
	c.shape = s
	c.position.y = 1.5
	_body.add_child(c)
	add_child(_body)
	map.block_way("ward", global_position - Vector3(0.05, 0, 0), global_position + Vector3(0.05, 0, 0), R * 2.0)

## По куполу ударили из точки from.
func hit(from: Vector3) -> void:
	var d := (from + Vector3.UP * 0.3 - global_position - Vector3.UP * 0.92).normalized()
	_hits.push_front({dir = d, age = 0.0})
	if _hits.size() > 4: _hits.pop_back()
	var at := global_position + Vector3.UP * 0.92 + d * R
	Fx.sparks(at, d, COLOR, 10, 5.0, 60.0)
	Fx.glow(at, COLOR, 0.9, 0.14, 2.2)

func _process(dt: float) -> void:
	if _mat == null: return
	_raise = move_toward(_raise, 1.0 if up else 0.0, dt / 1.4)
	for q in _hits: q.age += dt
	var dirs := PackedVector3Array()
	var ages := PackedFloat32Array()
	for i in 4:
		dirs.append(_hits[i].dir if i < _hits.size() else Vector3.UP)
		ages.append(_hits[i].age if i < _hits.size() else 9.0)
	_mat.set_shader_parameter("hit_dir", dirs)
	_mat.set_shader_parameter("hit_age", ages)
	_mat.set_shader_parameter("raise", _raise)
	_light.light_energy = _raise * (0.7 + 1.6 * exp(-ages[0] * 7.0))
