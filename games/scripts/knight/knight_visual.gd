class_name KnightVisual
extends BodyVisual
## Как рыцарь выглядит: меч в руках, замахи и удары позами, след клинка, блеск перед ударом.
## Позы по времени: у каждого удара свой список кадров, время в них считается от начала замаха.

## Кадр: когда, кисть с мечом, куда смотрит клинок, поворот корпуса, наклон вперёд, левая рука ("" на рукояти или точка), приседание.
## Координаты в пространстве рыцаря: x влево, y вверх, z вперёд, метры.
class Frame_:
	var t := 0.0
	var hand := Vector3.ZERO
	var blade := Vector3.FORWARD
	var twist := 0.0
	var bend := 0.0
	var off := Vector3.ZERO               ## левая рука; Vector3.INF = держит меч вместе с правой
	var low := 0.0
	func _init(at: float, h: Vector3, b: Vector3, tw: float, be: float, o: Vector3, l := 0.0) -> void:
		t = at; hand = h; blade = b.normalized(); twist = tw; bend = be; off = o; low = l

const BOTH := Vector3.INF

var knight: Knight
var long := 1.05                      ## от кулака до острия
var _now: Frame_                      ## поза сейчас
var _from: Frame_                     ## и с какой начался этот удар
var _glinted := false
var _low := 0.0
var _red := 0.0                       ## насколько виден гнев
var _embers: GPUParticles3D

func _ready() -> void:
	knight = get_parent() as Knight
	super()
	_now = _ready_pose()
	_from = _now
	knight.act_started.connect(func(a: Knight.Act) -> void:
		_from = _copy(_now)
		_glinted = false
		if a == Knight.Act.HOP: Fx.dust(knight.global_position + Vector3.UP * 0.15, -knight._way, 8, 3.5, 0.9, 0.5))
	knight.blow_fell.connect(_on_fell)
	knight.blow_landed.connect(_on_landed)
	knight.blow_broken.connect(func(_a: Knight.Act) -> void:
		Fx.sparks(tip(0.5), Vector3.UP, Color(1.0, 0.86, 0.6), 14, 6.0, 90.0, 1.0, 0.35))

func _skin_mat() -> ShaderMaterial: return Fx.mat(SH_BODY, {rim_color = Color(0.62, 0.70, 0.86), rim = 0.30, lift = 1.35, dissolve_color = Color(0.6, 0.72, 1.0), energy = 0.8})
func _idle() -> String: return "Idle_Sword"
## В ярости кожа наливается красным, а от тела летят красные искры.
func _skin(dt: float) -> void:
	super(dt)
	var was := _red
	_red = move_toward(_red, 1.0 if knight.raging() else 0.0, dt * 4.0)
	if _red != was or _red > 0.0: _paint_all("rage", _red * (0.90 + 0.10 * sin(_t * 9.0)))
	if _red > 0.0 and _embers == null: _embers = FoeFx.embers(self)
	if _embers: _embers.emitting = knight.raging()
func _shows_hit() -> bool: return not knight.striking()
func _darting() -> bool: return knight._darting()
func _leaning(v: Vector3) -> Vector3: return v.normalized() * 0.34 if _darting() else super(v)

# ================================================================ позы
## Идёт или стоит: меч сбоку, остриём вперёд, левая рука чуть отведена.
func _ready_pose() -> Frame_:
	var go := clampf(who.velocity.length() / Balance.SPEED, 0.0, 1.0) if who and who.alive() else 0.0
	return Frame_.new(0.0, Vector3(-0.31, 1.04 + 0.012 * sin(_t * 2.2), 0.26 - 0.06 * go), Vector3(0.22, 0.42 - 0.12 * go, 0.88), -0.16, 0.04 + 0.05 * go, Vector3(0.30, 1.05, 0.22 - 0.12 * go))

## Та же стойка, но как кадр: ею кончается каждый удар.
func _home(at: float) -> Frame_:
	var f := _ready_pose()
	f.t = at
	return f

