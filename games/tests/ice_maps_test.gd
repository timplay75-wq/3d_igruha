extends "res://tests/bench.gd"
## Новые скиллы на всех картах: ямы, лава, тесные ходы, аванпост. Одну часть отдельно: -- only=wall, одну карту: map=rift
## godot --headless --fixed-fps 120 --path . res://tests/ice_maps_test.tscn
const KIT: Array[String] = ["ice_wall", "frost", "fire_wall", "wind_step", "phoenix"]
var only := ""
func near(a: float, b: float, by := 0.6) -> bool: return absf(a - b) < by
func knight_head() -> KnightBrain: var b := KnightBrain.new(); b.covers = duel.arena.covers; b.view = duel.camera.outside; return b

func _ready() -> void:
	var map := ""
	for s in OS.get_cmdline_user_args():
		if s.begins_with("only="): only = s.trim_prefix("only=")
		if s.begins_with("map="): map = s.trim_prefix("map=")
	seed(11)
	await open(KIT)
	if only in ["", "edge"]: await _edges()
	if only in ["", "wall"]: await _walls()
	if only in ["", "all"]: for id: String in Maps.LIST: if map in ["", id]: await _everything(id)
	finish()

## Бой на карте id: первый маг стоит, рыцарей men.
func on(id: String, lv: int, men: int, more: Array = []) -> void:
	Settings.map = id; crew(lv, men, more); duel.start(); await wait(1.7)
	f = duel.foe
	while duel.state == Duel.State.INTRO: await wait(0.1)
func clean() -> void: for g in Duel.LITTER: for n in get_tree().get_nodes_in_group(g): n.remove_from_group(g); n.queue_free()
func fields() -> Array[Field]: return Combat.fields(self)
## Точки отрезка от a до b, под которыми пропасть.
func holes(a: Vector3, b: Vector3) -> int: return range(21).filter(func(i: int) -> bool: return duel.arena.chasm(a.lerp(b, i / 20.0))).size()

