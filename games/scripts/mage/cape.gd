class_name MageCape
extends MeshInstance3D
## Плащ героя: сетка точек на верёвочках (Верле). Верх пришит к плечам, остальное летит за движением.

const W := 9
const H := 12
const LENGTH := 1.12
const TOP := 0.38
const BOTTOM := 0.98

var skel: Skeleton3D
var body: Node3D                      ## узел мага, от него берём место и поворот
var mat: ShaderMaterial
## Тело, сквозь которое ткань не проходит: капсулы между костями. Откуда, куда, толщина у начала и у конца, сдвиг вбок и вперёд.
const BODY := [["Hips", "Neck", 0.215, 0.185, 0.07, 0.0], ["Hips", "Neck", 0.215, 0.185, -0.07, 0.0],
	["UpperLeg.L", "LowerLeg.L", 0.155, 0.125, 0.0, 0.0], ["UpperLeg.R", "LowerLeg.R", 0.155, 0.125, 0.0, 0.0], ["LowerLeg.L", "Foot.L", 0.125, 0.10, 0.0, 0.0], ["LowerLeg.R", "Foot.R", 0.125, 0.10, 0.0, 0.0],
	["UpperArm.L", "LowerArm.L", 0.100, 0.095, 0.0, 0.0], ["UpperArm.R", "LowerArm.R", 0.100, 0.095, 0.0, 0.0], ["LowerArm.L", "Wrist.L", 0.090, 0.080, 0.0, 0.0], ["LowerArm.R", "Wrist.R", 0.090, 0.080, 0.0, 0.0]]

var _chest := -1
var _chest_now := Transform3D()        ## грудь после поз рук: корпус в замахе повёрнут, и плащ должен повернуться с ним
var _caps: Array[PackedInt32Array] = []
var _ends := PackedVector3Array()      ## концы капсул в осях скелета
var _p := PackedVector3Array()
var _q := PackedVector3Array()
var _rest_x := PackedFloat32Array()
var _rest_y := LENGTH / (H - 1)
var _uv := PackedVector2Array()
var _idx := PackedInt32Array()
var _am := ArrayMesh.new()
var _t := 0.0
var _left := 0.0
var _root := Transform3D()             ## где маг был, когда плащ считали в прошлый раз

func setup(s: Skeleton3D, b: Node3D, shader: Shader) -> void:
	skel = s; body = b
	_chest = s.find_bone("Chest")
	for q: Array in BODY:
		_caps.append(PackedInt32Array([CastPose._bone(s, q[0]), CastPose._bone(s, q[1])]))
		_ends.append_array([Vector3.ZERO, Vector3.ZERO])
	s.skeleton_updated.connect(_look)
	_look()
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	mat = ShaderMaterial.new(); mat.shader = shader
	mesh = _am
	custom_aabb = AABB(Vector3(-40, -1, -40), Vector3(80, 6, 80))
	for y in H:
		_rest_x.append(lerpf(TOP, BOTTOM, pow(float(y) / (H - 1), 0.8)) / (W - 1))
		for x in W: _uv.append(Vector2(float(x) / (W - 1), float(y) / (H - 1)))
	for y in H - 1:
		for x in W - 1:
			var a := y * W + x
			# диагональ чередуем: складки не выстраиваются в одну сторону
			if (x + y) % 2 == 0: _idx.append_array([a, a + 1, a + W, a + 1, a + W + 1, a + W])
			else: _idx.append_array([a, a + 1, a + W + 1, a, a + W + 1, a + W])
	_p.resize(W * H); _q.resize(W * H)
	snap()
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = _p
	arr[Mesh.ARRAY_TEX_UV] = _uv
	arr[Mesh.ARRAY_INDEX] = _idx
	_am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_FLAG_USE_DYNAMIC_UPDATE)
	_am.surface_set_material(0, mat)

func _pin(x: int, root: Transform3D, chest: Transform3D) -> Vector3:
	var u := float(x) / (W - 1) * 2.0 - 1.0
	# дуга вокруг шеи: по плечам, сзади чуть ниже ворота
	return root * (chest * Vector3(-u * TOP * 0.5, 0.075 - 0.035 * u * u, -0.150 + 0.07 * u * u))

func _chest_pose() -> Transform3D: return _chest_now

## Скелет встал в окончательную позу: запоминаем, где тело.
func _look() -> void:
	var r := skel.get_bone_global_rest(_chest)
	var to := body.global_transform.affine_inverse() * skel.global_transform if skel.is_inside_tree() else Transform3D()      # тело наклоняется в беге и рывке
	var g := to * skel.get_bone_global_pose(_chest)
	_chest_now = Transform3D(g.basis * r.basis.inverse(), g.origin)
	for i in _caps.size():
		var off := _chest_now.basis * Vector3(BODY[i][4], 0, BODY[i][5])
		_ends[i * 2] = to * skel.get_bone_global_pose(_caps[i][0]).origin + off
		_ends[i * 2 + 1] = to * skel.get_bone_global_pose(_caps[i][1]).origin + off

