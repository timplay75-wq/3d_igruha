class_name HexDome
## Строит пузырь щита из шестиугольников: берём разбитый икосаэдр и вокруг каждой вершины собираем ячейку.

static var _cached: ArrayMesh

static func get_mesh() -> ArrayMesh:
	if _cached == null: _cached = _build(2)
	return _cached

static func _build(sub: int) -> ArrayMesh:
	var g := (1.0 + sqrt(5.0)) / 2.0
	var v: Array[Vector3] = []
	for p: Vector3 in [Vector3(-1, g, 0), Vector3(1, g, 0), Vector3(-1, -g, 0), Vector3(1, -g, 0), Vector3(0, -1, g), Vector3(0, 1, g), Vector3(0, -1, -g), Vector3(0, 1, -g), Vector3(g, 0, -1), Vector3(g, 0, 1), Vector3(-g, 0, -1), Vector3(-g, 0, 1)]: v.append(p.normalized())
	var f: Array = [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8], [3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]]
	for k in sub:
		var mid := {}
		var nf: Array = []
		for t: Array in f:
			var m: Array[int] = []
			for e in 3:
				var a: int = t[e]
				var b: int = t[(e + 1) % 3]
				var key := Vector2i(mini(a, b), maxi(a, b))
				if not mid.has(key):
					mid[key] = v.size()
					v.append(((v[a] + v[b]) * 0.5).normalized())
				m.append(mid[key])
			nf.append_array([[t[0], m[0], m[2]], [t[1], m[1], m[0]], [t[2], m[2], m[1]], [m[0], m[1], m[2]]])
		f = nf
	var around: Array = []
	for i in v.size(): around.append([])
	for t: Array in f:
		var c := (v[t[0]] + v[t[1]] + v[t[2]]).normalized()
		for i in 3: around[t[i]].append(c)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in v.size():
		var n := v[i]
		var x := n.cross(Vector3(0.13, 0.9, 0.41)).normalized()
		var y := n.cross(x)
		var ring: Array = around[i]
		ring.sort_custom(func(a: Vector3, b: Vector3) -> bool: return atan2(a.dot(y), a.dot(x)) < atan2(b.dot(y), b.dot(x)))
		var col := Color(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, n.z * 0.5 + 0.5, rng.randf())
		for k in ring.size():
			for q: Array in [[n, 1.0], [ring[k], 0.0], [ring[(k + 1) % ring.size()], 0.0]]:
				st.set_color(col)
				st.set_normal(n)
				st.set_uv(Vector2(q[1], 0.0))
				st.add_vertex(q[0])
	return st.commit()
