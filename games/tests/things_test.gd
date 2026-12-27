extends "res://tests/bench.gd"
## Вещи на аванпосте: что ломается, что взрывается, как потом ходят по этому месту и всё ли возвращается к новому бою. Без картинки:
## godot --headless --fixed-fps 120 --path . res://tests/things_test.tscn
var o: Outpost; var men: Array[Knight] = []; var took := {}
func at(x: float, z: float) -> Vector3: return Vector3(x, 0, z)
func body(m: Fighter, id: String) -> Fighter:
	var c := CollisionShape3D.new(); var s := CapsuleShape3D.new(); s.radius = Balance.BODY_RADIUS; s.height = 1.8; c.shape = s; c.position.y = 0.92; m.add_child(c); m.name = id; add_child(m); return m
func thing(id: String) -> Things.Thing: return o.things.all.filter(func(t: Things.Thing) -> bool: return t.id == id)[0]
func gone() -> Array: return o.things.all.filter(func(t: Things.Thing) -> bool: return t.gone).map(func(t: Things.Thing) -> String: return t.id)
func stand(m: Fighter, p: Vector3, look: Vector3) -> void: m.appear(true); m.reset(p, look); m.control = true
func anew() -> void:
	for g: String in ["projectiles", "pillars", "vortexes", "rifts"]: for n in get_tree().get_nodes_in_group(g): n.remove_from_group(g); n.queue_free()
	act = ""; took.clear(); o.restart()
	for m: Fighter in men + [f]: m.control = false; m.appear(false)
	await get_tree().physics_frame
func _ready() -> void:
	Rules.use("new")
	o = Maps.build("outpost") as Outpost; add_child(o)
	h = body(Mage.new(), "Герой") as Mage; h.is_player = true; f = body(Mage.new(), "Маг") as Mage
	for i in 3: men.append(body(Knight.new(), "Рыцарь%d" % (i + 1)) as Knight)
	o.hero = h; f.set_brain(Brain.new()); for k in men: k.set_brain(Brain.new()); k.hurt.connect(func(x: Hit, d: float) -> void: took[k.name] = took.get(k.name, 0.0) + d; took.kind = Hit.Kind.keys()[x.kind])
	h.hurt.connect(func(_x: Hit, d: float) -> void: took["герой"] = took.get("герой", 0.0) + d)
	var hh := Hands.new(); hh.does = func(it: Intent) -> void: it.aim = turn; it.ground = Place.flat(turn); if act != "": it.set(act, true)
	h.set_brain(hh); h.endless_mana = true
	for i in 3: await get_tree().physics_frame
	_grid(); _bits()
	await _break(); await _barrel()
	finish()
# ---------------------------------------------------------------- сетка после поломки
func _grid() -> void:
	var free := o._free.duplicate(); var near := o._near.duplicate(); var worst := 0
	check("вещей %d, твёрдых %d" % [o.things.all.size(), o._stuff.size()], o.things.all.size() == 28 or o.things.all.size() > 24)
	for id: String in ["Crate_1", "Crate_2", "Table_mage", "Barrel_3", "Boom_5", "Shelf_3", "Crate_5"]:
		var t0 := Time.get_ticks_usec(); o.opened(thing(id).shape); worst = maxi(worst, Time.get_ticks_usec() - t0)
	var f2 := o._free.duplicate(); var n2 := o._near.duplicate(); var solid := PackedByteArray()
	for c in Outpost.WIDE * Outpost.LONG: solid.append(int(o._map.is_point_solid(Vector2i(c % Outpost.WIDE, c / Outpost.WIDE))))
	# то же самое, но всё с начала
	o._free.fill(Outpost.SEES)
	for c in o.find_children("*", "CollisionShape3D", true, false): if not o._lost.has(c): var foot := o._footprint(c); if not foot.is_empty(): o._stamp(o._free, foot, Outpost.NEAR)
	o._near = o._flood(o._free)
	var bad := 0; var ways := 0; var walls := 0
	for c in f2.size():
		if absf(f2[c] - o._free[c]) > 0.001: bad += 1
		if (n2[c] == c) != (o._near[c] == c): ways += 1
		if (solid[c] == 0) != (n2[c] == c): walls += 1
	check("после поломок сетка та же, что посчитанная заново: расхождений %d, %d, %d; дольше всего %d мкс" % [bad, ways, walls, worst], bad == 0 and ways == 0 and walls == 0 and worst < 12000)
	check("на месте стола мага теперь ходят", n2[o._index(o._id(at(0, -20.5)))] == o._index(o._id(at(0, -20.5))) and near[o._index(o._id(at(0, -20.5)))] != o._index(o._id(at(0, -20.5))))
	o._free = f2; o._near = n2; o.restart(); bad = 0
	for c in f2.size(): if absf(o._free[c] - free[c]) > 0.001 or (o._near[c] == c) != (near[c] == c): bad += 1
	check("новый бой: сетка как в начале, расхождений %d" % bad, bad == 0)
