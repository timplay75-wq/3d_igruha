extends "res://tests/bench.gd"
## Состав врагов и выбор карты: слова и пределы, несколько магов сразу, большой отряд, карта меняется на ходу, всё сохраняется.
## godot --headless --fixed-fps 120 --path . res://tests/roster_test.tscn [-- part=words|crowd|maps]
const S := Duel.State
func crew_of(all: Array) -> void: Roster.list = Roster.clean(all)
func mage(level := 2, school := 0, temper := 0) -> Dictionary: return {kind = "mage", level = level, school = school, temper = temper}
func men(kind: String, n: int) -> Array: return range(n).map(func(_i: int) -> Dictionary: return {kind = kind})
func kill(m: Fighter) -> void: m.take_hit(Hit.make(Hit.Kind.PILLAR, 500.0, h, m.chest())); await wait(0.05)
## Наименьшее расстояние между двумя бойцами.
func closest(all: Array) -> float:
	var out := 99.0
	for a: Fighter in all: for b: Fighter in all: if a != b: out = minf(out, a.global_position.distance_to(b.global_position))
	return out
func _ready() -> void:
	await open(Kit.FIRE)
	var part := ""
	for a in OS.get_cmdline_user_args(): if a.begins_with("part="): part = a.substr(5)
	h.set_brain(Brain.new()); f.set_brain(AIBrain.new()); duel._brief(f)
	if part in ["", "words"]: await _words()
	if part in ["", "crowd"]: await _crowd()
	if part in ["", "maps"]: await _maps(); await _switch()
	finish()
func _words() -> void:
	for q: Array in [[[mage(3, 1), {kind = "sword"}, {kind = "sword"}], "Архимаг бури и 2 рыцаря"], [[mage(), mage()] + men("sword", 3), "2 мага и 3 рыцаря"], [men("sword", 1) + men("archer", 2) + men("heavy", 1), "Рыцарь, сильный рыцарь и 2 лучника"], [men("shield", 5), "5 щитоносцев"], [[], "Никого"]]:
		crew_of(q[0]); check("словами: %s" % Roster.words(), Roster.words() == q[1])
	crew_of(men("sword", 90)); var many := Roster.count("sword"); crew_of([]); for i in 20: Roster.add("mage")
	check("больше предела не помещается: рыцарей %d, магов %d" % [many, Roster.count("mage")], many == Roster.MOST and Roster.count("mage") == Roster.MAGES)
	for k: String in Foes.LIST: Roster.set_count(k, 8)
	check("всего не больше %d: %d" % [Roster.MOST, Roster.list.size()], Roster.list.size() == Roster.MOST)
	crew_of([mage(1), {kind = "дракон"}, {kind = "sword", at = Vector3(1, 0, 2)}, 7]); check("чужое в файле не мешает: %s" % Roster.words(), Roster.list.size() == 2 and Roster.list[1].at == Vector3(1, 0, 2))
	Roster.set_count("mage", 0); Settings.school = 1; Settings.level = 3; check("коротко: %s, стихия %d, рыцарей %d" % [Roster.words(), Settings.school, Settings.knights], Settings.level == 3 and Roster.list[0].school == 1 and Settings.knights == 1)
	for q: Array in [[[mage(1), {kind = "sword"}], "Боевой маг и рыцарь"], [[mage(3), mage(1), mage(2)], "3 мага"], [men("sword", 2) + men("archer", 1), "2 рыцаря и 2 лучника"], [[mage(3)], "Архимаг пламени"]]:
		crew_of(q[0]); var then := Roster.harder(Roster.list); check("после победы: %s" % Roster.words(then), Roster.words(then) == q[1])
	crew_of([mage(3), mage(1), mage(2)]); check("учится слабейший: %s" % [Roster.harder(Roster.list).map(func(q: Dictionary) -> int: return q.level)], Roster.harder(Roster.list).map(func(q: Dictionary) -> int: return q.level) == [3, 2, 2])
