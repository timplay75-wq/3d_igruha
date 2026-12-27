class_name Geyser
extends Trap
## Огненный гейзер: из трещин по очереди бьёт такой же столб огня, как у магов. Поэтому с ветром он ведёт себя так же,
## а враги уходят с метки сами: столбы они и так видят.

var points: Array[Vector3] = []
var every := 5.0
var first := 3.0
var _t := 0.0
var _i := 0

func _ready() -> void:
	restart()
	if not _seen(): return
	for p in points: _vent(p)

func restart() -> void: _t = first; _i = 0

func _physics_process(dt: float) -> void:
	_t -= dt
	if _t > 0.0: return
	_t += every
	var z := FirePillar.wild(Fx.world if Fx.world else get_parent(), points[_i % points.size()])
	_i += 1
	if not _seen(): return
	Fx.pillar(z)
	Sfx.play("pillar_warn", z.global_position)
	z.erupted.connect(func() -> void: Sfx.play("pillar_burst", z.global_position))

func dear(p: Vector3) -> float: return 1.3 if points.any(func(q: Vector3) -> bool: return q.distance_to(p) < Balance.PILLAR_RADIUS) else 1.0

## Трещина с тлеющей серединой: понятно, где ударит.
func _vent(at: Vector3) -> void:
	for i in 7:
		var a := TAU * i / 7.0 + randf_range(-0.2, 0.2)
		var r := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(randf_range(0.30, 0.5), randf_range(0.10, 0.22), randf_range(0.22, 0.34))
		r.mesh = b
		r.position = at + Vector3(sin(a), 0, cos(a)) * 0.55 + Vector3.UP * 0.03
		r.rotation = Vector3(randf_range(-0.2, 0.2), a, randf_range(-0.2, 0.2))
		r.material_override = Spikes._metal(Color(0.09, 0.075, 0.07), 1.0)
		add_child(r)
	var glow := MeshInstance3D.new()
	var d := CylinderMesh.new()
	d.top_radius = 0.42; d.bottom_radius = 0.42; d.height = 0.02; d.radial_segments = 9
	glow.mesh = d
	glow.position = at + Vector3.UP * 0.015
	glow.material_override = Fx.mat(preload("res://assets/shaders/lava.gdshader"))
	add_child(glow)
