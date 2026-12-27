class_name Spikes
extends Trap
## Плита с шипами: раз в несколько секунд сперва показываются острия, потом шипы бьют вверх.

const WARN := 0.75                    ## столько видно острия до удара
const STAY := 0.7                     ## столько шипы торчат
const DAMAGE := 20.0

var size := Vector2(2, 2)
var every := 4.0
var first := 2.0
var _t := 0.0
var _hit: Array[Fighter] = []
var _teeth: MultiMeshInstance3D

func _ready() -> void:
	restart()
	if _seen(): _paint()

func restart() -> void: _t = every - first; _hit.clear()

func _physics_process(dt: float) -> void:
	var was := _t
	_t += dt
	if _t >= every: _t -= every; _hit.clear(); if _seen(): Sfx.play("armor_hit", global_position, -2.0, 1.4)
	if was < every - WARN and _t >= every - WARN and _seen(): Sfx.play("sword_ready", global_position, -8.0, 0.7)
	if _teeth: _teeth.position.y = _height()
	if _t > STAY: return
	for m in _living():
		if _hit.has(m) or not holds(m.global_position, 0.15): continue
		_hit.append(m)
		var h := Hit.make(Hit.Kind.TRAP, DAMAGE, null, m.chest())
		h.stagger = 0.35
		m.take_hit(h)

func holds(p: Vector3, spare := 0.0) -> bool:
	var q := to_local(p)
	return absf(q.x) < size.x * 0.5 + spare and absf(q.z) < size.y * 0.5 + spare

## Через сколько ударят; ноль, пока торчат.
func left() -> float: return 0.0 if _t < STAY else every - _t

func danger(me: Vector3, vel: Vector3) -> float:
	if global_position.distance_to(me) > maxf(size.x, size.y) + 3.0: return 0.0
	var t := left()
	var worst := 0.0
	if t > WARN + 0.3: return 0.0
	for k: float in [0.1, 0.35, 0.6]:
		if holds(me + vel * k, 0.35) and k >= t - 0.15: worst = maxf(worst, 5.5 - 4.0 * k)
	# стоишь на плите, а она сейчас ударит
	if holds(me, 0.35) and t > 0.0 and not holds(me + vel * t, 0.35): return 0.0
	return worst

func dear(p: Vector3) -> float: return 1.8 if holds(p, 0.3) else 1.0

func _height() -> float:
	if _t < STAY: return lerpf(-0.75, 0.0, minf(1.0, _t / 0.06))
	if _t < STAY + 0.35: return lerpf(0.0, -0.75, (_t - STAY) / 0.35)
	return -0.60 if _t > every - WARN else -0.80

func _paint() -> void:
	var base := MeshInstance3D.new()
	var slab := BoxMesh.new()
	slab.size = Vector3(size.x, 0.06, size.y)
	base.mesh = slab
	base.position.y = 0.0
	base.material_override = _metal(Color(0.20, 0.17, 0.16), 0.7)
	add_child(base)
	# ржавая рама: плиту видно издалека, даже когда шипы спрятаны
	for i in 4:
		var bar := MeshInstance3D.new()
		var bm := BoxMesh.new()
		var along := i < 2
		bm.size = Vector3(size.x + 0.24, 0.12, 0.13) if along else Vector3(0.13, 0.12, size.y + 0.24)
		bar.mesh = bm
		var s := -1.0 if i % 2 == 0 else 1.0
		bar.position = Vector3(0, 0.02, s * (size.y * 0.5 + 0.055)) if along else Vector3(s * (size.x * 0.5 + 0.055), 0.02, 0)
		bar.material_override = _metal(Color(0.36, 0.17, 0.09), 0.8)
		add_child(bar)
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.095
	cone.height = 0.8
	cone.radial_segments = 5
	cone.rings = 0
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = cone
	var nx := maxi(2, roundi(size.x / 0.42))
	var ny := maxi(2, roundi(size.y / 0.42))
	mm.instance_count = nx * ny
	for i in nx * ny:
		var at := Vector3(((i % nx) + 0.5) / nx - 0.5, 0, (floorf(float(i) / nx) + 0.5) / ny - 0.5) * Vector3(size.x, 0, size.y)
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.4))
	_teeth = MultiMeshInstance3D.new()
	_teeth.multimesh = mm
	_teeth.material_override = _metal(Color(0.75, 0.78, 0.84), 0.3)
	_teeth.position.y = _height()
	add_child(_teeth)
	# тёмная дырка под каждым шипом: видно, что плита не простая
	var holes := MultiMeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.12; disc.bottom_radius = 0.12; disc.height = 0.01; disc.radial_segments = 8
	var hm := mm.duplicate() as MultiMesh
	hm.mesh = disc
	for i in nx * ny: hm.set_instance_transform(i, Transform3D(Basis.IDENTITY, mm.get_instance_transform(i).origin * Vector3(1, 0, 1) + Vector3.UP * 0.034))
	holes.multimesh = hm
	holes.material_override = _metal(Color(0.01, 0.01, 0.012), 1.0)
	add_child(holes)

static func _metal(c: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = 0.6
	m.roughness = rough
	return m
