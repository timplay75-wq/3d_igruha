class_name GoblinVisual
extends KnightVisual
## Гоблин: сутулый, на полусогнутых, дубинка в правой руке. Перед ударом отклоняется вбок и бьёт наотмашь, поперёк.
## Дальний удар в прыжке: присел, взлетел с дубинкой за плечом и на приземлении махнул так же поперёк.

const LEAN := 0.38                    ## наклон вбок на замахе, радианы
const JUMP := 0.62                    ## высота прыжка, метры

const ITEMS := ["Club", "Pouch", "Bow", "Dagger"]

var _roll := 0.0
var _up := 0.0
var _flew := false
var sit: SitPose

func _put_model(scene: PackedScene) -> void:
	super(scene)
	sit = SitPose.new()
	skel.add_child(sit)
	skel.move_child(sit, pose.get_index())

func _ready() -> void:
	super()
	long = 0.80
	_carry("Club")

## В модели и дубинка, и мешок с камнями: лишнее прячем.
func _carry(what: String) -> void:
	for p in parts: if p.name in ITEMS: p.visible = p.name == what

## В воздухе ли он, от 0 до 1. Меньше нуля: на земле.
func _flight() -> float: return (knight as Goblin).flight()

func _skin_mat() -> ShaderMaterial: return Fx.mat(SH_BODY, {rim_color = Color(0.72, 0.86, 0.46), rim = 0.32, lift = 1.40, dissolve_color = Color(0.6, 1.0, 0.45), energy = 0.8})
func _idle() -> String: return "Idle_Neutral"

func _ready_pose() -> Frame_:
	var go := clampf(who.velocity.length() / Balance.SPEED, 0.0, 1.0) if who and who.alive() else 0.0
	var seat: float = (who as Goblin).seated if who else 0.0
	# у костра сидит сгорбившись, дубинка на коленях
	if seat > 0.5: return Frame_.new(0.0, Vector3(-0.24, 0.74 + 0.01 * sin(_t * 1.7), 0.36), Vector3(0.93, 0.05, 0.32), 0.0, 0.30 + 0.03 * sin(_t * 1.7), Vector3(0.24, 0.72, 0.38), 0.0)
	# на месте покачивает дубинкой, на бегу несёт её на отлёте
	return Frame_.new(0.0, Vector3(-0.40, 0.98 + 0.03 * sin(_t * 4.2), 0.30 - 0.22 * go), Vector3(-0.30, 0.62 - 0.30 * go, 0.72 - 0.30 * go), -0.12, 0.34 + 0.08 * go, Vector3(0.40, 0.96 + 0.02 * sin(_t * 4.2 + 1.5), 0.26 - 0.10 * go), 0.16)

