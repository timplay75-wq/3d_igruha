class_name Guide
extends Node3D
## Огонёк лекаря: летит чуть впереди героя вдоль тропы и показывает дорогу. В бою отлетает в сторону и почти гаснет, чтобы не мешать.

const COLOR := Color(1.0, 0.80, 0.42)
const LEADS := 3.4                    ## на столько метров впереди героя
const HIGH := 1.5
const ASIDE := 5.0                    ## так далеко отлетает в бою
const DIM := 0.14                     ## и так светит

var hero: Fighter
var on := false
var shy := false                      ## идёт бой
var foes_at := Vector3.ZERO           ## где враги: от них и отлетает
var line: Array[Vector2] = []         ## дорога, последняя точка это цель
var glow := 0.0
var _t := 0.0
var _parts: Array[ShaderMaterial] = []
var _lamp: OmniLight3D
var _tail: GPUParticles3D

func _ready() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	hide()
	if DisplayServer.get_name() == "headless": return
	for q: Array in [[0.95, 0.9, COLOR], [0.34, 3.2, Color(1.0, 0.95, 0.82)]]:
		var m := MeshInstance3D.new()
		m.mesh = Fx.quad(Vector2.ONE * float(q[0]))
		var mat := Fx.mat(Fx.SH_GLOW, {color = q[2], energy = q[1]})
		mat.set_meta("full", q[1])
		m.material_override = mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_parts.append(mat)
		add_child(m)
	_lamp = OmniLight3D.new()
	_lamp.light_color = COLOR
	_lamp.omni_range = 4.0
	_lamp.light_specular = 0.0
	add_child(_lamp)
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.08
	pm.gravity = Vector3(0, -0.5, 0)
	pm.initial_velocity_max = 0.25
	pm.spread = 180.0
	pm.scale_curve = Fx.curve([Vector2(0, 1), Vector2(1, 0)])
	_tail = Fx.particles(18, 0.9, Fx.quad(Vector2(0.07, 0.07)), Fx.spark_mat(COLOR, 1.6), pm)
	_tail.local_coords = false
	add_child(_tail)

## Появляется в точке from и дальше ведёт по line.
func lead(who: Fighter, way: Array[Vector2], from: Vector3) -> void:
	hero = who
	line = way
	on = true
	shy = false
	global_position = from
	show()

## Довёл или больше не нужен.
func rest() -> void: on = false

## Точка дороги на far метров дальше героя.
func ahead(p: Vector2, far: float) -> Vector2:
	var best := INF
	var at := 0
	var foot := p
	for i in line.size() - 1:
		var q := Geometry2D.get_closest_point_to_segment(p, line[i], line[i + 1])
		if q.distance_to(p) < best: best = q.distance_to(p); at = i; foot = q
	# герой далеко от тропы: сначала ведёт к ней
	far = maxf(0.0, far - best * 0.5)
	for i in range(at, line.size() - 1):
		var left := foot.distance_to(line[i + 1])
		if left >= far: return foot.move_toward(line[i + 1], far)
		far -= left
		foot = line[i + 1]
	return foot

func _process(dt: float) -> void:
	glow = move_toward(glow, 0.0 if not on else DIM if shy else 1.0, dt * 1.6)
	if not on and glow <= 0.0: hide(); return
	_t += dt
	var me := hero.global_position
	var to := BuiltArena.v3(ahead(BuiltArena.v2(me), LEADS))
	var off := to - me
	off.y = 0.0
	to = me + off.limit_length(LEADS)                                  # с экрана не улетает и вдали от тропы
	if shy:
		var away := me - foes_at
		away.y = 0.0
		away = away.normalized() if away.length() > 0.1 else Vector3.LEFT
		to = me + away * ASIDE + Vector3.UP * 0.9
	to += Vector3(0.18 * sin(_t * 1.3), HIGH + 0.16 * sin(_t * 2.1), 0.14 * cos(_t * 1.7))
	global_position = global_position.lerp(to, 1.0 - exp(-(2.6 if shy else 3.4) * dt))
	if _lamp == null: return
	var flick := glow * (1.0 + 0.08 * sin(_t * 9.0))
	for m in _parts: m.set_shader_parameter("energy", float(m.get_meta("full")) * flick)
	_lamp.light_energy = 0.9 * flick
	_tail.emitting = on and not shy
