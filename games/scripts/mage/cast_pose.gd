class_name CastPose
extends SkeletonModifier3D
## Позы рук для магии поверх обычной анимации ходьбы.
## В бесплатном наборе анимаций нет ни одного заклинания, поэтому руки ставим сами: для каждой руки
## говорим, где кисть, куда смотрят пальцы и ладонь, а плечо и локоть считаются по двум костям (IK).
## Координаты в пространстве мага: x влево, y вверх, z вперёд, метры.

const FOLLOW := 0.35                  ## какую часть поворота ног подхватывает грудь; голова не подхватывает
const FINGER: Array[float] = [0.0, 1.35, 1.75, 1.0]     ## насколько сгибается каждая кость пальца в полном кулаке, радианы
const THUMB: Array[float] = [0.35, 0.50, 0.60]
const THUMB_AXIS := Vector3(0.48, 0.87, 0.08)               ## большой палец заходит под ладонь и к остальным

class Arm:
	var side := 1.0               ## 1 левая, -1 правая
	var upper := -1
	var lower := -1
	var wrist := -1
	var fingers: Array[int] = []
	var thumb: Array[int] = []
	var len_u := 0.2
	var len_l := 0.25
	# куда хотим
	var pos := Vector3(0.24, 1.1, 0.3)
	var dir := Vector3(0, 0.3, 1)     ## куда смотрят пальцы
	var palm := Vector3(0, -1, 0)     ## куда смотрит ладонь
	var pole := Vector3(0.5, -1, -0.4) ## куда торчит локоть
	var weight := 0.0
	var curl := 0.25                  ## 0 ладонь раскрыта, 1 кулак
	var hand := Vector3(0, 1.1, 0.3)  ## где кисть оказалась на деле (в пространстве мага)
	var turned := Transform3D()       ## и как она повернулась
	# из позы покоя
	var rest_u := Basis()
	var rest_l := Basis()
	var rest_w := Basis()

var left := Arm.new()
var right := Arm.new()
var twist := 0.0                      ## поворот корпуса, радианы
var bend := 0.0                       ## наклон корпуса вперёд
var nod := 0.0                        ## наклон головы вперёд
var sink := 0.0                       ## насколько присел, метры
var stride := 0.0                     ## куда повёрнуты таз и ноги, пока грудь смотрит на цель, радианы
var _roots: Array[int] = []           ## кости без родителя: вместе с ними поворачивается весь низ
var _spine: Array[int] = []
var _head := -1
var _body := -1
var _legs: Array[Array] = []          ## для каждой ноги: бедро, голень, ступня и где у голени щиколотка

func bind() -> void:
	var s := get_skeleton()
	for a: Arm in [left, right]:
		a.side = 1.0 if a == left else -1.0
		var t := ".L" if a == left else ".R"
		a.upper = _bone(s, "UpperArm" + t)
		a.lower = _bone(s, "LowerArm" + t)
		a.wrist = _bone(s, "Wrist" + t)
		for f: String in ["Index", "Middle", "Ring", "Pinky"]:
			# первая кость каждого пальца лежит внутри ладони, сами пальцы начинаются со второй
			for i in [1, 2, 3, 4]: a.fingers.append(_bone(s, f + str(i) + t))
		for i in [1, 2, 3]: a.thumb.append(_bone(s, "Thumb" + str(i) + t))
		var u := s.get_bone_global_rest(a.upper)
		var l := s.get_bone_global_rest(a.lower)
		var w := s.get_bone_global_rest(a.wrist)
		a.len_u = u.origin.distance_to(l.origin)
		a.len_l = l.origin.distance_to(w.origin)
		var out := Vector3(a.side, 0, 0)
		# в позе покоя рука вытянута в сторону, ладонь вниз, локоть назад
		a.rest_u = _frame(out, Vector3.BACK * -1.0).inverse() * u.basis.orthonormalized()
		a.rest_l = _frame(out, Vector3.BACK * -1.0).inverse() * l.basis.orthonormalized()
		a.rest_w = _frame(out, Vector3.DOWN).inverse() * w.basis.orthonormalized()
	for n: String in ["Abdomen", "Torso", "Chest"]: _spine.append(_bone(s, n))
	_roots.assign(s.get_parentless_bones())
	_head = _bone(s, "Head")
	_body = _bone(s, "Body")
	for t: String in [".L", ".R"]:
		var l := [_bone(s, "UpperLeg" + t), _bone(s, "LowerLeg" + t), _bone(s, "Foot" + t)]
		if _body >= 0 and l.min() >= 0: _legs.append(l + [s.get_bone_global_rest(l[1]).affine_inverse() * s.get_bone_global_rest(l[2]).origin])

