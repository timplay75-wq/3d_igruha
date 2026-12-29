class_name SpearVisual
extends ShieldVisual
## Копейщик: копьё смотрит вперёд поверх щита, на уколе щит уходит в сторону. Перед броском видна линия, как у лучника.

var _pole: MeshInstance3D
var _line := AimLine.new()

func _ready() -> void:
	super()
	long = 2.05 if (knight as SpearKnight).veteran else 1.42
	for p in parts: if p.name == "Spear": _pole = p
	add_child(_line)
	(knight as SpearKnight).loosed.connect(FoeFx.arrow)

func _armed() -> bool: return (knight as SpearKnight).armed

func _ready_pose() -> Frame_:
	var f := super()
	f.hand = Vector3(-0.40, 1.02, 0.02) if _armed() else Vector3(-0.36, 1.10, 0.18)
	f.blade = Vector3(0.13, 0.20, 0.97).normalized()
	return f

func _frames(a: Knight.Act) -> Array[Frame_]:
	var b := knight.blow(a)
	var w: float = b.windup
	match a:
		Knight.Act.SWING: return [
			Frame_.new(w * 0.6, Vector3(-0.42, 1.16, -0.20), Vector3(0.10, 0.03, 1.0), -0.62, 0.02, SIDE, 0.05),
			Frame_.new(w, Vector3(-0.42, 1.18, -0.28), Vector3(0.09, 0.02, 1.0), -0.74, 0.02, SIDE, 0.07),
			Frame_.new(w + 0.06, Vector3(-0.12, 1.24, 0.60), Vector3(0.02, -0.03, 1.0), 0.50, 0.24, Vector3(0.52, 1.00, -0.16), 0.08),
			Frame_.new(w + 0.20, Vector3(-0.13, 1.22, 0.56), Vector3(0.02, -0.05, 1.0), 0.46, 0.22, Vector3(0.52, 1.00, -0.14), 0.08),
			_home(b.time)]
		Knight.Act.LUNGE: return [
			Frame_.new(w * 0.4, Vector3(-0.42, 1.06, -0.18), Vector3(0.10, 0.03, 1.0), -0.40, 0.26, Vector3(0.12, 1.20, 0.44), 0.16),
			Frame_.new(w, Vector3(-0.42, 1.04, -0.30), Vector3(0.09, 0.02, 1.0), -0.55, 0.36, Vector3(0.12, 1.20, 0.44), 0.24),
			# тело на бегу наклонено, поэтому копьё держит чуть вверх: по земле оно идёт ровно
			Frame_.new(w + 0.10, Vector3(-0.30, 1.16, 0.34), Vector3(0.05, 0.36, 1.0), 0.10, 0.20, Vector3(0.18, 1.20, 0.36), 0.08),
			Frame_.new(w + b.lasts, Vector3(-0.30, 1.16, 0.34), Vector3(0.05, 0.36, 1.0), 0.10, 0.20, Vector3(0.18, 1.18, 0.36), 0.08),
			# пронёсся: упёр копьё в землю и переводит дух
			Frame_.new(w + b.lasts + 0.18, Vector3(-0.34, 1.06, 0.42), Vector3(0.10, -0.42, 0.90), 0.26, 0.52, Vector3(0.52, 0.92, 0.02), 0.16),
			Frame_.new(b.time - 0.30, Vector3(-0.34, 1.04, 0.40), Vector3(0.10, -0.42, 0.90), 0.24, 0.50, Vector3(0.52, 0.92, 0.02), 0.16),
			_home(b.time)]
		Knight.Act.FLURRY:
			# каждый укол чуть в свою сторону; после первого рука начинает с вытянутой
			var n := (knight as SpearKnight).cut
			var side: float = [-0.10, 0.12, 0.0][n % 3]
			var out := Frame_.new(w + 0.05, Vector3(-0.14, 1.22 - 0.05 * n, 0.58), Vector3(side, -0.03, 1.0), 0.46, 0.22, Vector3(0.52, 1.00, -0.16), 0.08)
			var back := Frame_.new(w, Vector3(-0.42, 1.16, -0.18), Vector3(0.09 + side, 0.02, 1.0), -0.55, 0.10, SIDE, 0.07)
			var from := Frame_.new(w * 0.6, back.hand, back.blade, back.twist, back.bend, back.off, back.low)
			if n > 0:
				from = _copy(out)
				from.t = w - b.gap
				back.t = w - 0.04
			var rest := _copy(out)
			rest.t = w + 0.16
			return [from, back, out, rest, _home(b.time)]
		Knight.Act.THROW: return [
			Frame_.new(w * 0.5, Vector3(-0.38, 1.66, -0.10), Vector3(0.10, 0.05, 1.0), -0.70, -0.10, Vector3(0.30, 1.26, 0.42)),
			Frame_.new(w, Vector3(-0.36, 1.70, -0.24), Vector3(0.08, 0.05, 1.0), -0.95, -0.20, Vector3(0.32, 1.28, 0.42), 0.05),
			Frame_.new(w + 0.07, Vector3(-0.10, 1.48, 0.60), Vector3(0.0, -0.15, 1.0), 0.55, 0.28, Vector3(0.50, 1.02, -0.12), 0.05),
			Frame_.new(w + 0.28, Vector3(0.02, 1.10, 0.52), Vector3(0.1, -0.4, 0.9), 0.66, 0.36, Vector3(0.50, 1.02, -0.12), 0.08),
			_home(b.time)]
	return super(a)

func _way() -> Vector3:
	var after: bool = knight.act == Knight.Act.LUNGE and not (knight as ShieldKnight).guarding()
	return Vector3(0.90, 0.10, 0.10) if knight.alive() and (after or knight.act == Knight.Act.THROW or knight.act == Knight.Act.FLURRY) else super()

func _process(dt: float) -> void:
	super(dt)
	if _pole: _pole.visible = _armed()
	_line.aim(knight, 0.25, 0.0, 1.8)

func _on_fell(a: Knight.Act) -> void:
	match a:
		Knight.Act.SWING, Knight.Act.FLURRY: Fx.thrust(knight, knight.facing(), knight.blow(a).reach, 0.10)
		Knight.Act.THROW: pass
		_: super(a)
