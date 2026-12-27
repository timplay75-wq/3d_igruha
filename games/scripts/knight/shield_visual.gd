class_name ShieldVisual
extends KnightVisual
## Рыцарь со щитом: левая рука держит щит. Куда смотрит щит, туда и закрыто.

const FRONT := Vector3(0.10, 1.22, 0.44)      ## кисть, когда щит перед ним
const SIDE := Vector3(0.50, 1.00, 0.02)       ## отвёл на взмахе
const FLUNG := Vector3(0.60, 1.26, -0.10)     ## отбросило

var _face := Vector3.BACK                     ## куда смотрит щит: вперёд
var _bump := 0.0                              ## толкнуло в щит

func _ready() -> void:
	long = 0.94
	super()
	(knight as ShieldKnight).blocked.connect(_on_blocked)
	(knight as ShieldKnight).opened.connect(func(h: Hit) -> void: FoeFx.guard_open(middle(), h.push.normalized() if h.push.length() > 0.1 else -knight.facing()))

## Середина щита в мире.
func middle() -> Vector3: return tilt.global_transform * (pose.left.hand + _face * 0.12 + Vector3.UP * 0.02)

func _ready_pose() -> Frame_:
	var f := super()
	f.off = FLUNG if (knight as ShieldKnight).flung() else FRONT
	f.hand += Vector3(-0.05, 0.0, -0.10)
	f.twist = 0.10
	return f

func _frames(a: Knight.Act) -> Array[Frame_]:
	var b := knight.blow(a)
	var w: float = b.windup
	match a:
		Knight.Act.BASH: return [
			Frame_.new(w * 0.6, Vector3(-0.40, 1.04, 0.06), Vector3(0.10, 0.40, 0.90), 0.48, -0.04, Vector3(0.27, 1.20, 0.22), 0.05),
			Frame_.new(w, Vector3(-0.40, 1.04, 0.10), Vector3(0.10, 0.40, 0.90), 0.60, -0.06, Vector3(0.30, 1.20, 0.16), 0.08),
			Frame_.new(w + 0.06, Vector3(-0.44, 1.02, -0.06), Vector3(-0.10, 0.30, 0.95), -0.55, 0.24, Vector3(0.0, 1.24, 0.64), 0.04),
			Frame_.new(w + b.lasts + 0.14, Vector3(-0.44, 1.02, -0.08), Vector3(-0.10, 0.30, 0.95), -0.60, 0.26, Vector3(-0.02, 1.24, 0.62), 0.05),
			_home(b.time)]
		Knight.Act.LUNGE: return [
			Frame_.new(w * 0.6, Vector3(-0.44, 1.14, -0.10), Vector3(0.10, 0.04, 1.0), -0.30, 0.24, Vector3(0.10, 1.24, 0.46), 0.14),
			Frame_.new(w, Vector3(-0.44, 1.16, -0.16), Vector3(0.08, 0.03, 1.0), -0.36, 0.28, Vector3(0.10, 1.25, 0.46), 0.17),
			Frame_.new(w + 0.07, Vector3(-0.34, 1.16, 0.46), Vector3(0.05, 0.0, 1.0), 0.28, 0.30, Vector3(0.18, 1.22, 0.36), 0.10),
			Frame_.new(w + b.lasts + 0.18, Vector3(-0.34, 1.12, 0.46), Vector3(0.05, -0.04, 1.0), 0.28, 0.32, Vector3(0.18, 1.20, 0.36), 0.12),
			_home(b.time)]
	var out := super(a)
	for f: Frame_ in out.slice(0, -1): f.off = SIDE
	return out

func _way() -> Vector3:
	if (knight as ShieldKnight).flung() or not knight.alive(): return Vector3(0.95, 0.25, -0.20)
	if knight.act == Knight.Act.SWING: return Vector3(0.90, 0.05, -0.10) if knight.act_time < knight._blow.windup + 0.35 else Vector3.BACK
	if knight.act == Knight.Act.STAGGER: return Vector3(0.6, 0.1, 0.8)
	return Vector3.BACK.rotated(Vector3.UP, pose.twist * 0.25)

func _arms(dt: float) -> void:
	super(dt)
	_bump = move_toward(_bump, 0.0, dt * 6.0)
	_face = _face.slerp(_way().normalized(), _ease(16.0, dt)).normalized()
	var l := pose.left
	l.pos -= _face * 0.10 * _bump
	# щит на тыльной стороне руки, верх у большого пальца
	l.palm = -_face
	l.dir = _face.cross(Vector3.UP)
	l.pole = Vector3(0.9, -0.8, -0.2)
	l.curl = 0.95

func _glint_at() -> Vector3: return middle() if knight.act == Knight.Act.BASH else super()

func _on_blocked(h: Hit) -> void:
	_bump = 1.0
	if h.kind != Hit.Kind.FLAME: FoeFx.guard(h.pos.lerp(middle(), 0.4), _face_world())

func _face_world() -> Vector3: return tilt.global_basis.orthonormalized() * _face

func _on_hurt(h: Hit, dealt: float) -> void:
	if not h.held: super(h, dealt); return
	_flash = maxf(_flash, 0.18)
	_flash_color = Color(1.0, 0.9, 0.8)

func _on_fell(a: Knight.Act) -> void:
	if a != Knight.Act.BASH: super(a); return
	Fx.dust(knight.global_position + Vector3.UP * 0.15, -knight.facing(), 6, 3.0, 0.8, 0.45)

func _on_landed(m: Fighter, a: Knight.Act) -> void:
	if a != Knight.Act.BASH: super(m, a); return
	var d := (m.global_position - knight.global_position).normalized()
	FoeFx.bash(m.chest() - d * m.hit_radius(), d)

func reset() -> void:
	super()
	_face = Vector3.BACK
	_bump = 0.0
