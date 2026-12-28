class_name ThiefVisual
extends KnightVisual
## Вор: крадётся пригнувшись, по кинжалу в каждой руке, левый обратным хватом. Бьёт руками по очереди.
## В дыму от него остаются слабый контур и пыль из-под ног.

const SH_GHOST := preload("res://assets/shaders/ghost.gdshader")

var _tip := Vector3.BACK                      ## куда смотрит левый кинжал
var _ghost: ShaderMaterial
var _puff := 0.0

func _ready() -> void:
	super()
	long = 0.52
	_ghost = Fx.mat(SH_GHOST)
	var k := knight as Thief
	k.vanished.connect(func() -> void:
		FoeFx.smoke(k.global_position)
		_hide(true))
	k.showed.connect(func() -> void:
		_hide(false)
		Fx.dust(k.global_position + Vector3.UP * 0.6, Vector3.UP, 8, 2.5, 1.0, 0.5))

func _skin_mat() -> ShaderMaterial: return Fx.mat(SH_BODY, {rim_color = Color(0.70, 0.62, 0.90), rim = 0.40, lift = 1.55, dissolve_color = Color(0.7, 0.6, 1.0), energy = 0.8})
func _idle() -> String: return "Idle_Neutral"

func _hide(on: bool) -> void:
	for p in parts:
		p.material_override = _ghost if on else mat
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if on else GeometryInstance3D.SHADOW_CASTING_SETTING_ON

func _ready_pose() -> Frame_:
	var go := clampf(who.velocity.length() / Balance.SPEED, 0.0, 1.0) if who and who.alive() else 0.0
	if knight and knight.act == Knight.Act.SMOKE:
		# шашку поднял и бросил под ноги
		var up := knight.act_time < Balance.SMOKE_THROW * 0.5
		return Frame_.new(0.0, Vector3(-0.30, 1.72, 0.10) if up else Vector3(-0.20, 0.80, 0.42), Vector3(0.0, 0.5, 0.6), -0.3 if up else 0.3, -0.1 if up else 0.5, Vector3(0.34, 1.10, 0.20), 0.10)
	return Frame_.new(0.0, Vector3(-0.33, 1.06 + 0.01 * sin(_t * 3.1), 0.32 - 0.22 * go), Vector3(0.30, 0.22 - 0.25 * go, 0.92), -0.10, 0.20 + 0.14 * go, Vector3(0.28, 1.16, 0.34 - 0.24 * go), 0.09)

func _frames(a: Knight.Act) -> Array[Frame_]:
	if a != Knight.Act.SWING: return super(a)
	var b := knight.blow(a)
	var w: float = b.windup
	var rest := _ready_pose()
	if knight.backhand: return [
		Frame_.new(w, Vector3(-0.34, 1.10, 0.18), rest.blade, 0.62, 0.10, Vector3(0.44, 1.42, 0.02), 0.08),
		Frame_.new(w + 0.05, Vector3(-0.42, 1.08, -0.02), rest.blade, -0.35, 0.28, Vector3(0.04, 1.20, 0.60), 0.10),
		Frame_.new(w + 0.11, Vector3(-0.42, 1.08, -0.04), rest.blade, -0.55, 0.28, Vector3(-0.16, 1.10, 0.50), 0.10),
		_home(b.time)]
	return [
		Frame_.new(w, Vector3(-0.46, 1.36, -0.04), Vector3(-0.35, 0.45, 0.5), -0.62, 0.10, Vector3(0.32, 1.14, 0.22), 0.08),
		Frame_.new(w + 0.05, Vector3(-0.08, 1.20, 0.60), Vector3(0.25, 0.0, 0.97), 0.35, 0.28, Vector3(0.42, 1.10, 0.0), 0.10),
		Frame_.new(w + 0.11, Vector3(0.16, 1.10, 0.50), Vector3(0.85, -0.1, 0.4), 0.55, 0.28, Vector3(0.42, 1.10, -0.04), 0.10),
		_home(b.time)]

func _arms(dt: float) -> void:
	super(dt)
	# левый кинжал: в покое вдоль предплечья назад и наружу, на ударе остриём вперёд
	var hits: bool = knight.act == Knight.Act.SWING and knight.backhand and knight.act_time > knight._blow.windup * 0.6
	_tip = _tip.slerp(Vector3(-0.35, -0.15, 0.92).normalized() if hits else Vector3(0.55, -0.35, -0.75).normalized(), _ease(26.0, dt)).normalized()
	var l := pose.left
	_hold(l, -_tip, l.pos - Vector3(0.153, 1.43, 0.06).rotated(Vector3.UP, pose.twist))
	l.curl = 0.92

func _process(dt: float) -> void:
	super(dt)
	if not knight.unseen(): return
	_ghost.set_shader_parameter("seen", 0.55)
	_puff -= dt
	if _puff > 0.0 or knight.velocity.length() < 1.0: return
	_puff = 0.13
	Fx.dust(knight.global_position + Vector3.UP * 0.12, -knight.velocity.normalized(), 3, 1.6, 0.8, 0.6)

func reset() -> void:
	super()
	if parts[0].material_override == _ghost: _hide(false)