## Пропасть и лава: ничего не встаёт над ними, и сам туда не улетишь.
func _edges() -> void:
	print("пропасть")
	await on("rift", 1, 0); f.set_brain(Brain.new()); h.set_brain(Brain.new())
	var b := duel.arena as BuiltArena
	var gap := Vector3(0.9, 0, -1.2)                                    # середина пропасти
	check("тут правда пропасть", b.chasm(gap) and not b.chasm(h.global_position))
	h.global_position = Vector3(0.9, 0, 4.0); h.yaw = PI; await wait(0.1)
	var w := IceWall.raise(h, "ice_wall", gap); await wait(0.5)
	check("ледяная стена не висит над ней: стоит у %s" % w.global_position, holes(w.global_position - w.along * w.half, w.global_position + w.along * w.half) == 0)
	clean(); h.global_position = Vector3(-4.6, 0, 5.2); w = IceWall.raise(h, "ice_wall", Vector3(-6.4, 0, 3.9)); await wait(0.5)
	check("у края стена короче: %.1f м, мимо земли %d" % [w.half * 2.0, holes(w.global_position - w.along * w.half, w.global_position + w.along * w.half)], holes(w.global_position - w.along * w.half, w.global_position + w.along * w.half) == 0)
	clean(); h.global_position = Vector3(0.9, 0, 5.0); h.yaw = PI; var s := FrostStrip.run(h, "frost"); await wait(1.2)
	check("наледь останавливается у края: пробежала %.1f м из %.1f" % [s.done, s.full], not b.chasm(s.head() - s.way * 0.1) and s.done < s.full - 1.0 and s.done > 1.0)
	clean(); h.spell("fire_wall").call("_lay", Vector3(0.9, 0, 2.2)); var z: Burning = fields()[0]
	check("стена огня тоже: длина %.1f м, над пропастью %d" % [z.a.distance_to(z.b), holes(z.a.lerp(z.b, 0.02), z.a.lerp(z.b, 0.98))], holes(z.a.lerp(z.b, 0.02), z.a.lerp(z.b, 0.98)) == 0)
	for id: String in ["wind_step", "phoenix"]:
		clean(); h.reset(Vector3(0.9, 0, 3.6), Vector3(0.9, 0, -9)); h.control = true
		var hands := Hands.new(); hands.does = func(it: Intent) -> void: it.aim = Vector3(0.9, 1, -9); it.ground = Vector3(0.9, 0, -9); it.move = Vector2(0, -1); it.set(id, act == id)
		h.set_brain(hands); act = id; await wait(0.1); act = ""; await wait(0.9)
		check("%s над пропастью не проносит: остановился у z %.1f" % [Kit.SKILLS[id][0], h.global_position.z], not b.chasm(h.global_position) and h.global_position.z > 0.0)
	h.set_brain(Brain.new())
	# раскол не бежит через пропасть
	clean(); f.reset(Vector3(0.6, 0, -5.4), h.global_position); h.reset(Vector3(0.6, 0, 1.7), f.global_position); await wait(0.1); f.control = true; f.chill = 0.9; hits.clear(); var hp := f.hp
	h.spell("shatter").call("strike"); await wait(0.8); check("раскол через пропасть не перебегает, хотя до врага %.1f м" % h.global_position.distance_to(f.global_position), f.hp == hp and h.global_position.distance_to(f.global_position) < Balance.SHATTER_REACH + 0.5)
	print("лава")
	await on("forge", 1, 0); f.set_brain(Brain.new()); h.set_brain(Brain.new()); b = duel.arena as BuiltArena
	var hot := Vector3.INF
	for i in 4000:
		var p := Vector3(randf_range(-14, 14), 0, randf_range(-14, 14))
		if b.heat(p) < -0.4 and not b.chasm(p): hot = p; break
	var bank := Vector3.INF
	for i in 64:
		var p := hot + Vector3(5.0, 0, 0).rotated(Vector3.UP, TAU * i / 64)
		if b.fits(p) and b.heat(p) > 1.0 and Combat.free_distance(h, p + Vector3.UP, (hot - p).normalized(), 5.0) >= 5.0: bank = p; break
	h.global_position = bank; await wait(0.05); w = IceWall.raise(h, "ice_wall", hot); await wait(0.5)
	var worst := INF; for i in 11: worst = minf(worst, b.heat(w.global_position + w.along * w.half * (i / 5.0 - 1.0)))
	check("ледяная стена стоит не в лаве: до неё не меньше %.2f м" % worst, worst > -0.1)
	clean(); h.yaw = atan2(hot.x - bank.x, hot.z - bank.z); s = FrostStrip.run(h, "frost"); await wait(1.2); check("наледь останавливается у лавы: пробежала %.1f м, до лавы %.2f" % [s.done, b.heat(s.head())], b.heat(s.head()) > -0.1 and s.done < 5.0)

