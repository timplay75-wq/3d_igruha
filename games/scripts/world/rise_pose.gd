class_name RisePose
extends SkeletonModifier3D
## Герой лежит, кашляет, садится, встаёт и смотрит на ладонь. В наборе анимаций такого нет, поэтому таз, ноги и руки ведём по ключам сами.
## Корпус и ноги ставит этот модификатор, руки, спину и голову он отдаёт CastPose. Координаты как там: x влево, y вверх, z вперёд, метры.

## Ключи: время; таз y,z; наклон корпуса в градусах (-90 лежит на спине, 0 прямо); левая и правая щиколотки; наклон ступней (минус: носки вверх);
## левая и правая кисти; куда смотрят ладони; спина и голова вперёд; k: насколько это наша поза, а не обычная стойка.
const REST_L := Vector3(0.52, 0.06, -0.62)
const REST_R := Vector3(-0.44, 0.06, -0.95)
const KEYS: Array[Dictionary] = [
	{t = 0.0, hip = Vector2(0.13, -0.35), lean = -88.0, al = Vector3(0.20, 0.10, 0.44), ar = Vector3(-0.15, 0.13, 0.36), foot = Vector2(-62, -55), hl = REST_L, hr = REST_R, pl = Vector3(0, 1, 0), pr = Vector3(0, 1, 0), bend = 0.0, nod = 0.0, k = 1.0},
	{t = 4.5, hip = Vector2(0.13, -0.35), lean = -88.0, al = Vector3(0.20, 0.10, 0.44), ar = Vector3(-0.15, 0.13, 0.36), foot = Vector2(-62, -55), hl = REST_L, hr = REST_R, pl = Vector3(0, 1, 0), pr = Vector3(0, 1, 0), bend = 0.0, nod = 0.0, k = 1.0},
	{t = 5.0, hip = Vector2(0.14, -0.36), lean = -66.0, al = Vector3(0.18, 0.10, 0.36), ar = Vector3(-0.15, 0.10, 0.20), foot = Vector2(-40, -20), hl = Vector3(0.46, 0.05, -0.60), hr = Vector3(-0.10, 0.52, -0.62), pl = Vector3(0, -1, 0), pr = Vector3(0.2, 0.1, -1), bend = 0.55, nod = 0.35, k = 1.0},
	{t = 5.9, hip = Vector2(0.14, -0.36), lean = -60.0, al = Vector3(0.18, 0.10, 0.34), ar = Vector3(-0.15, 0.10, 0.16), foot = Vector2(-36, -10), hl = Vector3(0.44, 0.05, -0.60), hr = Vector3(-0.08, 0.60, -0.58), pl = Vector3(0, -1, 0), pr = Vector3(0.2, 0.1, -1), bend = 0.60, nod = 0.40, k = 1.0},
	{t = 6.9, hip = Vector2(0.16, -0.36), lean = -14.0, al = Vector3(0.18, 0.10, 0.24), ar = Vector3(-0.17, 0.10, 0.12), foot = Vector2(-8, 0), hl = Vector3(0.40, 0.05, -0.52), hr = Vector3(-0.24, 0.52, 0.06), pl = Vector3(0, -1, 0), pr = Vector3(0, -1, 0), bend = 0.45, nod = 0.35, k = 1.0},
	{t = 7.7, hip = Vector2(0.16, -0.35), lean = -8.0, al = Vector3(0.18, 0.10, 0.22), ar = Vector3(-0.17, 0.10, 0.10), foot = Vector2(-4, 0), hl = Vector3(0.38, 0.05, -0.46), hr = Vector3(-0.22, 0.53, 0.06), pl = Vector3(0, -1, 0), pr = Vector3(0, -1, 0), bend = 0.55, nod = 0.45, k = 1.0},
	{t = 8.6, hip = Vector2(0.44, -0.08), lean = 34.0, al = Vector3(0.17, 0.10, 0.20), ar = Vector3(-0.16, 0.16, -0.22), foot = Vector2(0, 42), hl = Vector3(0.20, 0.55, 0.30), hr = Vector3(-0.30, 0.10, 0.36), pl = Vector3(0, -1, 0), pr = Vector3(0, -1, 0), bend = 0.45, nod = 0.10, k = 1.0},
	{t = 9.1, hip = Vector2(0.50, -0.06), lean = 34.0, al = Vector3(0.17, 0.10, 0.18), ar = Vector3(-0.16, 0.15, -0.20), foot = Vector2(0, 38), hl = Vector3(0.20, 0.57, 0.28), hr = Vector3(-0.26, 0.42, 0.30), pl = Vector3(0, -1, 0), pr = Vector3(0, -1, 0), bend = 0.45, nod = 0.0, k = 1.0},
	{t = 10.1, hip = Vector2(0.90, 0.0), lean = 4.0, al = Vector3(0.14, 0.10, 0.06), ar = Vector3(-0.14, 0.10, -0.05), foot = Vector2(0, 0), hl = Vector3(0.27, 0.86, 0.10), hr = Vector3(-0.27, 0.90, 0.14), pl = Vector3(-1, 0, 0), pr = Vector3(1, 0, 0), bend = 0.12, nod = 0.20, k = 0.4},
	{t = 10.9, hip = Vector2(0.93, 0.0), lean = 0.0, al = Vector3(0.14, 0.10, 0.04), ar = Vector3(-0.14, 0.10, -0.04), foot = Vector2(0, 0), hl = Vector3(0.29, 0.84, 0.08), hr = Vector3(-0.13, 1.20, 0.36), pl = Vector3(-1, 0, 0), pr = Vector3(0.1, 1, -0.15), bend = 0.08, nod = 0.42, k = 0.0},
	{t = 13.2, hip = Vector2(0.93, 0.0), lean = 0.0, al = Vector3(0.14, 0.10, 0.04), ar = Vector3(-0.14, 0.10, -0.04), foot = Vector2(0, 0), hl = Vector3(0.29, 0.84, 0.08), hr = Vector3(-0.13, 1.22, 0.36), pl = Vector3(-1, 0, 0), pr = Vector3(0.1, 1, -0.15), bend = 0.05, nod = 0.40, k = 0.0},
]

