class_name DaggerGoblinVisual
extends GoblinVisual
## Гоблин с кинжалом: держит его обратным хватом, остриём от мизинца. Вблизи тычет сверху и режет наотмашь.
## В прыжке заносит кинжал над головой двумя руками и на приземлении вонзает.
## В кадрах направление клинка это куда смотрит большой палец, поэтому остриё в другую сторону, а long меньше нуля.

func _ready() -> void:
	super()
	long = -0.62
	_carry("Dagger")

static func _k(at: float, hand: Vector3, point: Vector3, twist: float, bend: float, off: Vector3, low := 0.0) -> Frame_: return Frame_.new(at, hand, -point, twist, bend, off, low)

func _grip2(f: Frame_) -> Vector3: return f.hand + f.blade * 0.10

func _ready_pose() -> Frame_:
	var go := clampf(who.velocity.length() / Balance.SPEED, 0.0, 1.0) if who and who.alive() else 0.0
	if who and (who as Goblin).seated > 0.5: return _k(0.0, Vector3(-0.22, 0.84 + 0.01 * sin(_t * 1.7), 0.40), Vector3(0.75, -0.35, 0.5), 0.0, 0.30, Vector3(0.22, 0.78, 0.42))
	return _k(0.0, Vector3(-0.32, 1.10 + 0.03 * sin(_t * 4.2), 0.34 - 0.20 * go), Vector3(-0.35 - 0.2 * go, -0.60, 0.62 - 0.9 * go), -0.14, 0.32 + 0.10 * go, Vector3(0.36, 1.08 + 0.02 * sin(_t * 4.2 + 1.5), 0.34 - 0.10 * go), 0.15)

func _frames(a: Knight.Act) -> Array[Frame_]:
	var b := knight.blow(a)
	var w: float = b.windup
	if a == Knight.Act.LUNGE:
		var land: float = w + b.lasts
		return [
			_k(w * 0.6, Vector3(-0.14, 1.12, 0.36), Vector3(0.0, -0.6, 0.8), 0.0, 0.46, BOTH, 0.32),
			_k(w, Vector3(-0.08, 1.40, 0.32), Vector3(0.0, -0.3, 0.95), 0.0, 0.34, BOTH, 0.28),
			_k(w + b.lasts * 0.35, Vector3(-0.04, 1.90, 0.12), Vector3(0.0, -0.10, 1.0), 0.0, -0.22, BOTH, 0.0),
			_k(land - 0.07, Vector3(-0.04, 1.92, 0.06), Vector3(0.0, 0.05, 1.0), 0.0, -0.26, BOTH, 0.0),
			_k(land + 0.03, Vector3(-0.03, 1.34, 0.54), Vector3(0.0, -0.72, 0.70), 0.0, 0.34, BOTH, 0.18),
			_k(land + 0.09, Vector3(-0.03, 0.94, 0.52), Vector3(0.0, -0.92, 0.40), 0.0, 0.62, BOTH, 0.36),
			_k(land + 0.34, Vector3(-0.03, 0.92, 0.50), Vector3(0.0, -0.94, 0.36), 0.0, 0.62, BOTH, 0.36),
			_home(b.time)]
	# наотмашь слева направо: остриё идёт первым
	if knight.backhand: return [
		_k(w * 0.7, Vector3(0.20, 1.30, 0.30), Vector3(0.80, -0.10, -0.40), 0.75, 0.18, Vector3(0.38, 1.02, 0.0), 0.16),
		_k(w, Vector3(0.24, 1.30, 0.24), Vector3(0.72, -0.10, -0.55), 0.88, 0.18, Vector3(0.38, 1.02, -0.04), 0.16),
		_k(w + 0.05, Vector3(-0.12, 1.20, 0.56), Vector3(-0.10, -0.12, 1.0), 0.0, 0.28, Vector3(0.42, 1.00, -0.08), 0.16),
		_k(w + 0.10, Vector3(-0.50, 1.18, 0.26), Vector3(-0.94, -0.10, 0.30), -0.60, 0.26, Vector3(0.40, 1.00, 0.0), 0.16),
		_k(w + 0.20, Vector3(-0.52, 1.16, 0.12), Vector3(-0.90, -0.12, -0.30), -0.72, 0.24, Vector3(0.38, 1.00, 0.08), 0.16),
		_home(b.time)]
	return [
		_k(w * 0.7, Vector3(-0.40, 1.66, 0.02), Vector3(0.10, -0.20, 0.95), -0.55, 0.02, Vector3(0.24, 1.14, 0.40), 0.12),
		_k(w, Vector3(-0.38, 1.72, -0.04), Vector3(0.10, -0.05, 1.0), -0.68, -0.04, Vector3(0.24, 1.16, 0.40), 0.12),
		_k(w + 0.05, Vector3(-0.14, 1.42, 0.52), Vector3(0.08, -0.55, 0.84), -0.05, 0.26, Vector3(0.38, 1.04, 0.10), 0.14),
		_k(w + 0.10, Vector3(0.02, 1.08, 0.56), Vector3(0.12, -0.80, 0.58), 0.45, 0.42, Vector3(0.42, 1.00, -0.10), 0.20),
		_k(w + 0.20, Vector3(0.06, 1.00, 0.48), Vector3(0.16, -0.86, 0.48), 0.52, 0.42, Vector3(0.42, 1.00, -0.12), 0.20),
		_home(b.time)]

func _on_fell(a: Knight.Act) -> void:
	if a == Knight.Act.SWING and not knight.backhand: Fx.thrust(knight, knight.facing(), 1.5, 0.10)
	else: super(a)

func _dropped(b: Dictionary) -> void:
	var at: Vector3 = knight.global_position + knight.facing() * (b.reach * 0.7)
	Fx.thrust(knight, knight.facing(), 1.6, 0.10)
	Fx.dust(at + Vector3.UP * 0.1, knight.facing(), 7, 2.6, 0.8, 0.45)

func _tips() -> float: return 0.0 if knight.act == Knight.Act.LUNGE else GoblinVisual.LEAN * 0.5