## Враги обходят ледяную стену там, где есть обход, а где нет, рубят её.
func _walls() -> void:
	print("обход стены")
	# Расщелина: два моста. Закрыт один, идёт по второму; закрыты оба, прорубается
	for both: bool in [false, true]:
		await on("rift", 0, 1); var k := duel.knights[0]; k.set_brain(knight_head()); h.set_brain(Brain.new())
		h.global_position = Vector3(-8.3, 0, 7.6); k.reset(Vector3(-8.3, 0, -5.0), h.global_position); k.control = true; duel.squad.gather([k] as Array[Knight], h, [] as Array[Mage])
		var up: Array[IceWall] = []
		for m: Vector3 in ([Vector3(-8.3, 0, 1.8), Vector3(7.3, 0, -1.1)] if both else [Vector3(-8.3, 0, 1.8)]):
			var was := h.global_position; h.global_position = m + Vector3(0, 0, 4.0); var w := IceWall.raise(h, "ice_wall", m); w.life = 1e6; w.hp = 200.0; w.hp_max = 200.0; h.global_position = was; up.append(w)
		await wait(0.3); var way := duel.arena.steps(k.global_position, h.global_position); var east := false; var n := 0; var hp := h.hp
		while h.hp >= hp and n < 3600: await get_tree().physics_frame; n += 1; east = east or k.global_position.x > 4.0
		if both: check("закрыты оба моста: пути %s, прорубился за %.1f с" % [way, n / 120.0], way == INF and n < 3600 and up.any(func(w: Variant) -> bool: return not is_instance_valid(w) or w.over))
		else: check("закрыт один мост: в обход %.0f м, пришёл по другому %s, за %.1f с" % [way, east, n / 120.0], way < INF and n < 3600 and (east or up[0].over))
	# Аванпост: коридор перекрыт целиком
	await on("outpost", 0, 1); var g := duel.knights[0]; g.set_brain(knight_head()); h.set_brain(Brain.new())
	h.global_position = Vector3(0, 0, -1.5); g.reset(Vector3(0, 0, -8.0), h.global_position); g.control = true; duel.siege.garrison.stop(); duel.squad.gather([g] as Array[Knight], h, [] as Array[Mage]); await wait(0.1)
	var free := duel.arena.steps(g.global_position, h.global_position); var c := IceWall.raise(h, "ice_wall", Vector3(0, 0, -4.6)); c.life = 1e6; await wait(0.3); var shut := duel.arena.steps(g.global_position, h.global_position); var t := 0; var was_hp := h.hp
	check("коридор аванпоста: было %.1f м, стена длиной %.1f м его закрыла (%s)" % [free, c.half * 2.0, shut], free < 10.0 and shut > 20.0)
	while h.hp >= was_hp and t < 2400: await get_tree().physics_frame; t += 1
	check("рыцарь прорубил её и дошёл за %.1f с" % (t / 120.0), t < 2400 and (not is_instance_valid(c) or c.over)); await wait(0.1); check("проход снова открыт: %.1f м" % duel.arena.steps(Vector3(0, 0, -8), Vector3(0, 0, -1.5)), duel.arena.steps(Vector3(0, 0, -8), Vector3(0, 0, -1.5)) < 10.0)

## Все скиллы подряд, пока вокруг дерутся маги и рыцари: ничего не ломается, никто не оказался в пропасти, после боя чисто.
func _everything(id: String) -> void:
	f.set_brain(AIBrain.new()); duel._brief(f)
	await on(id, 2, 2, [{kind = "mage", level = 2, school = 1}, {kind = "archer"}, {kind = "shield"}, {kind = "heavy"}])
	h.endless_hp = true; h.endless_mana = true
	var ids: Array = Kit.SKILLS.keys(); ids.shuffle(); var now := [0, 0.0]; var used := {}
	var hands := Hands.new(); hands.does = func(it: Intent) -> void:
		now[1] -= 1.0 / 120.0
		if now[1] <= 0.0: now[0] += 1; now[1] = randf_range(0.25, 1.5); if randf() < 0.3: h.set_mode([Mage.Mode.NONE, Mage.Mode.FIRE, Mage.Mode.ICE].pick_random())
		var near_ := duel.enemies().filter(func(q: Fighter) -> bool: return q.alive()); var goal: Vector3 = near_[now[0] % near_.size()].chest() if not near_.is_empty() else h.chest() + Vector3.FORWARD
		it.aim = goal; it.ground = Place.flat(goal); it.move = Vector2.from_angle(now[0] * 2.4); it.dash = randf() < 0.004
		var k: String = ids[now[0] % ids.size()]; it.set(k, now[1] > 0.12); used[k] = true
	h.set_brain(hands); var lost := 0; var most := 0
	for i in 26 * 12:
		await wait(1.0 / 12.0); most = maxi(most, fields().size())
		for q: Fighter in Combat.fighters(self):
			if not duel.arena.chasm(q.global_position): continue
			lost += 1
			if lost < 4: print("    %s в %s, погиб %s, занят %s" % [q.name, q.global_position.snappedf(0.1), not q.alive(), q.act])
		if duel.state != Duel.State.FIGHT: break
	check("%s: %.0f с боя, скиллов нажато %d, полей разом до %d, за край никто не попал (%d)" % [id, duel.fight_time, used.size(), most, lost], lost == 0 and used.size() > 8)
	h.set_brain(Brain.new()); duel.start(); await wait(0.1); check("  новый бой: на карте чисто", fields().is_empty() and get_tree().get_nodes_in_group("projectiles").is_empty() and h.mode == Mage.Mode.NONE and h.casting == null)
