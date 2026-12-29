class_name MarksmanVisual
extends ArcherVisual
## Сильный лучник: тело и лук как у лучника, но с золотом. Линий прицела у веера три, у тяжёлой стрелы одна толстая.
## Пока он тянет тяжёлую, стрела растёт и разгорается. От подошедшего кувыркается.

var _big: Node3D                      ## тяжёлая стрела на тетиве
var _shine: MeshInstance3D
var _shine_mat: ShaderMaterial
var _lamp := OmniLight3D.new()

func _ready() -> void:
	super()
	_big = FoeFx.heavy_arrow_model()
	_big.visible = false
	tilt.add_child(_big)
	_shine = MeshInstance3D.new()
	_shine.mesh = Fx.quad(Vector2.ONE)
	_shine_mat = Fx.mat(Fx.SH_GLOW, {color = FoeFx.CHARGED, energy = 0.0})
	_shine.material_override = _shine_mat
	_shine.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shine.visible = false
	tilt.add_child(_shine)
	_lamp.light_color = FoeFx.CHARGED
	_lamp.light_energy = 0.0
	_lamp.omni_range = 5.0
	tilt.add_child(_lamp)
	pose.modification_processed.connect(_charge)
	knight.act_started.connect(func(a: Knight.Act) -> void: if a == Knight.Act.HOP: Fx.dust(knight.global_position + Vector3.UP * 0.1, knight._way, 10, 3.0, 1.0, 0.6))

func _skin_mat() -> ShaderMaterial: return Fx.mat(SH_BODY, {rim_color = Color(0.95, 0.80, 0.50), rim = 0.34, lift = 1.45, dissolve_color = Color(1.0, 0.78, 0.4), energy = 0.8})

func _lays_arrow() -> bool: return knight.act != Knight.Act.PIERCE

## Тяжёлая стрела на тетиве: к выстрелу вдвое с лишним толще и вся светится.
func _charge() -> void:
	var on := knight.alive() and knight.act == Knight.Act.PIERCE and knight.winding() and knight.act_time > NOCK - 0.05
	_big.visible = on
	_shine.visible = on
	_lamp.visible = on
	if not on: return
	var k := clampf((knight.act_time - NOCK) / (knight._blow.windup - NOCK), 0.0, 1.0)
	var grip: Vector3 = pose.left.turned.origin + pose.left.dir.normalized() * 0.105 + Vector3.UP * 0.03
	var way := (grip - _nock_at).normalized()
	var fat := lerpf(1.2, 2.5, k)
	var long_ := lerpf(1.0, 1.55, k)
	_big.transform = Transform3D(Basis.looking_at(way) * Basis.from_scale(Vector3(fat, fat, long_)), _nock_at + way * FoeFx.ARROW_LONG * 0.5 * long_)
	_shine.position = _nock_at + way * FoeFx.ARROW_LONG * long_
	_shine.scale = Vector3.ONE * lerpf(0.4, 1.6, k) * (1.0 + 0.10 * sin(_t * lerpf(9.0, 32.0, k)))
	_shine_mat.set_shader_parameter("energy", lerpf(0.5, 1.5, k))
	_lamp.position = _shine.position
	_lamp.light_energy = 4.0 * k

func _process(dt: float) -> void:
	super(dt)
	if knight.act != Knight.Act.HOP or not knight.alive(): return
	# кувырок: тело поджато и один раз переворачивается туда, куда летит
	var k := clampf(knight.act_time / knight.hop_time, 0.0, 1.0)
	var way := knight._way.rotated(Vector3.UP, -knight.yaw)
	var mid := Vector3.UP * lerpf(0.95, 0.62, sin(PI * k))
	var turn := Basis(Vector3.UP.cross(way).normalized(), TAU * smoothstep(0.0, 1.0, k)) * Basis.from_scale(Vector3.ONE * lerpf(1.0, 0.82, sin(PI * k)))
	tilt.transform = Transform3D(turn, mid - turn * Vector3(0, 0.95, 0))

func _ready_pose() -> Frame_:
	var f := super()
	if knight and knight.act == Knight.Act.HOP: f.bend = 0.95; f.hand = Vector3(-0.16, 1.00, 0.34); f.off = Vector3(0.20, 0.96, 0.36)
	return f