## Имена костей при импорте теряют точку: "UpperArm.L" становится "UpperArm_L".
static func _bone(s: Skeleton3D, n: String) -> int:
	var i := s.find_bone(n)
	return i if i >= 0 else s.find_bone(n.replace(".", "_"))

## Базис, у которого x вдоль a, а y как можно ближе к b.
static func _frame(a: Vector3, b: Vector3) -> Basis:
	var x := a.normalized()
	var y := b - x * b.dot(x)
	if y.length_squared() < 1e-6: y = x.cross(Vector3(0.31, 0.77, 0.55))
	y = y.normalized()
	return Basis(x, y, x.cross(y))

func _process_modification_with_delta(_delta: float) -> void:
	var s := get_skeleton()
	if s == null or left.upper < 0: return
	if absf(stride) > 0.001: _stride(s)
	if sink > 0.005: _crouch(s)
	if absf(twist) + absf(bend) > 0.001:
		var q := Quaternion(Vector3.UP, twist / 3.0) * Quaternion(Vector3.RIGHT, bend / 3.0)
		for b in _spine: _turn_bone(s, b, q)
		_turn_bone(s, _head, Quaternion(Vector3.UP, -twist * 0.8) * Quaternion(Vector3.RIGHT, nod - bend * 0.6))
	elif absf(nod) > 0.001: _turn_bone(s, _head, Quaternion(Vector3.RIGHT, nod))
	for a: Arm in [left, right]:
		if a.weight > 0.002: _solve(s, a)
		a.turned = s.get_bone_global_pose(a.wrist)
		a.hand = a.turned.origin

## Поворачивает низ тела по ходу бега, а грудь и голову возвращает к цели.
func _stride(s: Skeleton3D) -> void:
	var at := s.get_bone_global_rest(_body).origin if _body >= 0 else Vector3.ZERO
	var turn := Transform3D(Basis(Vector3.UP, stride), at) * Transform3D(Basis(), -at)
	for b in _roots: s.set_bone_global_pose(b, turn * s.get_bone_global_pose(b))
	for b in _spine: _turn_bone(s, b, Quaternion(Vector3.UP, -stride * (1.0 - FOLLOW) / _spine.size()))
	_turn_bone(s, _head, Quaternion(Vector3.UP, -stride * FOLLOW))

## Таз уходит вниз и чуть назад, ступни остаются где были, колени сгибаются вперёд.
func _crouch(s: Skeleton3D) -> void:
	if _legs.is_empty(): return
	var g := s.get_bone_global_pose(_body)
	g.origin += Vector3(0, -sink, -sink * 0.3)
	s.set_bone_global_pose(_body, g)
	for l: Array in _legs:
		var hip := s.get_bone_global_pose(l[0]).origin
		var knee := s.get_bone_global_pose(l[1])
		var ankle := s.get_bone_global_pose(l[2]).origin
		var up := hip.distance_to(knee.origin)
		var low: float = (l[3] as Vector3).length()
		var n := (ankle - hip).normalized()
		var d := clampf(ankle.distance_to(hip), absf(up - low) + 0.02, (up + low) * 0.995)
		var along := (up * up - low * low + d * d) / (2.0 * d)
		var out := Vector3((1.0 if l == _legs[0] else -1.0) * 0.25, 0, 1).rotated(Vector3.UP, stride)
		out = (out - n * out.dot(n)).normalized()
		var at := hip + n * along + out * sqrt(maxf(0.0, up * up - along * along))
		_turn_bone(s, l[0], Quaternion((knee.origin - hip).normalized(), (at - hip).normalized()))
		knee = s.get_bone_global_pose(l[1])
		_turn_bone(s, l[1], Quaternion((knee * (l[3] as Vector3) - knee.origin).normalized(), (ankle - knee.origin).normalized()))

