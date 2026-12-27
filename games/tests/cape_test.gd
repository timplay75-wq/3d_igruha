extends Node3D
## Плащ не застревает в теле: герой бегает, рвётся, крутится и колдует, а мы считаем точки спины и ног, которые вылезли сквозь ткань.
## godot --headless --path . res://tests/cape_test.tscn [-- worn=cape,plate]
const HERO := preload("res://scenes/mage_hero.tscn")
const ALLOWED := 0.004                ## доля точек, больше которой плащ заметно протыкается

var m: Mage
var v: MageVisual
var bad := 0
var where := PackedVector3Array()     ## где вылезло, для отладки
var stuck := 0                       ## сколько раз кость руки торчала сквозь ткань
var points: Array[Array] = []           ## точки тела: место, кости, веса
var bones: Array[Transform3D] = []

func _ready() -> void:
	Fx.world = self
	var o := {worn = "cape,plate"}
	for a in OS.get_cmdline_user_args(): o[a.split("=")[0]] = a.split("=")[1]
	Wardrobe.worn = {look = "guy"}
	for id in (o.worn as String).split(","): Wardrobe.worn[Wardrobe.THINGS[id].place] = id
	m = HERO.instantiate() as Mage
	add_child(m)
	m.reset(Vector3.ZERO, Vector3(0, 0, 100))
	m.set_physics_process(false)
	m.control = true
	v = m.visual()
	v.set_process(false); v.set_physics_process(false); v.cape.set_process(false)
	v.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	m.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	v.tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_gather()
	v.skel.skeleton_updated.connect(func() -> void: for i in bones.size(): bones[i] = v.skel.get_bone_global_pose(i))
	var spent := 0
	for what: Array in [["стоит", 0.0, 0.0, Mage.Act.NONE], ["бежит вперёд", 1.0, 0.0, Mage.Act.NONE], ["бежит назад", -1.0, 0.0, Mage.Act.NONE], ["бежит и крутится", 1.0, 5.0, Mage.Act.NONE],
			["крутится туда и обратно", 0.0, 9.0, Mage.Act.NONE], ["рывок", 3.5, 0.0, Mage.Act.DASH], ["рывок назад", -3.5, 0.0, Mage.Act.DASH], ["копит фаербол", 0.0, 0.0, Mage.Act.CHARGE], ["взмах", 0.0, 0.0, Mage.Act.SWEEP], ["волна", 0.0, 2.0, Mage.Act.WAVE]]:
		m.reset(Vector3.ZERO, Vector3(0, 0, 100)); v.reset(); v.cape.snap()
		m.act = Mage.Act.NONE
		stuck = 0
		var hits := 0; var seen := 0; var worst := 0
		for i in 90:
			var on := i > 20
			m.act = what[3] if on and fmod(i, 60.0) > 20 else Mage.Act.NONE
			m.act_time = fmod(i, 60.0) / 60.0; m.charge = m.act_time
			m.yaw += what[2] / 60.0 * (1.0 if i % 60 < 30 or what[1] != 0.0 else -1.0)
			m.velocity = m.facing() * Balance.SPEED * float(what[1]) if on else Vector3.ZERO
			m.position += m.velocity / 60.0
			v.rotation.y = m.yaw
			v.tree.advance(1.0 / 60.0); v._process(1.0 / 60.0)
			await get_tree().process_frame
			var t := Time.get_ticks_usec()
			v.cape._process(1.0 / 60.0)
			spent += Time.get_ticks_usec() - t
			if i > 20 and i % 7 == 0:
				var q := _poke()
				hits += q.x; seen += q.y; worst = maxi(worst, q.x)
		var arms_ok := stuck <= 2
		if not arms_ok: bad += 1
		var share := float(hits) / maxi(1, seen)
		if share > ALLOWED: bad += 1
		print("  %s   %s: наружу %.2f%%, в худший миг %d точек, рука сквозь плащ %d раз" % ["да " if share <= ALLOWED and arms_ok else "НЕТ", what[0], share * 100.0, worst, stuck])
	if not where.is_empty():
		var box := AABB(where[0], Vector3.ZERO)
		for w in where: box = box.expand(w)
		print("вылезало в пределах ", box)
		for w in range(0, where.size(), maxi(1, where.size() / 12)): print("     ", where[w].snapped(Vector3.ONE * 0.01))
	print("плащ считается %.2f мс на кадр" % (spent / 900.0 / 1000.0))
	print("итог: нет %d" % bad)
	get_tree().quit(1 if bad else 0)

## Берёт каждую третью грань одежды: место в позе покоя уже умножено на привязку к своей кости.
func _gather() -> void:
	bones.resize(v.skel.get_bone_count())
	for part in v.parts:
		if not part.visible or part.skin == null or part.name == "Mantle": continue
		var arr := part.mesh.surface_get_arrays(0)
		var pts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var per: int = (arr[Mesh.ARRAY_BONES] as PackedInt32Array).size() / pts.size()
		for k in range(0, pts.size(), 9):
			var one := []
			for j in per:
				var w: float = arr[Mesh.ARRAY_WEIGHTS][k * per + j]
				if w < 0.01: continue
				var bind: int = arr[Mesh.ARRAY_BONES][k * per + j]
				var bone := part.skin.get_bind_bone(bind)
				if bone < 0: bone = v.skel.find_bone(part.skin.get_bind_name(bind))
				one.append([bone, w, part.skin.get_bind_pose(bind) * pts[k]])
			points.append(one)

## Сколько точек тела снаружи ткани и сколько проверили. Отрезок от оси тела до точки не должен пересекать плащ.
func _poke() -> Vector2i:
	var out := Vector2i.ZERO
	var c := v.cape
	var inv := v.global_transform.affine_inverse()
	var p := PackedVector3Array()
	for q in c._p: p.append(inv * q)
	var to := inv * v.skel.global_transform
	for side in ["L", "R"]:
		var j := []
		for n in ["UpperArm.", "LowerArm.", "Wrist."]: j.append(to * bones[CastPose._bone(v.skel, n + side)].origin)
		for f in range(0, c._idx.size(), 3):
			for k in 2:
				if Geometry3D.segment_intersects_triangle(j[k], j[k + 1], p[c._idx[f]], p[c._idx[f + 1]], p[c._idx[f + 2]]) != null: stuck += 1
	for one in points:
		var b := Vector3.ZERO
		for q: Array in one: b += bones[q[0]] * (q[2] as Vector3) * (q[1] as float)
		b = to * b
		if b.y > 1.38 or b.y < 0.35 or absf(b.x) > 0.2 or b.z > -0.02: continue
		out.y += 1
		var from := Vector3(b.x * 0.4, b.y, 0.12)
		for f in range(0, c._idx.size(), 3):
			if Geometry3D.segment_intersects_triangle(from, b, p[c._idx[f]], p[c._idx[f + 1]], p[c._idx[f + 2]]) != null: out.x += 1; where.append(b); break
	return out