# ---------------------------------------------------------------- бой с несколькими
func _crowd() -> void:
	crew_of([mage(3, 0), mage(2, 1), mage(1, 2, 1)] + men("sword", 2) + men("shield", 1) + men("heavy", 1) + men("archer", 2)); duel.start(); await wait(1.7)
	check("вышли все: %s, ближе всех друг к другу %.1f м" % [duel.against(), closest(duel.enemies())], duel.enemies().size() == 9 and duel.mages.size() == 3 and duel.knights.size() == 6 and closest(duel.enemies()) > 0.75 and duel.enemies().all(func(m: Fighter) -> bool: return m.control and m.visible and Place.now.over(m.global_position) == 0.0))
	check("у каждого мага своё: %s" % ", ".join(duel.mages.map(func(m: Mage) -> String: return duel.ai(m).lvl.title)), duel.ai(duel.mages[1]).lvl.school == 1 and duel.ai(duel.mages[2]).lvl.temper == 1)
	h.endless_hp = true; var acts := {}; for m in duel.mages: m.act_started.connect(func(_a: int) -> void: acts[m] = acts.get(m, 0) + 1)
	var apart := []; var guards := []
	for i in 80: await wait(0.1); apart.append(closest(duel.mages)); guards.append(duel.knights.filter(func(k: Knight) -> bool: return k.alive() and Squad.head(k).role == KnightBrain.Role.GUARD and Squad.head(k).ward == duel.mages[2]).size())
	apart.sort(); guards.sort()
	check("за 8 с колдовали все трое %s, обычно между ними %.1f м" % [acts.values(), apart[40]], acts.size() == 3 and apart[40] > 2.5)
	check("осторожного мага прикрывают двое: %d замеров из 80, больше %d не бывает" % [guards.count(2), guards[79]], guards.count(2) > 15 and guards[79] == 2)      # кто-то из рыцарей мог уже пасть, поэтому не всё время
	await kill(duel.mages[0]); check("первый маг пал, бой идёт", duel.state == S.FIGHT)
	for m: Fighter in duel.enemies().duplicate(): await kill(m)
	check("победа, когда упали все: %s" % duel.summary("победа"), duel.state == S.WON and duel.summary("победа").contains("маг 3:") and duel.summary("победа").contains("рыцарей 0"))
	# магов несколько: своих они ранят вполсилы, один маг как прежде
	var lost := []
	for q: Array in [[mage(), mage()], [mage()]]:
		h.endless_hp = false; crew_of(q + men("sword", 1)); duel.start(); await wait(1.7)
		var k := duel.knights[0]; k.hp = k.hp_max; k.take_hit(Hit.make(Hit.Kind.BOLT, 10.0, duel.mages[0], k.chest())); lost.append(k.hp_max - k.hp)
	check("двое магов ранят своего на %.0f из 10, один на %.0f" % lost, lost == [5.0, 10.0])
	# полное поле
	h.endless_hp = false; crew_of([mage(2), mage(2), mage(2), mage(2), mage(2), mage(2)] + men("sword", 8) + men("archer", 2)); duel.start(); await wait(0.1)
	check("16 врагов стоят порознь: ближе всех %.1f м, до героя %.1f м" % [closest(duel.enemies()), closest([h] + duel.enemies())], duel.enemies().size() == 16 and closest([h] + duel.enemies()) > 0.75)
	check("16 врагов идут в полном темпе", Engine.physics_ticks_per_second == 120)
	crew_of([mage(2), mage(2), mage(2), mage(2), mage(2), mage(2), mage(2), mage(2)] + men("sword", 12) + men("archer", 10)); duel.start(); await wait(0.1)
	check("%d врагов стоят порознь: %.1f м, шагов в секунду %d" % [duel.enemies().size(), closest([h] + duel.enemies()), Engine.physics_ticks_per_second], duel.enemies().size() == 30 and closest([h] + duel.enemies()) > 0.7 and Engine.physics_ticks_per_second == 60)
	crew_of(men("sword", 8) + men("shield", 8)); duel.start(); await wait(1.7); h.endless_hp = true; await wait(4.0)
	var off := duel.knights.filter(func(k: Knight) -> bool: return k.global_position.distance_to(h.global_position) > 9.0).size()
	check("16 мечников окружают героя, далеко остались %d" % off, off <= 3); h.endless_hp = false
