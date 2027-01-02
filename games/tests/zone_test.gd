extends Node
## Зелёная зона и аванпост на общей карте. godot --headless --fixed-fps 60 --path . res://tests/zone_test.tscn -- play
var bad := 0; var n := 0
var duel: Duel; var w: OpenWorld; var h: Mage; var to := Vector3.INF
func ok(what: String, yes: bool) -> void:
	n += 1
	if not yes: bad += 1; print("НЕТ  ", what)
func sec(s: float) -> void: for i in int(s * Engine.physics_ticks_per_second): await get_tree().physics_frame
func _go(it: Intent, _dt: float) -> bool:
	if to == Vector3.INF or h.global_position.distance_to(to) < 0.4: return true
	var q := w.toward(h.global_position, to, h.hit_radius(), 1.0) - h.global_position
	it.move = Vector2(q.x, q.z).normalized(); it.aim = h.chest() + q
	return true
## Дойти своими ногами.
func walk(p: Vector2, most: float) -> bool:
	to = BuiltArena.v3(p)
	for i in int(most * Engine.physics_ticks_per_second):
		await get_tree().physics_frame
		if h.global_position.distance_to(to) < 0.6: to = Vector3.INF; return true
	to = Vector3.INF; return false
func kill(list: Array[Fighter]) -> void: for f in list: f.take_hit(Hit.make(Hit.Kind.BOLT, 9999.0, h, f.chest()))

