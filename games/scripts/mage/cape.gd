class_name MageCape
extends MeshInstance3D
## Плащ героя: сетка точек на верёвочках (Верле). Верх пришит к плечам, остальное летит за движением.

const W := 7
const H := 9
const LENGTH := 1.12
const TOP := 0.40
const BOTTOM := 0.98

var skel: Skeleton3D
var body: Node3D                      ## узел мага, от него берём место и поворот
var mat: ShaderMaterial
var _chest := -1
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
	return root * (chest * Vector3(-u * TOP * 0.5, 0.075 - 0.035 * u * u, -0.135 + 0.07 * u * u))

func _chest_pose() -> Transform3D:
	var g := skel.get_bone_global_pose(_chest)
	var r := skel.get_bone_global_rest(_chest)
	return Transform3D(g.basis * r.basis.inverse(), g.origin)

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
	# тело: конус от плеч к ногам, и земля
	for y in range(1, H):
		for x in W:
			var i := y * W + x
			var l := inv * _p[i]
			var r := lerpf(0.36, 0.20, clampf(l.y / 1.4, 0.0, 1.0))
			var f := Vector2(l.x, l.z - 0.02)
			var d := f.length()
			if d < r and l.y < 1.5:
				var o := (f / d if d > 0.001 else Vector2(0, -1))
				if o.y > 0.2: o = Vector2(o.x, -0.3).normalized()
				l.x = o.x * r; l.z = o.y * r + 0.02
				_p[i] = root * l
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