func _frames(a: Knight.Act) -> Array[Frame_]:
	var b := knight.blow(a)
	var w: float = b.windup
	if a == Knight.Act.LUNGE:
		var land: float = w + b.lasts
		return [
			Frame_.new(w * 0.7, Vector3(-0.46, 1.10, -0.14), Vector3(-0.55, 0.35, -0.75), -0.80, 0.44, Vector3(0.10, 1.05, 0.42), 0.32),
			Frame_.new(w, Vector3(-0.44, 1.22, -0.16), Vector3(-0.50, 0.45, -0.74), -0.85, 0.36, Vector3(0.12, 1.15, 0.42), 0.26),
			Frame_.new(w + b.lasts * 0.40, Vector3(-0.40, 1.62, -0.10), Vector3(-0.40, 0.50, -0.76), -0.95, -0.10, Vector3(0.34, 1.35, 0.36), 0.04),
			Frame_.new(land - 0.05, Vector3(-0.44, 1.46, 0.00), Vector3(-0.72, 0.20, -0.66), -0.90, 0.10, Vector3(0.36, 1.20, 0.20), 0.06),
			Frame_.new(land + 0.02, Vector3(-0.16, 1.18, 0.54), Vector3(-0.10, 0.0, 1.0), 0.10, 0.38, Vector3(0.44, 1.05, -0.05), 0.24),
			Frame_.new(land + 0.09, Vector3(0.24, 1.00, 0.42), Vector3(0.95, -0.12, 0.28), 0.85, 0.46, Vector3(0.44, 1.00, -0.16), 0.34),
			Frame_.new(land + 0.26, Vector3(0.28, 0.94, 0.34), Vector3(0.96, -0.18, -0.12), 0.95, 0.46, Vector3(0.44, 1.00, -0.18), 0.34),
			_home(b.time)]
	if knight.backhand: return [
		Frame_.new(w * 0.7, Vector3(0.24, 1.18, 0.20), Vector3(0.86, 0.22, -0.46), 0.85, 0.20, Vector3(0.40, 0.96, -0.05), 0.18),
		Frame_.new(w, Vector3(0.27, 1.18, 0.14), Vector3(0.80, 0.20, -0.56), 0.95, 0.20, Vector3(0.40, 0.96, -0.08), 0.18),
		Frame_.new(w + 0.05, Vector3(-0.14, 1.08, 0.54), Vector3(0.10, 0.0, 1.0), 0.0, 0.30, Vector3(0.42, 0.96, -0.10), 0.16),
		Frame_.new(w + 0.11, Vector3(-0.52, 1.04, 0.24), Vector3(-0.95, 0.02, 0.30), -0.70, 0.30, Vector3(0.40, 0.96, 0.0), 0.16),
		Frame_.new(w + 0.22, Vector3(-0.54, 1.04, 0.08), Vector3(-0.92, 0.06, -0.38), -0.85, 0.28, Vector3(0.38, 0.98, 0.10), 0.16),
		_home(b.time)]
	return [
		Frame_.new(w * 0.7, Vector3(-0.52, 1.16, 0.0), Vector3(-0.86, 0.22, -0.46), -0.85, 0.20, Vector3(0.22, 1.04, 0.38), 0.18),
		Frame_.new(w, Vector3(-0.51, 1.16, -0.08), Vector3(-0.76, 0.22, -0.60), -0.98, 0.20, Vector3(0.20, 1.04, 0.38), 0.18),
		Frame_.new(w + 0.05, Vector3(-0.20, 1.08, 0.54), Vector3(-0.15, 0.0, 0.99), 0.0, 0.30, Vector3(0.36, 1.00, 0.05), 0.16),
		Frame_.new(w + 0.11, Vector3(0.22, 1.02, 0.44), Vector3(0.95, 0.0, 0.30), 0.75, 0.30, Vector3(0.42, 0.98, -0.14), 0.16),
		Frame_.new(w + 0.22, Vector3(0.27, 1.02, 0.34), Vector3(0.95, 0.04, -0.28), 0.90, 0.28, Vector3(0.42, 0.98, -0.16), 0.16),
		_home(b.time)]

## Дуга удара цветом дерева не звенит сталью: у прыжка она рисуется на приземлении.
func _on_fell(a: Knight.Act) -> void:
	if a == Knight.Act.LUNGE: Fx.dust(knight.global_position + Vector3.UP * 0.1, -knight.facing(), 9, 3.6, 0.9, 0.5)
	else: super(a)

## Приземлился и ударил.
func _dropped(b: Dictionary) -> void: Fx.slash(knight, b.reach + 0.35, 80.0, 1.0)
## На сколько отклоняется вбок в этом ударе.
func _tips() -> float: return LEAN

func _leaning(v: Vector3) -> Vector3: return v.normalized() * 0.16 if knight.act == Knight.Act.LUNGE and _darting() else super(v)

func _process(dt: float) -> void:
	super(dt)
	var g = knight                      # без типа: у обоих гоблинов есть то, чего нет у Knight
	var k := _flight()
	if k >= 0.0:
		_flew = true
		_up = JUMP * 4.0 * k * (1.0 - k)
	else:
		if _flew and g.alive():
			var b := knight.blow(Knight.Act.LUNGE)
			Fx.dust(g.global_position + Vector3.UP * 0.1, Vector3.UP, 10, 3.0, 1.0, 0.5)
			if g.act == Knight.Act.LUNGE: _dropped(b)
		_flew = false
		_up = move_toward(_up, 0.0, dt * 7.0)
	# приседает на согнутых ногах, а не уходит в пол
	sit.sit = g.seated if g.alive() else 0.0
	tilt.position.y += _up + _low
	pose.sink = _low
	# вбок: на замахе в сторону дубинки, на самом ударе в другую
	var want := 0.0
	if g.striking() and g.alive() and not g.aiming():
		var side := -1.0 if g.act == Knight.Act.SWING and g.backhand else 1.0
		want = _tips() * side if g.winding() or k >= 0.0 else -0.6 * _tips() * side
		if g.act_time > g._blow.windup + g._blow.lasts + 0.22: want = 0.0
	_roll = lerpf(_roll, want, _ease(26.0 if not g.winding() else 14.0, dt))
	tilt.basis = tilt.basis * Basis(Vector3.BACK, _roll)

func reset() -> void:
	super()
	_roll = 0.0
	_up = 0.0
	_flew = false