func _ready() -> void:
	Duel.hurry = true; Purse.keeps = false
	duel = (load("res://scenes/duel.tscn") as PackedScene).instantiate(); add_child(duel)
	await get_tree().process_frame
	duel.play(true); duel.journey._finish()
	w = duel.arena as OpenWorld; h = duel.hero
	var j := duel.journey; var q := j.bands; var gate := BuiltArena.v3(Wilds.GATE)
	var well := BuiltArena.v3(OpenWorld.HOME) + Vector3(0, 0, 3)
	ok("пока деревня разрушена, южные ворота завалены", not w.reaches(well, BuiltArena.v3(Wilds.FORK)))
	for b in OpenWorld.BANDS: if b.id != Fort.ID: q.done[b.id] = true
	Story.stage = Story.Stage.HOME; j.rest = 4; j.stumbled = true; duel.homecoming._build(true); duel.play(false)
	h.orders = _go
	var band := q.band(Fort.ID)
	for p: Array in [["развилка", Wilds.FORK], ["костёр", Wilds.CAMP], ["поляна", Wilds.GLADE], ["знамя", BuiltArena.v2(w.banner_at)], ["отдых", BuiltArena.v2(w.rest_at)]]: ok("дойти можно: " + p[0], w.reaches(well, BuiltArena.v3(p[1])))
	for t: Array in Wilds.TRAILS: for i in t.size() - 1: ok("тропа свободна %s" % t[i], w.straight(t[i], t[i + 1]))
	ok("все пятеро на местах", band.foes.size() == 5 and band.foes[0] is Mage and band.foes.all(func(f: Fighter) -> bool: return w.fits(f.global_position)))
	var been: Array[String] = []
	j.camped.connect(func(id: String) -> void: been.append(id))
	h.reset(well, gate); h.control = true
	ok("вышел в южные ворота", await walk(Wilds.GATE + Vector2(0.4, 5), 12.0))
	ok("дошёл до развилки", await walk(Wilds.FORK, 15.0))
	ok("аванпост спит, пока далеко", band.asleep and w.fort.process_mode == Node.PROCESS_MODE_DISABLED)
	for p: Vector2 in Wilds.TRAILS[1].slice(1, 7): if not await walk(p, 12.0): ok("тропа к аванпосту: застрял у %s" % p, false)
	ok("дошёл до костра", await walk(Wilds.CAMP, 12.0))
	await sec(0.3)
	ok("костёр: место возрождения %s" % str(been), been.slice(-2) == (["village", "outpost"] as Array[String]) and j.home_at == Wilds.CAMP)
	h.hp = 40.0; h.reset_physics_interpolation(); await walk(Wilds.CAMP_FIRE + Vector2(1.6, 0), 4.0); await sec(3.5)
	ok("у огня зажило", h.hp > 90.0)
	ok("стража спокойна, маг сидит", band.foes.all(q.calm) and (band.foes[0] as Mage).seated == 1.0)
	h.take_hit(Hit.make(Hit.Kind.BOLT, 999.0, null, h.chest())); await sec(0.4); duel.next(); h.orders = _go; await sec(0.3)
	ok("погиб: у костра, все на местах", BuiltArena.v2(h.global_position).distance_to(Wilds.CAMP) < 0.7 and band.foes.size() == 5 and band.foes.all(q.calm))
	h.endless_hp = true
	await walk(Wilds.FORT + Vector2(0, 9.0), 6.0); await sec(4.0)
	ok("тревога, дворовые дерутся", band.garrison.alarm and q.awake(band.foes[1]) and q.awake(band.foes[2]))
	ok("маг ждёт в зале", w.fort.roofed(w.fort.mine(band.foes[0].global_position)))
	await walk(Wilds.FORT + Vector2(-6, 34), 8.0); await sec(14.0)
	ok("ушёл: вернулись на места %s" % str(range(5).map(func(i: int) -> String: return "%.1f" % BuiltArena.v2(band.foes[i].global_position).distance_to(Fort.SPOTS[i]))), range(5).all(func(i: int) -> bool: return BuiltArena.v2(band.foes[i].global_position).distance_to(Fort.SPOTS[i]) < 1.0))
	var box: Things.Thing = w.fort.things.all.filter(func(t: Things.Thing) -> bool: return t.kind == "Crate")[0]
	var was := w.space(box.at); w.fort.things.hurt(box, 999.0, false, h, box.at); 
	ok("ящик сломан, место свободно: %.2f, %.2f" % [was, w.space(box.at)], was < 0.0 and w.space(box.at) > was)
	h.reset(BuiltArena.v3(Wilds.FORT + Vector2(0, -12.5)), w.banner_at); h.control = true; await sec(0.5)
	ok("в зале крыша убрана, снаружи нет", w.fort.inside and not w.hidden(h.global_position))
	var mage := band.foes[0]; var seen := [false]
	for i in 8: await sec(0.5); seen[0] = seen[0] or q.awake(mage)
	ok("маг встал и дерётся", seen[0])
	ok("маг из зала не вышел", w.lair().grow(0.6).has_point(BuiltArena.v2(mage.global_position)))
	kill(band.foes); await sec(0.3)
	ok("победа, знамя ждёт", q.done.has(Fort.ID) and duel.siege.trophy.step == Trophy.Step.WAITS and duel.state == Duel.State.FIGHT)
	await walk(BuiltArena.v2(w.banner_at) + Vector2(1.6, 1.2), 6.0); await sec(2.2)
	ok("знамя взято", Story.taken.has(Fort.ID) and duel.siege.trophy.step == Trophy.Step.TAKEN and h.control and duel.state == Duel.State.FIGHT and been[-1] == "outpost_hall")
	h.endless_hp = false; h.hp = 30.0; h.mana = 5.0
	await walk(BuiltArena.v2(w.rest_at), 6.0); await sec(3.0)
	ok("у синего огня всё вернулось", h.hp > 95.0 and h.mana > 90.0)
	h.take_hit(Hit.make(Hit.Kind.BOLT, 999.0, null, h.chest())); await sec(0.4); duel.next(); h.orders = _go; await sec(0.3)
	ok("погиб: в своём аванпосте, врагов нет, знамя своё", h.global_position.distance_to(w.rest_at) < 4.0 and band.foes.is_empty() and duel.siege.trophy.step == Trophy.Step.TAKEN)
	var kept := Save.take(duel)
	ok("место в списке сохранений: " + kept.place, kept.place == "Аванпост" and kept.taken_posts == [Fort.ID])
	Story.taken.clear(); q.done.clear(); Save.restore(duel, kept)
	ok("сохранение помнит аванпост", Story.taken.has(Fort.ID) and q.done.has(Fort.ID))
	duel.leave(); duel.play(true); duel.journey._finish()
	ok("новая игра всё забыла", Story.taken.is_empty() and duel.enemies().size() == 27 and duel.siege.trophy.step == Trophy.Step.NONE)
	print("итог: да %d, нет %d" % [n - bad, bad]); get_tree().quit(bad)