func snap() -> void:
	var root := body.get_global_transform_interpolated() if body.is_inside_tree() else Transform3D()
	_root = root
	var c := _chest_pose()
	for x in W:
		var top := _pin(x, root, c)
		var out := root.basis * Vector3(-(float(x) / (W - 1) * 2.0 - 1.0) * 0.28, 0, -0.10)
		for y in H:
			var f := float(y) / (H - 1)
			_p[y * W + x] = top + Vector3.DOWN * LENGTH * f + out * f
			_q[y * W + x] = _p[y * W + x]

func _process(dt: float) -> void:
	if skel == null or not is_visible_in_tree(): return
	_left += minf(dt, 0.1)               # на редких кадрах плащ не отстаёт от хозяина лентой
	var root := body.get_global_transform_interpolated()
	var chest := _chest_pose()
	if _p[0].distance_to(_pin(0, root, chest)) > 3.0: snap()
	const STEP := 1.0 / 90.0
	# за один кадр рывок уносит мага на полметра. Если дёрнуть плащ сразу туда, он перелетит через голову
	var n := int(_left / STEP)
	_left -= n * STEP
	for i in n: _step(STEP, _root.interpolate_with(root, float(i + 1) / n), chest)
	if n > 0: _root = root
	_draw_mesh()

func _step(h: float, root: Transform3D, chest: Transform3D) -> void:
	_t += h
	var inv := root.affine_inverse()
	var wind := Vector3(0.9, 0, 0.35) * (0.8 + 0.7 * sin(_t * 1.3) + 0.4 * sin(_t * 3.1))
	for y in range(1, H):
		for x in W:
			var i := y * W + x
			var v := _p[i] - _q[i]
			v *= 0.972 / (1.0 + 0.03 * maxf(0.0, v.length() / h - 6.0))      # в рывке воздух держит плащ, иначе он обгонит хозяина
			_q[i] = _p[i]
			var gust := wind * (0.6 + 0.4 * sin(_t * 5.0 + x * 0.9 + y * 0.6))
			_p[i] += v + (Vector3(0, -8.5, 0) + gust) * h * h
	for x in W: _p[x] = _pin(x, root, chest); _q[x] = _p[x]
	for k in 5:
		for y in H:
			for x in W:
				var i := y * W + x
				if x < W - 1: _link(i, i + 1, _rest_x[y], y == 0, y == 0)
				if y < H - 1:
					_link(i, i + W, _rest_y, y == 0, false)
					if x < W - 1 and k == 0: _link(i, i + W + 1, sqrt(_rest_y * _rest_y + _rest_x[y] * _rest_x[y]) * 1.05, y == 0, false)
	_collide(root)

## Выталкивает ткань из тела. Плащ висит за спиной, поэтому всегда назад, даже если быстрый поворот занёс точку вперёд.
func _collide(root: Transform3D) -> void:
	var back := -root.basis.z
	for c in _caps.size():
		var a := root * _ends[c * 2]
		var ab := root * _ends[c * 2 + 1] - a
		var ra: float = BODY[c][2]
		var rb: float = BODY[c][3]
		var ll := maxf(ab.length_squared(), 1e-6)
		var far := maxf(ra, rb)
		var top := maxf(a.y, a.y + ab.y) + far
		var low := minf(a.y, a.y + ab.y) - far
		var torso := c < 2
		for i in range(W, W * H):
			var p := _p[i]
			if p.y > top or p.y < low: continue
			var t := clampf((p - a).dot(ab) / ll, 0.0, 1.0)
			var d := p - a - ab * t
			var r := lerpf(ra, rb, t)
			var behind := d.dot(back)
			if torso and behind < 0.0 and behind > -0.35:
				# оказался перед спиной: возвращаем за неё, а не наружу через живот
				var wide := (d - back * behind).length()
				if wide < r: _p[i] = p + back * (sqrt(r * r - wide * wide) - behind)
				continue
			var l := d.length()
			if l >= r: continue
			var n := d / l if l > 0.001 else back
			if behind < l * 0.3: n = (n + back * 1.2).normalized()
			_p[i] = a + ab * t + n * r
	for i in range(W, W * H):
		if _p[i].y < 0.03: _p[i].y = 0.03; _q[i] = _q[i].lerp(_p[i], 0.4)

func _link(a: int, b: int, rest: float, fa: bool, fb: bool) -> void:
	var d := _p[b] - _p[a]
	var l := d.length()
	if l < 0.0001: return
	var e := d * ((l - rest) / l)
	if fa and fb: return
	if fa: _p[b] -= e
	elif fb: _p[a] += e
	else: _p[a] += e * 0.5; _p[b] -= e * 0.5

## Сетка одна на всю игру, каждый кадр меняются только места точек. Собирать её заново для видеокарты дорого.
func _draw_mesh() -> void: _am.surface_update_vertex_region(0, 0, _p.to_byte_array())
