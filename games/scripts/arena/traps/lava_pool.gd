class_name LavaPool
extends Trap
## Лава: кто в неё зашёл или кого туда сдуло, горит и быстро теряет здоровье. Обходить её врагам помогает сама арена.

const DPS := 26.0
const SLOW := 0.35                    ## тело вязнет, выбраться труднее

var shape := PackedVector2Array()
var _tick := 0.0

func _ready() -> void: if _seen(): _paint()

func holds(p: Vector3) -> bool: return Geometry2D.is_point_in_polygon(Vector2(p.x, p.z), shape)

func _physics_process(dt: float) -> void:
	_tick -= dt
	if _tick > 0.0: return
	_tick += 0.25
	for m in _living():
		if not holds(m.global_position): continue
		var h := Hit.make(Hit.Kind.FLAME, DPS * 0.25, null, m.chest())
		h.breaks_cast = false
		h.burns = true
		h.ground = true
		m.take_hit(h)
		m.slow_left = maxf(m.slow_left, SLOW)

func _paint() -> void:
	var tris := Geometry2D.triangulate_polygon(shape)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	for i in tris: st.add_vertex(Vector3(shape[i].x, -0.14, shape[i].y))
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	m.material_override = Fx.mat(preload("res://assets/shaders/lava.gdshader"))
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	var box := Rect2(shape[0], Vector2.ZERO)
	for p in shape: box = box.expand(p)
	# свет снизу: по лампе на каждые метров пять, но не больше шести
	var nx := clampi(roundi(box.size.x / 5.0), 1, 4)
	var ny := clampi(roundi(box.size.y / 5.0), 1, 4)
	var left := 6
	for x in nx:
		for y in ny:
			var at := box.position + box.size * Vector2((x + 0.5) / nx, (y + 0.5) / ny)
			if left == 0 or not Geometry2D.is_point_in_polygon(at, shape): continue
			left -= 1
			var l := OmniLight3D.new()
			l.light_color = Color(1.0, 0.38, 0.1)
			l.light_energy = 2.2
			l.omni_range = 6.0
			l.position = Vector3(at.x, 0.7, at.y)
			add_child(l)
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 20.0
	pm.initial_velocity_min = 0.6
	pm.initial_velocity_max = 2.4
	pm.gravity = Vector3(0, 0.3, 0)
	pm.scale_min = 0.4
	pm.scale_max = 1.0
	pm.particle_flag_align_y = true
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(box.size.x * 0.46, 0.02, box.size.y * 0.46)
	var p := Fx.particles(clampi(int(box.get_area() * 0.6), 8, 60), 1.6, Fx.quad(Vector2(0.05, 0.16)), Fx.spark_mat(Fx.FIRE, 4.0), pm)
	p.visibility_aabb = AABB(Vector3(-box.size.x, -1, -box.size.y), Vector3(box.size.x * 2.0, 6, box.size.y * 2.0))
	p.position = Vector3(box.get_center().x, -0.05, box.get_center().y)
	p.preprocess = 1.5
	add_child(p)
