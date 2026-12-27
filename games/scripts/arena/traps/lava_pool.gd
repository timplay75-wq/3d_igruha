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
	# точки по всей лаве: из них летят искры и по ним же расставлен свет
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var dots := PackedVector2Array()
	while dots.size() < 160:
		var p := box.position + box.size * Vector2(rng.randf(), rng.randf())
		if Geometry2D.is_point_in_polygon(p, shape): dots.append(p)
	var area := 0.0
	for i in shape.size(): area += shape[i].cross(shape[(i + 1) % shape.size()]) * 0.5
	for at in _spread(dots, clampi(roundi(absf(area) / 8.0), 1, 6)):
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
	var mid := box.get_center()
	var from := Image.create_empty(dots.size(), 1, false, Image.FORMAT_RGBF)
	for i in dots.size(): from.set_pixel(i, 0, Color(dots[i].x - mid.x, 0.0, dots[i].y - mid.y))
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_POINTS
	pm.emission_point_texture = ImageTexture.create_from_image(from)
	pm.emission_point_count = dots.size()
	var p := Fx.particles(clampi(int(absf(area) * 1.2), 8, 60), 1.6, Fx.quad(Vector2(0.05, 0.16)), Fx.spark_mat(Fx.FIRE, 4.0), pm)
	p.visibility_aabb = AABB(Vector3(-box.size.x, -1, -box.size.y), Vector3(box.size.x * 2.0, 6, box.size.y * 2.0))
	p.position = Vector3(mid.x, -0.05, mid.y)
	p.preprocess = 1.5
	add_child(p)

## n мест поровну вдоль лавы: берём самые далёкие друг от друга точки и сдвигаем каждую к середине своего куска.
static func _spread(dots: PackedVector2Array, n: int) -> PackedVector2Array:
	var at := PackedVector2Array([dots[0]])
	while at.size() < n:
		var best := dots[0]
		var far := 0.0
		for p in dots:
			var d := INF
			for q in at: d = minf(d, p.distance_to(q))
			if d > far: far = d; best = p
		at.append(best)
	for step in 6:
		var sum := PackedVector2Array(); sum.resize(n)
		var many := PackedInt32Array(); many.resize(n)
		for p in dots:
			var k := 0
			for i in n: if p.distance_to(at[i]) < p.distance_to(at[k]): k = i
			sum[k] += p; many[k] += 1
		for i in n: if many[i] > 0: at[i] = sum[i] / many[i]
	# середина изогнутого куска бывает вне лавы: берём ближайшую её точку
	for i in n:
		var near := dots[0]
		for p in dots: if p.distance_to(at[i]) < near.distance_to(at[i]): near = p
		at[i] = near
	return at
