class_name HeavyVisual
extends KnightVisual
## Сильный рыцарь: носит меч на плече и бьёт им с двух рук.

func _ready() -> void:
	long = 1.28
	super()

func _skin_mat() -> ShaderMaterial: return Fx.mat(SH_BODY, {rim_color = Color(0.86, 0.70, 0.48), rim = 0.34, lift = 1.5, dissolve_color = Color(1.0, 0.72, 0.4), energy = 0.8})

func _ready_pose() -> Frame_:
	var go := clampf(who.velocity.length() / Balance.SPEED, 0.0, 1.0) if who and who.alive() else 0.0
	return Frame_.new(0.0, Vector3(-0.35, 1.13 + 0.012 * sin(_t * 1.8), 0.26), Vector3(-0.26, 0.80, -0.54), -0.10, 0.05 + 0.06 * go, Vector3(0.34, 0.98, 0.14 - 0.10 * go))

func _frames(a: Knight.Act) -> Array[Frame_]:
	var b := knight.blow(a)
	var w: float = b.windup
	match a:
		Knight.Act.SWING:
			if knight.backhand: return [
				Frame_.new(w * 0.62, Vector3(0.20, 1.36, 0.22), Vector3(0.62, 0.52, -0.59), 0.80, -0.06, BOTH),
				Frame_.new(w, Vector3(0.22, 1.36, 0.16), Vector3(0.52, 0.48, -0.71), 0.94, -0.08, BOTH),
				Frame_.new(w + 0.06, Vector3(0.02, 1.18, 0.50), Vector3(0.30, 0.0, 0.95), 0.10, 0.16, BOTH),
				Frame_.new(w + 0.14, Vector3(-0.28, 1.06, 0.38), Vector3(-0.92, -0.14, 0.36), -0.62, 0.22, BOTH),
				Frame_.new(w + 0.32, Vector3(-0.32, 1.02, 0.28), Vector3(-0.96, -0.16, -0.22), -0.80, 0.18, BOTH),
				_home(b.time)]
			return [
				Frame_.new(w * 0.62, Vector3(-0.32, 1.38, 0.10), Vector3(-0.56, 0.52, -0.64), -0.84, -0.06, BOTH),
				Frame_.new(w, Vector3(-0.32, 1.38, 0.04), Vector3(-0.44, 0.48, -0.76), -0.98, -0.08, BOTH),
				Frame_.new(w + 0.06, Vector3(-0.14, 1.18, 0.48), Vector3(-0.35, 0.0, 0.94), -0.10, 0.16, BOTH),
				Frame_.new(w + 0.14, Vector3(0.10, 1.06, 0.46), Vector3(0.93, -0.14, 0.34), 0.62, 0.22, BOTH),
				Frame_.new(w + 0.32, Vector3(0.14, 1.02, 0.38), Vector3(0.96, -0.16, -0.22), 0.80, 0.18, BOTH),
				_home(b.time)]
		Knight.Act.LUNGE: return [
			Frame_.new(w * 0.6, Vector3(-0.27, 1.14, 0.06), Vector3(0.10, 0.04, 1.0), -0.66, 0.26, BOTH, 0.14),
			Frame_.new(w, Vector3(-0.27, 1.15, 0.02), Vector3(0.08, 0.03, 1.0), -0.74, 0.30, BOTH, 0.18),
			Frame_.new(w + 0.07, Vector3(-0.06, 1.16, 0.52), Vector3(0.02, 0.0, 1.0), 0.16, 0.34, BOTH, 0.12),
			Frame_.new(w + b.lasts + 0.22, Vector3(-0.06, 1.10, 0.52), Vector3(0.02, -0.08, 1.0), 0.16, 0.38, BOTH, 0.14),
			_home(b.time)]
	return super(a)
