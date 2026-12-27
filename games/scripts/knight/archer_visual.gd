class_name ArcherVisual
extends KnightVisual
## Лучник: достаёт стрелу из колчана, натягивает тетиву и целится. От лука тянется тонкая линия: туда и полетит.

const TIPS := [Vector3(-0.025, -0.012, 0.72), Vector3(-0.025, -0.012, -0.72)]   ## концы лука от кисти в позе покоя, их печатает tools/build_foes.py
const NOCK := 0.42                    ## к этому мигу стрела лежит на тетиве
const LINE_AT := 0.34                 ## а с этого видна линия

var _string: Array[MeshInstance3D] = []
var _arrow: Node3D
var _line: MeshInstance3D
var _line_mat: ShaderMaterial
var _twang := 9.0                     ## сколько прошло с выстрела: тетива дрожит

func _ready() -> void:
	super()
	for i in 2:
		var m := MeshInstance3D.new()
		m.mesh = Fx.shared("bowstring", func() -> BoxMesh: var b := BoxMesh.new(); b.size = Vector3(0.012, 1.0, 0.012); return b)
		m.material_override = Fx.shared("bowstring_mat", func() -> StandardMaterial3D: return FoeFx.plain(Color(0.86, 0.80, 0.68), 0.25))
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tilt.add_child(m)
		_string.append(m)
	_arrow = FoeFx.arrow_model()
	_arrow.visible = false
	tilt.add_child(_arrow)
	_line = MeshInstance3D.new()
	_line.mesh = Fx.shared("aim_line", func() -> PlaneMesh: var q := PlaneMesh.new(); q.size = Vector2.ONE; q.center_offset = Vector3(0, 0, 0.5); return q)
	_line_mat = Fx.mat(FoeFx.SH_AIM)
	_line.material_override = _line_mat
	_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_line.extra_cull_margin = 30.0
	_line.position = Vector3(0, Balance.CHEST, 0.7)
	_line.visible = false
	add_child(_line)
	# тетива держится за пальцы, поэтому ставим её сразу после рук, а не кадром позже
	pose.modification_processed.connect(_bow)
	(knight as Archer).loosed.connect(func(p: Arrow) -> void: _twang = 0.0; FoeFx.arrow(p))

func _idle() -> String: return "Idle_Neutral"

## Стоит или идёт: лук в опущенной левой руке, правая свободна.
func _ready_pose() -> Frame_:
	var go := clampf(who.velocity.length() / Balance.SPEED, 0.0, 1.0) if who and who.alive() else 0.0
	return Frame_.new(0.0, Vector3(-0.33, 1.02, 0.16 - 0.04 * go), Vector3.BACK, 0.0, 0.03 + 0.06 * go, Vector3(0.36, 1.06, 0.26 - 0.06 * go))

func _frames(a: Knight.Act) -> Array[Frame_]:
	if a != Knight.Act.SHOT: return super(a)
	var b := knight.blow(a)
	var w: float = b.windup
	return [
		Frame_.new(0.14, Vector3(-0.19, 1.62, -0.10), Vector3.BACK, -0.20, 0.0, Vector3(0.24, 1.18, 0.40)),
		Frame_.new(0.26, Vector3(-0.24, 1.70, 0.08), Vector3.BACK, -0.35, 0.0, Vector3(0.18, 1.30, 0.46)),
		Frame_.new(NOCK, Vector3(-0.02, 1.44, 0.38), Vector3.BACK, -0.60, 0.0, Vector3(0.09, 1.44, 0.56)),
		Frame_.new(w * 0.78, Vector3(-0.09, 1.50, 0.07), Vector3.BACK, -0.98, -0.05, Vector3(0.05, 1.46, 0.66)),
		Frame_.new(w, Vector3(-0.10, 1.50, 0.05), Vector3.BACK, -1.0, -0.06, Vector3(0.05, 1.46, 0.66)),
		Frame_.new(w + 0.05, Vector3(-0.22, 1.50, -0.08), Vector3.BACK, -1.04, -0.06, Vector3(0.06, 1.45, 0.66)),
		Frame_.new(w + 0.22, Vector3(-0.28, 1.46, -0.10), Vector3.BACK, -0.95, -0.04, Vector3(0.08, 1.40, 0.62)),
		_home(b.time)]