func _turn_bone(s: Skeleton3D, b: int, q: Quaternion) -> void: put(s, b, Basis(q))

## Поворачивает кость вокруг её начала, оси общие для всего тела.
static func put(s: Skeleton3D, b: int, turn: Basis) -> void:
	var g := s.get_bone_global_pose(b)
	g.basis = turn * g.basis
	s.set_bone_global_pose(b, g)

func _solve(s: Skeleton3D, a: Arm) -> void:
	var up := s.get_bone_global_pose(a.upper)
	var parent := s.get_bone_global_pose(s.get_bone_parent(a.upper)).basis.orthonormalized()
	var from := up.origin
	var to := a.pos - from
	var reach := (a.len_u + a.len_l) * 0.995
	var d := clampf(to.length(), absf(a.len_u - a.len_l) + 0.02, reach)
	var n := to.normalized()
	var p := a.pole - n * a.pole.dot(n)
	p = p.normalized() if p.length_squared() > 1e-6 else Vector3.DOWN
	var along := (a.len_u * a.len_u - a.len_l * a.len_l + d * d) / (2.0 * d)
	var h := sqrt(maxf(0.0, a.len_u * a.len_u - along * along))
	var elbow := n * along + p * h
	var hand := n * d
	var bu := _frame(elbow, p) * a.rest_u
	# предплечье доворачиваем наполовину вслед за кистью, чтобы запястье не перекручивалось
	var fore := hand - elbow
	var tip := a.dir.normalized().cross(a.palm.normalized()) * a.side
	var fx := fore.normalized()
	var tp := tip - fx * tip.dot(fx)
	var pp := (p - fx * p.dot(fx)).normalized()
	if tp.length_squared() > 1e-4 and tp.normalized().dot(pp) > -0.95: pp = pp.slerp(tp.normalized(), 0.5)
	var bl := _frame(fore, pp) * a.rest_l
	var bw := _frame(a.dir, a.palm) * a.rest_w
	var k := smoothstep(0.0, 1.0, clampf(a.weight, 0.0, 1.0))
	_mix(s, a.upper, parent, bu, k)
	_mix(s, a.lower, s.get_bone_global_pose(a.upper).basis.orthonormalized(), bl, k)
	_mix(s, a.wrist, s.get_bone_global_pose(a.lower).basis.orthonormalized(), bw, k)
	for i in a.fingers.size(): _curl(s, a.fingers[i], Vector3(0, 0, -a.side), a.curl * FINGER[i % 4], k)
	# большой палец ложится поверх остальных, только когда кулак почти сжат
	for i in a.thumb.size(): _curl(s, a.thumb[i], THUMB_AXIS * Vector3(1, a.side, a.side), smoothstep(0.3, 1.0, a.curl) * THUMB[i], k)

## Сгибает кость от позы покоя вокруг оси, заданной в осях всего тела.
func _curl(s: Skeleton3D, b: int, axis: Vector3, angle: float, k: float) -> void:
	if b < 0: return
	var at := (s.get_bone_global_rest(b).basis.orthonormalized().inverse() * axis).normalized()
	var want := s.get_bone_rest(b).basis.get_rotation_quaternion() * Quaternion(at, angle)
	s.set_bone_pose_rotation(b, s.get_bone_pose_rotation(b).slerp(want, k))

func _mix(s: Skeleton3D, b: int, parent: Basis, want: Basis, k: float) -> void:
	var local := (parent.inverse() * want).get_rotation_quaternion()
	s.set_bone_pose_rotation(b, s.get_bone_pose_rotation(b).slerp(local, k))