func _frames(a: Knight.Act) -> Array[Frame_]:
	var b := knight.blow(a)
	var w: float = b.windup
	var end: float = b.time
	match a:
		Knight.Act.SWING:
			if knight.backhand: return [
				Frame_.new(w * 0.62, Vector3(0.24, 1.36, 0.16), Vector3(0.72, 0.42, -0.55), 0.75, -0.04, Vector3(0.34, 1.02, 0.02)),
				Frame_.new(w, Vector3(0.27, 1.36, 0.10), Vector3(0.66, 0.40, -0.64), 0.82, -0.05, Vector3(0.34, 1.02, 0.0)),
				Frame_.new(w + 0.05, Vector3(-0.10, 1.20, 0.52), Vector3(0.25, 0.0, 0.97), 0.05, 0.12, Vector3(0.38, 1.00, -0.05)),
				Frame_.new(w + 0.11, Vector3(-0.50, 1.10, 0.30), Vector3(-0.92, -0.10, 0.38), -0.60, 0.16, Vector3(0.40, 1.00, -0.10)),
				Frame_.new(w + 0.24, Vector3(-0.55, 1.06, 0.12), Vector3(-0.96, -0.12, -0.20), -0.72, 0.12, Vector3(0.38, 1.02, -0.05)),
				_home(end)]
			return [
				Frame_.new(w * 0.62, Vector3(-0.48, 1.40, -0.06), Vector3(-0.60, 0.46, -0.66), -0.78, -0.04, Vector3(0.16, 1.16, 0.38)),
				Frame_.new(w, Vector3(-0.47, 1.40, -0.12), Vector3(-0.50, 0.44, -0.75), -0.88, -0.05, Vector3(0.14, 1.16, 0.38)),
				Frame_.new(w + 0.05, Vector3(-0.22, 1.20, 0.50), Vector3(-0.35, 0.0, 0.94), -0.05, 0.12, Vector3(0.30, 1.05, 0.15)),
				Frame_.new(w + 0.11, Vector3(0.20, 1.08, 0.46), Vector3(0.94, -0.10, 0.34), 0.62, 0.16, Vector3(0.40, 1.02, -0.12)),
				Frame_.new(w + 0.24, Vector3(0.26, 1.04, 0.36), Vector3(0.97, -0.12, -0.20), 0.74, 0.12, Vector3(0.40, 1.02, -0.14)),
				_home(end)]
		Knight.Act.CHOP: return [
			Frame_.new(w * 0.45, Vector3(-0.10, 1.74, 0.10), Vector3(0.0, 0.80, -0.60), -0.08, -0.16, BOTH),
			Frame_.new(w - b.lock, Vector3(-0.06, 1.86, -0.02), Vector3(0.0, 0.42, -0.90), 0.0, -0.26, BOTH),
			Frame_.new(w, Vector3(-0.05, 1.88, -0.06), Vector3(0.0, 0.25, -0.97), 0.0, -0.32, BOTH),
			Frame_.new(w + 0.045, Vector3(-0.04, 1.56, 0.42), Vector3(0.0, 0.62, 0.78), 0.0, 0.10, BOTH, 0.04),
			Frame_.new(w + 0.09, Vector3(-0.04, 0.96, 0.52), Vector3(0.0, -0.42, 0.90), 0.0, 0.46, BOTH, 0.14),
			Frame_.new(w + (end - w) * 0.55, Vector3(-0.05, 0.92, 0.50), Vector3(0.0, -0.48, 0.88), 0.0, 0.48, BOTH, 0.16),
			_home(end)]
	return [
		Frame_.new(w * 0.6, Vector3(-0.36, 1.16, -0.16), Vector3(0.10, 0.02, 1.0), -0.72, 0.22, Vector3(0.10, 1.20, 0.44), 0.14),
		Frame_.new(w, Vector3(-0.36, 1.18, -0.20), Vector3(0.08, 0.02, 1.0), -0.80, 0.26, Vector3(0.10, 1.22, 0.44), 0.17),
		Frame_.new(w + 0.07, Vector3(-0.08, 1.20, 0.52), Vector3(0.02, 0.0, 1.0), 0.50, 0.30, Vector3(0.42, 1.06, -0.24), 0.10),
		Frame_.new(w + b.lasts + 0.18, Vector3(-0.08, 1.16, 0.52), Vector3(0.02, -0.04, 1.0), 0.50, 0.32, Vector3(0.42, 1.04, -0.24), 0.12),
		_home(end)]

func _copy(f: Frame_) -> Frame_: return Frame_.new(f.t, f.hand, f.blade, f.twist, f.bend, f.off, f.low)

## k: насколько ушли от a к b. Замах мягкий, сам удар ровный и резкий.
func _between(a: Frame_, b: Frame_, k: float) -> Frame_:
	# почти одинаковые направления slerp считает неточно, а между противоположными клинок идёт верхом
	var same := a.blade.dot(b.blade)
	var blade := a.blade.slerp(b.blade, k) if absf(same) < 0.98 else a.blade.lerp(b.blade + (Vector3.UP * 0.1 if same < 0.0 else Vector3.ZERO), k)
	# к рукояти левая рука тянется от того места, где была
	var off := BOTH
	if b.off != BOTH: off = (_grip2(a) if a.off == BOTH else a.off).lerp(b.off, k)
	elif a.off != BOTH: off = a.off.lerp(_grip2(b), k) if k < 0.98 else BOTH
	return Frame_.new(0.0, a.hand.lerp(b.hand, k), blade, lerpf(a.twist, b.twist, k), lerpf(a.bend, b.bend, k), off, lerpf(a.low, b.low, k))