# ---------------------------------------------------------------- карта на ходу
func _switch() -> void:
	Roster.all = {"arena": Roster.clean([mage(3, 1)] + men("sword", 1))}; Settings.posts = 0; duel.start(); await wait(0.3)
	duel.choose_map("outpost"); await wait(0.1)
	check("посреди боя карта не меняется, ждёт следующего: стоит %s" % duel.arena.id, duel.arena.id == "arena" and Settings.map == "outpost" and Place.now == duel.arena)
	duel.start(); await wait(0.3)
	check("новый бой уже на ней: %s, %s" % [duel.arena.title, duel.against()], duel.arena.id == "outpost" and Place.now == duel.arena and duel.state == S.FIGHT and duel.siege.on and duel.against() == "Боевой маг и 4 рыцаря")
	check("врагам рассказали о новых камнях", duel.ai().covers == duel.arena.covers and Squad.head(duel.knights[3]).covers == duel.arena.covers)
	var yard := duel.knights.filter(func(k: Knight) -> bool: return k.global_position.z > 0.0).size(); Settings.posts = 1; duel.start(); await wait(0.3)
	check("расстановки: во дворе %d, потом %d" % [yard, duel.knights.filter(func(k: Knight) -> bool: return k.global_position.z > 0.0).size()], yard == 2 and duel.knights.all(func(k: Knight) -> bool: return k.global_position.z < 0.0))
	Roster.list[1].at = Vector3(3, 0, 6); duel.start(); await wait(0.1); check("место из редактора: %s" % duel.knights[0].global_position, duel.knights[0].global_position.distance_to(Vector3(3, 0, 6)) < 0.3)
	duel.choose_map("arena"); duel.start(); await wait(0.3); check("и обратно на арену со своими врагами: %s, %s" % [duel.arena.title, duel.against()], duel.arena.id == "arena" and not duel.siege.on and duel.against() == "Архимаг бури и рыцарь" and duel.enemies().all(func(m: Fighter) -> bool: return not m.orders.is_valid()))
	# ---------------------------------------------------------------- тренировка и файл
	duel.drill = AIBrain.Drill.STAND; duel.train(); await wait(0.2); crew_of([mage(1), mage(2)] + men("archer", 1)); duel._resume(); await wait(0.2)
	check("на тренировке новые враги выходят сразу: %s" % duel.against(), duel.against() == "2 мага и лучник" and duel.mages.all(func(m: Mage) -> bool: return m.endless_hp and duel.ai(m).drill == AIBrain.Drill.STAND))
	Settings.map = "outpost"; Settings.grow = false; Settings.save_roster(); var was := Roster.all.duplicate(true); Roster.all = {}; Settings.map = "arena"; Settings.posts = 0; Settings.grow = true; Settings._load_roster()
	check("после перезапуска то же: карта %s, %s" % [Settings.map, Roster.words()], Settings.map == "outpost" and not Settings.grow and Settings.posts == 1 and Roster.all.hash() == was.hash() and Roster.all.outpost[1].at == Vector3(3, 0, 6))
	Settings.map = "arena"; Settings.posts = 0; Settings.grow = true; Settings.save_roster()
func _maps() -> void:
	# каждая карта принимает большой смешанный отряд: все стоят, где можно, порознь и не рядом с героем
	for id: String in Maps.LIST:
		Settings.map = id; crew_of([mage(2), mage(2, 1), mage(2, 0, 1)] + men("sword", 3) + men("shield", 2) + men("heavy", 1) + men("archer", 3)); duel.start(); await wait(0.1)
		var all: Array = duel.enemies(); var bad_ := all.filter(func(m: Fighter) -> bool: return not Place.now.fits(m.global_position)).size(); var near := closest(all); var far := all.map(func(m: Fighter) -> float: return m.global_position.distance_to(h.global_position)); far.sort()
		check("%s: 12 врагов, не на месте %d, ближе всех %.1f м, до героя %.1f м" % [duel.arena.title, bad_, near, far[0]], all.size() == 12 and bad_ == 0 and near > 0.8 and far[0] > 4.5)
		await wait(1.0); for m in duel.enemies(): m.control = false
		duel.state = S.TITLE; duel.parade(); await wait(0.05); all = [h] + duel.enemies(); bad_ = all.filter(func(m: Fighter) -> bool: return not Place.now.fits(m.global_position)).size()
		check("%s: на заставке не на месте %d, ближе всех %.1f м" % [duel.arena.title, bad_, closest(all)], bad_ == 0 and closest(all) > 0.8)
	Settings.map = "arena"
