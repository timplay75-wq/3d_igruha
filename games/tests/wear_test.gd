extends Node
## Одежда и вещи героя, облик магов: всё надевается, снимается и держится на своём месте. Картинки нет.
## godot --headless --fixed-fps 60 --path . res://tests/wear_test.tscn
var good := 0; var bad := 0; var duel: Duel; var v: MageVisual

func check(what: String, ok: bool) -> void:
	if ok: good += 1
	else: bad += 1
	print("  %s   %s" % ["да " if ok else "НЕТ", what])

func _ready() -> void:
	var saved := FileAccess.get_file_as_bytes(Story.file("wardrobe")) if FileAccess.file_exists(Story.file("wardrobe")) else PackedByteArray()
	var before := Wardrobe.worn.duplicate()
	duel = (load("res://scenes/duel.tscn") as PackedScene).instantiate() as Duel
	add_child(duel)
	await _wait(3)
	v = duel.hero.visual()
	print("по одной вещи")
	for id: String in Wardrobe.THINGS:
		await _wear([id])
		check("%s: %s" % [Wardrobe.PLACES[Wardrobe.THINGS[id].place], Wardrobe.THINGS[id].title], _on(id) and _hung() == (2 if Wardrobe.THINGS[id].has("pair") else 1 if Wardrobe.THINGS[id].has("file") else 0))
	print("вместе")
	await _wear(["helmet", "pauldrons", "plate", "cape_red", "bracers", "sword", "shield"])
	check("полный доспех, меч и щит", ["helmet", "pauldrons", "plate", "bracers", "sword", "shield"].all(_on) and v.cape != null and _hung() == 2)
	check("накидка плаща не лезет под наплечники", not _part("Mantle").visible)
	check("лишнего не видно", not _part("Hat").visible and not _part("Rings").visible and not _part("ManaRings").visible)
	await _wear(["elder", "staff"])
	check("облик сменился прямо в игре, посох остался в руке", v.model_scene.resource_path.ends_with("mage_hero.glb") and _hung() == 1 and v.pose != null)
	await _wear([])
	check("вернулся обычный герой, руки пустые", v.model_scene.resource_path.ends_with("hero.glb") and not v.model_scene.resource_path.ends_with("mage_hero.glb") and _hung() == 0 and v.cape == null)
	await _wear(["helmet"])
	check("под шлемом волос не видно", not _part("Hair").visible and not _part("HairTop").visible)
	await _wear(["hat"])
	check("под шляпой видны виски, макушки нет", _part("Hair").visible and not _part("HairTop").visible)
	print("рукоять в кулаке")
	for id: String in Wardrobe.of("right"):
		await _wear([id])
		duel.hero.control = true
		for i in 40: v._process(1.0 / 60.0)
		var gap := [0.0]
		var look := func() -> void: gap[0] = _loose()
		v.skel.skeleton_updated.connect(look)
		await _wait(2)
		v.skel.skeleton_updated.disconnect(look)
		check("%s: от пальцев до оси рукояти %.1f см" % [Wardrobe.THINGS[id].title, gap[0] * 100.0], gap[0] > 0.005 and gap[0] < 0.045)
	print("файл")
	Wardrobe.put("staff_orb"); Wardrobe.put("elder"); Wardrobe.take("look"); Wardrobe.put("cape"); Wardrobe.take("back")
	check("запомнил надетое и забыл снятое", Wardrobe._load() == {look = "guy", right = "staff_orb"})
	print("с вещами во всех движениях")
	for what: Array in [["sword", "shield"], ["staff", "book"], ["greatsword"]]:
		await _wear(what + ["cape"])
		var steady := true
		for act: int in Mage.Act.values():
			if act == Mage.Act.DEAD: continue
			duel.hero.act = act as Mage.Act
			for i in 4:
				duel.hero.act_time = i * 0.1; v._process(1.0 / 60.0)
				steady = steady and _near()
			await _wait(1)
		duel.hero.act = Mage.Act.NONE
		check("%s: руки и вещи не улетают" % Wardrobe.THINGS[what[0]].title, steady)
	print("маги врага")
	for men: bool in [true, false]:
		Balance.MAGE_MEN = men
		for school in AILevel.SCHOOLS.size():
			var at := duel.foe if duel.foe else null
			if at == null: break
			for level in [1, 3]: at.visual().dress(AILevel.get_level(level, school as AILevel.School)); await _wait(1)
			var path: String = at.visual().model_scene.resource_path.get_file()
			check("%s, %s: %s" % ["мужчины" if men else "прежние", AILevel.SCHOOLS[school].to_lower(), path], path == ({0: "mage_fire.glb", 1: "mage_wind.glb", 3: "mage_ice.glb", 4: "mage_wind.glb"}.get(school, path) if men else "mage_enemy.glb"))
	Balance.MAGE_MEN = true
	Wardrobe.worn = before
	if saved.is_empty(): DirAccess.remove_absolute(ProjectSettings.globalize_path(Story.file("wardrobe")))
	else: FileAccess.open(Story.file("wardrobe"), FileAccess.WRITE).store_buffer(saved)
	print("итог: да %d, нет %d" % [good, bad])
	get_tree().quit(1 if bad > 0 else 0)

func _wait(n: int) -> void: for i in n: await get_tree().process_frame

func _wear(ids: Array) -> void:
	Wardrobe.worn = {look = "guy"}
	for id: String in ids: Wardrobe.worn[Wardrobe.THINGS[id].place] = id
	v.wear()
	await _wait(2)

func _part(what: String) -> MeshInstance3D:
	for p in v.parts: if p.name == what: return p
	return null

func _on(id: String) -> bool:
	var q: Dictionary = Wardrobe.THINGS[id]
	if q.has("model"): return v.model_scene.resource_path == q.model
	if q.has("mesh") and not (_part(q.mesh) and _part(q.mesh).visible): return false
	if q.has("cloth") and v.cape == null: return false
	return not q.has("file") or v._worn.any(func(n: Node) -> bool: return is_instance_valid(n) and n.is_inside_tree() and n.name.length() > 0 and n is BoneAttachment3D)

## Сколько вещей сейчас висит на руках.
func _hung() -> int: return v.skel.get_children().filter(func(n: Node) -> bool: return n is BoneAttachment3D and not n.is_queued_for_deletion() and v._worn.has(n)).size()

## Самое большое расстояние от средних суставов пальцев до оси рукояти: кулак обхватил её или держит воздух.
func _loose() -> float:
	var thing := v._worn[0].get_child(0) as Node3D
	var axis := (v.skel.global_transform.affine_inverse() * thing.global_transform).orthonormalized()
	var worst := 0.0
	for f: String in ["Index3.R", "Middle3.R", "Ring3.R", "Pinky3.R"]:
		var p := axis.affine_inverse() * v.skel.get_bone_global_pose(CastPose._bone(v.skel, f)).origin
		worst = maxf(worst, Vector2(p.x, p.z).length())
	return worst

func _near() -> bool:
	return v._worn.all(func(n: Node3D) -> bool:
		var d := n.global_position.distance_to(duel.hero.global_position + Vector3.UP)
		return is_finite(d) and d < 1.6)