func _aiming() -> bool: return knight.act == Knight.Act.SHOT and knight.winding()

func _arms(dt: float) -> void:
	super(dt)
	_twang += dt
	var t := knight.act_time
	var up := smoothstep(0.10, NOCK, t) if knight.act == Knight.Act.SHOT else 0.0
	if knight.act == Knight.Act.SHOT and t > knight._blow.windup + 0.2: up = smoothstep(knight._blow.time, knight._blow.windup + 0.2, t)
	# левая сжимает лук: в опущенной руке он наклонён вперёд, на прицеле стоит прямо
	var l := pose.left
	l.dir = Vector3(-0.35, -0.30, 0.90).lerp(Vector3.BACK, up)
	l.palm = Vector3(-0.90, 0.30, -0.25).lerp(Vector3.LEFT, up)
	l.pole = Vector3(0.9, -0.6, -0.2)
	l.curl = 0.95
	var r := pose.right
	var reach := knight.act == Knight.Act.SHOT and t < 0.30
	r.dir = Vector3(0.05, 0.6, -0.8) if reach else Vector3(-0.05, -0.75, 0.6).lerp(Vector3(0.35, 0.0, 0.93), up)
	r.palm = Vector3(0.9, 0.2, 0.2) if reach else Vector3(0.95, 0.0, 0.1)
	r.pole = Vector3(-0.8, -0.7, -0.35).lerp(Vector3(-0.8, 0.10, -0.9), up)
	r.curl = 0.75 if knight.striking() else 0.45

## Тетива, стрела на ней и линия выстрела.
func _bow() -> void:
	var live := knight.alive()
	var t := knight.act_time
	var l := pose.left
	var back := skel.get_bone_global_rest(l.wrist)
	var rest := Transform3D(Basis(), back.origin)
	var ends := TIPS.map(func(p: Vector3) -> Vector3: return l.turned * (back.affine_inverse() * (rest * p)))
	var mid: Vector3 = (ends[0] + ends[1]) * 0.5
	var nock := pose.right.hand + pose.right.dir.normalized() * 0.08
	var held := _aiming() and t > NOCK - 0.05
	var at := nock if held else mid + l.dir.normalized() * 0.05 * sin(_twang * 90.0) * exp(-_twang * 14.0)
	for i in 2:
		var way: Vector3 = ends[i] - at
		_string[i].visible = live
		_string[i].transform = Transform3D(CastPose._frame(way, Vector3.UP) * Basis(Vector3.BACK, -PI * 0.5) * Basis.from_scale(Vector3(1, way.length(), 1)), at + way * 0.5)
	_arrow.visible = live and _aiming() and t > 0.20
	if _arrow.visible:
		var grip: Vector3 = l.turned.origin + l.dir.normalized() * 0.105 + Vector3.UP * 0.03
		var way := (grip - nock).normalized() if held else Vector3(0.25, 0.45, 0.85).normalized()
		_arrow.transform = Transform3D(Basis.looking_at(way), nock + way * FoeFx.ARROW_LONG * 0.5)
	_line.visible = live and _aiming() and t > LINE_AT
	if _line.visible:
		var far := Combat.free_distance(knight, knight.chest(), knight.facing(), Balance.ARROW_RANGE) - _line.position.z
		var lock := 1.0 if knight.locked() else 0.0
		_line.scale = Vector3(lerpf(0.055, 0.10, lock), 1.0, maxf(far, 0.1))
		_line_mat.set_shader_parameter("ready", clampf((t - LINE_AT) / (knight._blow.windup - LINE_AT), 0.0, 1.0))
		_line_mat.set_shader_parameter("locked", lock)
		_line_mat.set_shader_parameter("long", far)

func _glint_at() -> Vector3: return tilt.global_transform * (pose.left.hand + Vector3(0.0, 0.04, 0.26))

func reset() -> void:
	super()
	_twang = 9.0