# ---------------------------------------------------------------- куски
func _bits() -> void:
	for id: String in ["Crate_1", "Barrel_1", "Boom_1", "Table_mage", "Table_yard", "Bench_1", "Shelf_1", "Rack_1", "Chair_1"]:
		var t := thing(id); var t0 := Time.get_ticks_usec(); var s := Things.shards(t.mesh.mesh, Things.BITS[t.kind]); var us := Time.get_ticks_usec() - t0
		var tri := s.reduce(func(n: int, q: Dictionary) -> int: return n + (q.mesh as ArrayMesh).surface_get_array_len(0) / 3, 0) as int
		var all := (t.mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		check("%s: кусков %d, треугольников %d из %d, %d мс" % [id, s.size(), tri, all, us / 1000], s.size() > 2 and s.size() <= Things.BITS[t.kind] and tri > all * 0.6)
# ---------------------------------------------------------------- поломки
func _shoot(k: Projectile.Kind, from: Vector3, to: Vector3, c := 1.0) -> void:
	stand(h, from, to); turn = to + Vector3.UP * Balance.CHEST; await wait(0.3)
	Projectile.spawn(h, k, c); await wait(1.0)
func _break() -> void:
	await anew(); var n := 0
	while n < 6 and not thing("Crate_4").gone: await _shoot(Projectile.Kind.BOLT, at(4.0, 1.0), thing("Crate_4").at); n += 1
	check("ящик держит снарядов: %d" % n, n == 3)
	await anew(); n = 0
	while n < 6 and not thing("Crate_4").gone: await _shoot(Projectile.Kind.BLADE, at(4.0, 1.0), thing("Crate_4").at); n += 1
	check("разрезов: %d" % n, n == 2)
	await anew(); await _shoot(Projectile.Kind.FIREBALL, at(4.0, 1.2), at(8.1, 1.2))
	check("полный фаербол разнёс угол двора: %s" % " ".join(gone()), gone().has("Crate_4") and gone().has("Crate_5") and gone().has("Crate_6"))
	check("сквозь стену взрыв ничего не сломал", gone().all(func(id: String) -> bool: return thing(id).at.z > 0.0))
	await anew(); await _shoot(Projectile.Kind.FIREBALL, at(4.0, 1.0), thing("Crate_4").at, 0.0)
	check("слабый фаербол ломает не больше одного: %s" % " ".join(gone()), gone().size() <= 1)
	await anew(); stand(h, at(5.6, 0.75), thing("Crate_4").at); turn = thing("Crate_4").at + Vector3.UP; act = "punch"; await wait(3.0); act = ""
	check("кулаками ящик тоже можно: %s" % " ".join(gone()), gone().has("Crate_4"))
	await anew(); check("новый бой: всё цело", gone().is_empty() and not Combat.wall_between(o, at(4, 1) + Vector3.UP, at(6, 1) + Vector3.UP) and Combat.wall_between(o, at(6.0, 0.75) + Vector3.UP, at(8, 0.75) + Vector3.UP))
	stand(men[0], at(6.1, 0.8), at(9, 0.8)); men[0].take_hit(_throw(Vector3.RIGHT * 20.0)); await wait(1.0)
	check("швырнули рыцаря в ящики: %s" % " ".join(gone()), gone().size() >= 1)
	await anew(); stand(h, at(-3.0, 9.0), at(-3, 5)); var v := Vortex.spawn(h, Vector3.FORWARD); v.global_position = thing("Barrel_3").at + Vector3(0.6, 0, 0); v.vel = Vector3.ZERO; await wait(1.6)
	check("вихрь ломает бочки: %s" % " ".join(gone()), gone().has("Barrel_3"))
func _throw(push: Vector3) -> Hit: var x := Hit.make(Hit.Kind.GUST, 1.0, h, Vector3.ZERO); x.push = push; x.stagger = 0.4; return x
# ---------------------------------------------------------------- красная бочка
func _barrel() -> void:
	var t := thing("Boom_5"); var boomed := [0]; var heard := [0.0]
	o.things.boomed.connect(func(_p: Vector3, _r: float) -> void: boomed[0] += 1); o.sounded.connect(func(_p: Vector3, loud: float) -> void: heard[0] = maxf(heard[0], loud))
	await anew(); await _shoot(Projectile.Kind.BOLT, at(-3.9, 6.0), t.at)
	check("мана-снаряд бочку не взрывает", not t.gone and boomed[0] == 0)
	await _shoot(Projectile.Kind.BOLT, at(-3.9, 6.0), t.at); await _shoot(Projectile.Kind.BOLT, at(-3.9, 6.0), t.at)
	check("три снаряда просто разбивают", t.gone and boomed[0] == 0)
	await anew(); stand(men[0], t.at + Vector3(1.2, 0, 0.2), t.at); stand(men[1], t.at + Vector3(-0.6, 0, 2.6), t.at); stand(men[2], t.at + Vector3(0, 0, 4.6), t.at)
	var was := men.map(func(k: Knight) -> Vector3: return k.global_position)
	stand(h, at(-3.9, 9.0), t.at); await wait(0.1); o.things.hurt(t, 20.0, true, h, h.global_position); await wait(1.2)
	var far := range(3).map(func(i: int) -> float: return men[i].global_position.distance_to(was[i]))
	check("от огня взрывается: рядом урон %.0f и отлёт %.1f м, у края %.0f и %.1f м, дальше %.0f и %.1f м; вид %s" % [took.get("Рыцарь1", 0.0), far[0], took.get("Рыцарь2", 0.0), far[1], took.get("Рыцарь3", 0.0), far[2], took.get("kind", "")], boomed[0] == 1 and took.get("Рыцарь1", 0.0) > 25.0 and far[0] > 1.5 and took.get("Рыцарь2", 0.0) > 8.0 and took.get("Рыцарь3", 0.0) == 0.0)
	check("слышно за %.0f м" % heard[0], heard[0] >= 14.0)
	check("на месте бочки можно пройти", o.straight(t.at + Vector3(0, 0, 1.2), t.at + Vector3(0, 0, -1.2)))
	await anew(); stand(h, t.at + Vector3(0, 0, 3.4), t.at); turn = t.at + Vector3.UP; act = "flame"; var s := 0.0
	while not t.gone and s < 4.0: await wait(0.05); s += 0.05
	check("огнемётом поджёг за %.1f с, успеешь отойти" % s, s > 0.4 and s < 1.6); act = ""
	await anew(); stand(men[0], t.at + Vector3(0.9, 0, 0), at(0, 5)); men[0].burn_left = 2.5; men[0]._burn_src = h; await wait(1.2)
	check("горящий рядом с бочкой её поджигает", t.gone)
	await anew(); stand(h, t.at + Vector3(1.0, 0, 0.6), t.at); turn = t.at + Vector3.UP; h.shield = true; await wait(0.1); took.clear(); o.things.light(t, 0.05, men[0]); await wait(0.4)
	check("щит от бочки спасает: урон %.0f" % took.get("герой", 0.0), t.gone and took.get("герой", 0.0) <= 0.0)
