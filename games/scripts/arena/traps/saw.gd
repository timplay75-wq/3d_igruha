class_name Saw
extends Trap
## Пила в пазу: ездит туда и обратно, режет всех, кто на пути, и отбрасывает.

const DAMAGE := 24.0
const PUSH := 9.0
const AGAIN := 0.8                    ## одного и того же не чаще

var a := Vector3.ZERO
var b := Vector3.RIGHT
var speed := 4.0
var radius := 0.75
var _t := 0.0
var _cut := {}
var _disc: Node3D
var _hum: AudioStreamPlayer3D

func _ready() -> void: if _seen(): _paint()
func restart() -> void: _t = 0.0; _cut.clear()

func at(t: float) -> Vector3:
	var long := a.distance_to(b)
	return a.lerp(b, pingpong(t * speed, long) / long)

func _physics_process(dt: float) -> void:
	_t += dt
	var p := at(_t)
	if _disc:
		_disc.position = p + Vector3.UP * radius * 0.18
		_disc.get_child(0).rotate_object_local(Vector3.UP, dt * 16.0)
	for m in _living():
		var to := m.global_position - p
		to.y = 0
		if to.length() > radius + Balance.BODY_RADIUS * 0.7 or _t - _cut.get(m, -9.0) < AGAIN: continue
		_cut[m] = _t
		var h := Hit.make(Hit.Kind.TRAP, DAMAGE, null, m.chest())
		var side := (b - a).normalized().cross(Vector3.UP)
		h.push = (side * (1.0 if side.dot(to) >= 0.0 else -1.0) + to.normalized() * 0.4).normalized() * PUSH
		h.stagger = 0.3
		m.take_hit(h)
		if _seen(): Sfx.play("blade_hit", p, 0.0, 0.8); Fx.sparks(m.chest(), h.push.normalized(), Color(1.0, 0.75, 0.4), 16)

func danger(me: Vector3, vel: Vector3) -> float:
	var near := Geometry3D.get_closest_point_to_segment(me, a, b)
	if near.distance_to(me) > radius + 3.0: return 0.0
	var r := radius + 0.75
	var worst := 0.0
	for k: float in [0.1, 0.3, 0.55, 0.85]:
		var d := at(_t + k).distance_to(Vector3(me.x, 0, me.z) + vel * k)
		if d < r: worst = maxf(worst, (6.5 - 4.0 * k) * (1.3 - d / r))
	return worst

func dear(p: Vector3) -> float: return 1.5 if Geometry3D.get_closest_point_to_segment(p, a, b).distance_to(p) < radius else 1.0

func _paint() -> void:
	var way := b - a
	var turn := Basis(Vector3.UP, atan2(way.x, way.z))
	# паз, по которому она ездит: виден заранее
	var slot := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.20, 0.03, way.length() + 0.5)
	slot.mesh = bm
	slot.transform = Transform3D(turn, (a + b) * 0.5 + Vector3.UP * 0.012)
	slot.material_override = Spikes._metal(Color(0.015, 0.015, 0.018), 1.0)
	add_child(slot)
	for s: float in [-1.0, 1.0]:
		var rail := slot.duplicate() as MeshInstance3D
		var rm := bm.duplicate() as BoxMesh
		rm.size.x = 0.09; rm.size.y = 0.07
		rail.mesh = rm
		rail.position += turn.x * 0.15 * s
		rail.material_override = Spikes._metal(Color(0.30, 0.28, 0.27), 0.5)
		add_child(rail)
	_disc = Node3D.new()
	add_child(_disc)
	var hub := Node3D.new()
	hub.basis = turn * Basis(Vector3.BACK, PI * 0.5)
	_disc.add_child(hub)
	var blade := MeshInstance3D.new()
	blade.mesh = _teeth_mesh()
	blade.material_override = Spikes._metal(Color(0.72, 0.74, 0.80), 0.28)
	hub.add_child(blade)
	var cap := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius * 0.24; cm.bottom_radius = radius * 0.24; cm.height = 0.18; cm.radial_segments = 8
	cap.mesh = cm
	cap.material_override = Spikes._metal(Color(0.35, 0.16, 0.10), 0.6)
	hub.add_child(cap)
	_hum = Sfx.loop("drill_loop", _disc, -16.0)
	_disc.position = a

## Зубчатый диск, ось вдоль Y, утоплен в пол наполовину за счёт места, где стоит.
func _teeth_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 14
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var p0 := Vector3(cos(a0), 0, sin(a0)) * radius * 0.82
		var p1 := Vector3(cos(a1), 0, sin(a1)) * radius * 0.82
		var tip := Vector3(cos(a1 + 0.05), 0, sin(a1 + 0.05)) * radius * 1.12
		for s: float in [1.0, -1.0]:
			var up := Vector3.UP * 0.045 * s
			for tri: Array in [[Vector3.ZERO, p0, p1], [p0, tip, p1]]:
				st.set_normal(Vector3.UP * s)
				var pts: Array = tri if s > 0.0 else [tri[0], tri[2], tri[1]]
				for q: Vector3 in pts: st.add_vertex(q + (up if q != tip else Vector3.ZERO))
	return st.commit()
