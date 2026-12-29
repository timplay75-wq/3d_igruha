class_name ShamanCircle
extends Node3D
## Круг шамана на земле: идёт за ним, пока тот колдует, и показывает, кого достанет. Потом по кругу пробегает волна.

const RAGE := Color(1.0, 0.10, 0.05)

var who: Fighter
var radius := 7.0
var _mat: ShaderMaterial
var _t := 0.0
var _time := 1.0
var _went := false
var _gone := false

static func make(from: Fighter, r: float, c: Color, time: float) -> ShamanCircle:
	var z := ShamanCircle.new()
	z.who = from
	z.radius = r
	z._time = time
	z._mat = Fx.mat(FireFx.SH_RING, {radius = r, pull = 0.0, front = -1.0, color = c, hot = c.lerp(Color.WHITE, 0.45), energy = 1.5, teeth = 0.0, fade = 0.0})
	var disk := FireFx._node(FireFx._plane(), z._mat)
	disk.scale = Vector3(r + 0.4, 1.0, r + 0.4)
	disk.position.y = 0.05
	z.add_child(disk)
	Fx._add(z, Field.flat(from.global_position))
	return z

func _process(dt: float) -> void:
	if _gone or not is_instance_valid(who): return
	_t += dt
	if _went:
		_mat.set_shader_parameter("front", minf(radius, 0.4 + _t * radius / 0.35))
		_mat.set_shader_parameter("fade", clampf(1.3 - _t * 1.2, 0.0, 1.0))
		if _t > 1.1: queue_free()
		return
	global_position = Field.flat(who.global_position)
	_mat.set_shader_parameter("pull", minf(1.0, _t / _time) * 0.8)
	_mat.set_shader_parameter("fade", minf(1.0, _t / 0.2))

## Заклинание вышло.
func go() -> void: _went = true; _t = 0.0
## Каст сорвали.
func drop() -> void:
	_gone = true
	var tw := create_tween()
	tw.tween_method(func(v: float) -> void: _mat.set_shader_parameter("fade", v), 0.8, 0.0, 0.25)
	tw.tween_callback(queue_free)