func _grip2(f: Frame_) -> Vector3: return f.hand - f.blade * 0.13

func _arms(dt: float) -> void:
	if knight.striking():
		var t := knight.act_time + (Engine.get_physics_interpolation_fraction() / Engine.physics_ticks_per_second)
		var list := _frames(knight.act)
		var a := _from
		a.t = 0.0
		var b := list[-1]
		for f in list:
			if t <= f.t: b = f; break
			a = f
		var k := clampf((t - a.t) / maxf(b.t - a.t, 0.001), 0.0, 1.0)
		var slow: bool = t < knight._blow.windup or t > knight._blow.windup + 0.25
		_now = _between(a, b, smoothstep(0.0, 1.0, k) if slow else k)
	else:
		var want := _ready_pose()
		if knight.act == Knight.Act.STAGGER: want = Frame_.new(0.0, Vector3(-0.46, 1.12, -0.02), Vector3(-0.62, 0.35, 0.62), -0.55, -0.24, Vector3(0.44, 1.20, 0.02), 0.03)
		_now = _between(_now, want, _ease(16.0 if knight.act == Knight.Act.STAGGER else 9.0, dt))
	var live := 1.0 if knight.alive() else 0.0
	pose.twist = _now.twist * live
	pose.bend = _now.bend * live
	pose.nod = -_now.bend * 0.45 * live
	_low = _now.low * live
	var r := pose.right
	r.pos = _now.hand
	_hold(r, _now.blade, r.pos - Vector3(-0.153, 1.43, 0.06).rotated(Vector3.UP, pose.twist))
	r.pole = Vector3(-0.8, -0.7, -0.35)
	r.curl = 0.92
	r.weight = move_toward(r.weight, live, dt * 8.0)
	var l := pose.left
	l.pole = Vector3(0.8, -0.8, -0.3)
	l.weight = move_toward(l.weight, live, dt * 8.0)
	if _now.off == BOTH:
		l.pos = _grip2(_now)
		_hold(l, _now.blade, l.pos - Vector3(0.153, 1.43, 0.06).rotated(Vector3.UP, pose.twist))
		l.curl = 0.92
	else:
		l.pos = _now.off
		l.dir = (l.pos - Vector3(0.153, 1.43, 0.06)).normalized() + Vector3(0, 0.25, 0.2)
		l.palm = Vector3(-0.8, -0.4, 0.1)
		l.curl = 0.6

## Где блеснёт перед ударом.
func _glint_at() -> Vector3: return tip(0.8)

## Точка на клинке в мире: 0 у кулака, 1 остриё.
func tip(k := 1.0) -> Vector3:
	return tilt.global_transform * (pose.right.hand + _now.blade * (0.10 + long * k))

# ================================================================ события боя
func _on_fell(a: Knight.Act) -> void:
	var b := knight.blow(a)
	match a:
		Knight.Act.SWING: Fx.slash(knight, b.reach + 0.25, b.angle, -1.0 if knight.backhand else 1.0)
		Knight.Act.CHOP: Fx.chop(knight, b.reach + 0.25, b.lasts)
		Knight.Act.LUNGE:
			Fx.thrust(knight, knight.facing(), 3.2, b.lasts)
			Fx.dust(knight.global_position + Vector3.UP * 0.15, -knight.facing(), 10, 4.5, 1.0, 0.55)

func _on_landed(m: Fighter, a: Knight.Act) -> void:
	var d := (m.global_position - knight.global_position).normalized()
	Fx.sword_hit(m.chest() - d * m.hit_radius() * 0.6, d, a == Knight.Act.CHOP, m.shielded())

# ================================================================ каждый кадр
func _process(dt: float) -> void:
	super(dt)
	_arms(dt)
	tilt.position.y -= _low
	# блеск на клинке: дальше он уже не доворачивает, самое время уходить
	if knight.winding() and knight.locked() and not _glinted:
		_glinted = true
		var heavy := knight.act in [Knight.Act.CHOP, Knight.Act.PIERCE, Knight.Act.THROW]
		Fx.glint(_glint_at(), heavy)

func reset() -> void:
	super()
	_now = _ready_pose()
	_from = _now
	_low = 0.0
