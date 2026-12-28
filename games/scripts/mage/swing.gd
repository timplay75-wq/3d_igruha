class_name Swing
## Удары героя оружием: позы по времени, как у рыцаря (KnightVisual.Frame_). Удар долетает в w.hit_at, поза к этому мигу уже впереди.
## Левая рука: off. У парных кинжалов она бьёт сама, остриё в second.

const F := preload("res://scripts/knight/knight_visual.gd").Frame_

## home: поза, в которую рука вернётся. Кулаки сюда не попадают.
static func frames(w: Weapon, i: int, home: F) -> Array[F]:
	var h := w.hit_at
	var end := w.lasts(i)
	home.t = end
	var out: Array[F] = []
	match w.look:
		"stab", "pair":
			var side := Vector3(0.34, 1.12, 0.10)
			if w.look == "pair" and i == 1: out = [
				F.new(h * 0.55, Vector3(-0.34, 1.10, 0.16), Vector3(0.2, 0.3, 0.9), 0.60, 0.08, Vector3(0.44, 1.32, -0.02)),
				F.new(h, Vector3(-0.42, 1.08, 0.02), Vector3(0.2, 0.3, 0.9), -0.35, 0.24, Vector3(0.05, 1.22, 0.60)),
				F.new(h + 0.06, Vector3(-0.42, 1.08, 0.0), Vector3(0.2, 0.3, 0.9), -0.45, 0.24, Vector3(-0.02, 1.18, 0.58))]
			elif w.look == "pair" and i == 2: out = [
				# оба накрест
				F.new(h * 0.6, Vector3(-0.46, 1.42, 0.02), Vector3(-0.4, 0.7, 0.3), 0.0, -0.16, Vector3(0.46, 1.42, 0.02)),
				F.new(h, Vector3(-0.10, 1.20, 0.58), Vector3(0.25, 0.0, 0.97), 0.0, 0.26, Vector3(0.10, 1.14, 0.58)),
				F.new(h + 0.07, Vector3(0.14, 1.02, 0.46), Vector3(0.80, -0.25, 0.45), 0.0, 0.36, Vector3(-0.16, 0.98, 0.50)),
				F.new(h + 0.18, Vector3(0.14, 1.00, 0.44), Vector3(0.82, -0.28, 0.40), 0.0, 0.34, Vector3(-0.16, 0.96, 0.48))]
			elif i == 1: out = [
				# режет обратно, слева направо
				F.new(h * 0.55, Vector3(0.16, 1.28, 0.26), Vector3(0.80, 0.30, 0.10), 0.60, 0.04, side),
				F.new(h, Vector3(-0.14, 1.20, 0.56), Vector3(0.15, 0.0, 0.98), 0.0, 0.18, side),
				F.new(h + 0.06, Vector3(-0.46, 1.14, 0.34), Vector3(-0.80, 0.0, 0.55), -0.50, 0.18, side)]
			elif i == 2: out = [
				# колет всем телом
				F.new(h * 0.6, Vector3(-0.42, 1.18, -0.20), Vector3(0.12, 0.05, 1.0), -0.80, 0.10, Vector3(0.12, 1.20, 0.42), 0.05),
				F.new(h, Vector3(-0.06, 1.22, 0.62), Vector3(0.02, 0.0, 1.0), 0.50, 0.30, Vector3(0.44, 1.05, -0.18), 0.08),
				F.new(h + 0.16, Vector3(-0.06, 1.20, 0.60), Vector3(0.02, -0.03, 1.0), 0.50, 0.30, Vector3(0.44, 1.05, -0.18), 0.08)]
			else: out = [
				F.new(h * 0.55, Vector3(-0.44, 1.24, -0.04), Vector3(-0.05, 0.25, 0.95), -0.55, 0.04, side),
				F.new(h, Vector3(-0.08, 1.22, 0.60), Vector3(0.12, 0.0, 0.99), 0.35, 0.22, side),
				F.new(h + 0.06, Vector3(0.02, 1.18, 0.56), Vector3(0.40, -0.05, 0.9), 0.42, 0.22, side)]
		"thrust":
			var low := i == 1
			var back := Vector3(-0.42, 1.04 if low else 1.20, -0.26)
			var far := Vector3(-0.12, 1.12 if low else 1.26, 0.60)
			var deep := 0.32 if i == 2 else 0.18
			var up := 0.06 if low else -0.03
			out = [
				F.new(h * 0.6, back, Vector3(0.09, 0.02, 1.0), -0.80 if i == 2 else -0.62, 0.02, Vector3(0.14, 1.18, 0.42), 0.06 if i == 2 else 0.0),
				F.new(h, far, Vector3(0.02, up, 1.0), 0.50, deep, Vector3(0.44, 1.02, -0.14), 0.09 if i == 2 else 0.02),
				F.new(h + (0.16 if i == 2 else 0.08), far + Vector3(-0.01, -0.02, -0.03), Vector3(0.02, up - 0.02, 1.0), 0.46, deep, Vector3(0.44, 1.02, -0.14), 0.09 if i == 2 else 0.02)]
		_:
			var side := Vector3(0.38, 1.02, -0.05)
			if i == 1: out = [
				F.new(h * 0.62, Vector3(0.25, 1.36, 0.12), Vector3(0.68, 0.40, -0.62), 0.80, -0.05, Vector3(0.36, 1.02, 0.0)),
				F.new(h, Vector3(-0.10, 1.20, 0.52), Vector3(0.20, 0.0, 0.98), 0.05, 0.12, side),
				F.new(h + 0.06, Vector3(-0.50, 1.10, 0.30), Vector3(-0.92, -0.10, 0.38), -0.60, 0.16, side),
				F.new(h + 0.13, Vector3(-0.54, 1.07, 0.16), Vector3(-0.96, -0.12, -0.10), -0.70, 0.12, side)]
			elif i == 2: out = [
				F.new(h * 0.62, Vector3(-0.14, 1.78, 0.02), Vector3(0.0, 0.55, -0.84), -0.10, -0.24, Vector3(0.24, 1.40, 0.24)),
				F.new(h, Vector3(-0.06, 1.42, 0.50), Vector3(0.0, 0.28, 0.96), 0.12, 0.14, side, 0.05),
				F.new(h + 0.05, Vector3(-0.05, 0.98, 0.52), Vector3(0.0, -0.40, 0.92), 0.15, 0.42, side, 0.13),
				F.new(h + 0.20, Vector3(-0.05, 0.95, 0.50), Vector3(0.0, -0.44, 0.90), 0.15, 0.42, side, 0.14)]
			else: out = [
				F.new(h * 0.62, Vector3(-0.47, 1.40, -0.10), Vector3(-0.52, 0.44, -0.73), -0.85, -0.05, Vector3(0.14, 1.16, 0.38)),
				F.new(h, Vector3(-0.22, 1.20, 0.50), Vector3(-0.28, 0.0, 0.96), -0.05, 0.12, Vector3(0.30, 1.05, 0.15)),
				F.new(h + 0.06, Vector3(0.20, 1.08, 0.46), Vector3(0.94, -0.10, 0.34), 0.62, 0.16, side),
				F.new(h + 0.13, Vector3(0.25, 1.05, 0.38), Vector3(0.97, -0.12, -0.10), 0.72, 0.12, side)]
	out.append(home)
	return out

## Поза в миг t. from: с какой удар начался.
static func at(list: Array[F], from: F, t: float) -> F:
	var a := from
	a.t = 0.0
	for b in list:
		if t > b.t: a = b; continue
		var k := clampf((t - a.t) / maxf(b.t - a.t, 0.001), 0.0, 1.0)
		if b == list[0] or b == list[-1]: k = smoothstep(0.0, 1.0, k)
		var blade := a.blade.slerp(b.blade, k) if absf(a.blade.dot(b.blade)) < 0.98 else a.blade.lerp(b.blade, k)
		return F.new(t, a.hand.lerp(b.hand, k), blade, lerpf(a.twist, b.twist, k), lerpf(a.bend, b.bend, k), a.off.lerp(b.off, k), lerpf(a.low, b.low, k))
	return list[-1]