var t := 0.0
var shiver := 0.0                     ## кашель сотрясает
var _q := {}

## Поза в момент t.
func _now() -> Dictionary:
	var i := 0
	while i < KEYS.size() - 2 and t > KEYS[i + 1].t: i += 1
	var a := KEYS[i]
	var b := KEYS[i + 1]
	var k := smoothstep(0.0, 1.0, clampf((t - a.t) / (b.t - a.t), 0.0, 1.0))
	var out := {}
	for n: String in a: out[n] = lerp(a[n], b[n], k)
	return out

## Руки, спина и голова. Зовёт MageVisual вместо своих поз.
func arms(pose: CastPose, _dt: float) -> void:
	_q = _now()
	pose.twist = 0.0
	pose.sink = 0.0
	pose.bend = _q.bend + shiver * 0.16
	pose.nod = _q.nod + shiver * 0.22
	for a: CastPose.Arm in [pose.left, pose.right]:
		var mine: Vector3 = _q.hl if a.side > 0.0 else _q.hr
		a.pos = mine + Vector3(0, shiver * 0.02, 0)
		a.palm = _q.pl if a.side > 0.0 else _q.pr
		var from := Vector3(a.side * 0.2, _q.hip.x + 0.45, _q.hip.y)
		a.dir = Vector3(-a.side * 0.35, 0.05, 1.0) if t > 10.0 else (mine - from).normalized() + Vector3(0, 0.0, 0.4) if t > 5.95 else Vector3(a.side * 0.4, 0.0, -0.4) if mine.y < 0.2 else Vector3(0.5, 0.75, 0.0)
		a.pole = Vector3(a.side * 0.7, -0.4, -0.8) if t > 5.95 else Vector3(a.side, -0.2, 0.3)
		a.weight = 1.0
		a.curl = 0.12 if t > 10.4 and a.side < 0.0 else 0.35

func _process_modification_with_delta(_delta: float) -> void:
	if _q.is_empty() or _q.k < 0.005: return
	var s := get_skeleton()
	var k: float = _q.k
	var body := CastPose._bone(s, "Body")
	var g := s.get_bone_global_pose(body)
	var to := Transform3D(Basis(Vector3.RIGHT, deg_to_rad(_q.lean)) * g.basis, Vector3(0, _q.hip.x, _q.hip.y))
	var feet := {}
	for side: String in [".L", ".R"]: feet[side] = s.get_bone_global_pose(CastPose._bone(s, "Foot" + side))
	s.set_bone_global_pose(body, g.interpolate_with(to, k))
	for side: String in [".L", ".R"]:
		var left := side == ".L"
		var thigh := CastPose._bone(s, "UpperLeg" + side)
		var shin := CastPose._bone(s, "LowerLeg" + side)
		var foot := CastPose._bone(s, "Foot" + side)
		var was: Transform3D = feet[side]
		var ankle := was.origin.lerp(_q.al if left else _q.ar, k)
		var low := s.get_bone_global_rest(shin).affine_inverse() * s.get_bone_global_rest(foot).origin
		_leg(s, thigh, shin, low, ankle, Vector3(0.12 if left else -0.12, 1.0, 0.55))
		var turn := Basis(Vector3.RIGHT, deg_to_rad(_q.foot.x if left else _q.foot.y)) * s.get_bone_global_rest(foot).basis.orthonormalized()
		s.set_bone_global_pose(foot, Transform3D(Basis(was.basis.orthonormalized().get_rotation_quaternion().slerp(turn.get_rotation_quaternion(), k)), ankle))

## Бедро и голень ложатся так, чтобы щиколотка пришла в точку ankle, а колено смотрело в сторону out.
static func _leg(s: Skeleton3D, thigh: int, shin: int, foot_at: Vector3, ankle: Vector3, out: Vector3) -> void:
	var hip := s.get_bone_global_pose(thigh).origin
	var knee := s.get_bone_global_pose(shin)
	var up := hip.distance_to(knee.origin)
	var low := foot_at.length()
	var d := clampf(ankle.distance_to(hip), absf(up - low) + 0.02, (up + low) * 0.995)
	var n := (ankle - hip).normalized()
	var along := (up * up - low * low + d * d) / (2.0 * d)
	out = (out - n * out.dot(n)).normalized()
	var at := hip + n * along + out * sqrt(maxf(0.0, up * up - along * along))
	CastPose.put(s, thigh, Basis(Quaternion((knee.origin - hip).normalized(), (at - hip).normalized())))
	knee = s.get_bone_global_pose(shin)
	CastPose.put(s, shin, Basis(Quaternion((knee * foot_at - knee.origin).normalized(), (ankle - knee.origin).normalized())))
