extends "res://tests/bench.gd"
## Деревня: куда можно дойти, где молчит магия, манекены, разговор, лавка, деньги за врагов.
## godot --headless --fixed-fps 120 --path . res://tests/village_test.tscn
var life: VillageLife; var hands: Hands; var look := Vector3.ZERO
func put(x: float, z: float, at := Vector3.ZERO) -> void: h.reset(Vector3(x, 0, z), at); h.control = true; look = at
func tap(k: int) -> void: key(k, true); await wait(0.05); key(k, false); await wait(0.05)
func litter() -> int:
	var n := 0
	for g in Duel.LITTER: n += get_tree().get_nodes_in_group(g).filter(func(q: Node) -> bool: return not q.is_queued_for_deletion()).size()
	return n
func _ready() -> void:
	Purse.keeps = false; Purse.coins = 150; Purse.owned = {}; Purse.flasks = 0; Purse.strict = false
	var worn := Wardrobe.worn.duplicate(); Wardrobe.worn = {look = "guy"}
	Rules.use("new"); Kit.slots.assign(["bolt", "fireball", "gust", "pillar", "shield"]); Settings.reset_keys(false); Settings.map = "arena"; crew(2, 1)
	duel = (load("res://scenes/duel.tscn") as PackedScene).instantiate(); add_child(duel)
	while not duel.menu.visible: await get_tree().process_frame
	h = duel.hero; life = duel.village
	hands = Hands.new(); hands.does = func(it: Intent) -> void:
		it.aim = look + Vector3.UP * Balance.CHEST; it.ground = look
		if act != "": it.set(act, true)
	duel.menu._visit(); await wait(0.3); h.set_brain(hands)
	var a := duel.arena as BuiltArena
	check("деревня стоит, врагов нет", a.id == "village" and life.on and duel.team.is_empty() and duel.state == Duel.State.FIGHT and Settings.map == "arena")
	check("жителей %d, манекенов %d, кругом %d бойцов" % [a.folk.size(), a.dummies.size(), get_tree().get_nodes_in_group("fighters").size()], a.folk.size() == 5 and a.dummies.size() == 2 and get_tree().get_nodes_in_group("fighters").size() == 3)
	# до каждого можно дойти и заговорить
	for v in a.folk:
		var spot := v.global_position + Vector3(sin(v.home), 0, cos(v.home)) * (v.reach - 0.5)
		check("%s: дойти и достать" % v.title, a.reaches(a.hero_at, spot) and a.space(spot) > BuiltArena.BODY)
	for d in a.dummies: check("до манекена дойти", a.reaches(a.hero_at, d.global_position + Vector3.LEFT * 2.0) and not a.calm(d.global_position))
	for id: String in Talks.LINES: for q: String in Talks.LINES[id]:
		for s: Array in Talks.LINES[id][q].say: if not (s[1].begins_with("!") or Talks.LINES[id].has(s[1])): check("реплика %s.%s ведёт в никуда: %s" % [id, q, s[1]], false)
	# в мирном месте магия молчит
	for id: String in ["bolt", "fireball", "gust", "pillar", "punch"]:
		put(0, 9.0); var mana := h.mana; act = id; await wait(0.5); act = ""; await wait(0.1)
		check("%s в деревне не работает" % id, h.act == Mage.Act.NONE and litter() == 0 and h.mana >= mana - 0.01)
	put(0, 9.0); act = "shield"; await wait(0.03); act = ""; await wait(0.1); check("щит поднять можно", h.shield)
	# на площадке работает
	var plain := a.dummies[0]; var guard := a.dummies[1]
	put(11.5, -2.9, plain.global_position); act = "bolt"; await wait(1.5); act = ""; await wait(0.5)
	check("манекен получил %.0f за %d ударов" % [plain.sum, plain.hits], plain.sum >= Balance.BOLT_DAMAGE * 2 and plain.hits >= 2 and plain.hp < plain.hp_max)
	check("цифры урона летят: %d" % life.marks._numbers.size(), life.marks._numbers.size() > 0)
	var at := plain.global_position
	for i in 40: plain.take_hit(Hit.make(Hit.Kind.BOLT, 60.0, h, h.chest())); await get_tree().physics_frame
	check("2400 урона не убили: hp %.0f, всего %.0f" % [plain.hp, plain.sum], plain.alive() and plain.sum > 2300.0 and plain.global_position == at)
	await wait(4.5); check("отдохнул: снова полный, счёт начнётся заново", plain.hp == plain.hp_max and plain.fresh() == 0.0)
	plain.take_hit(Hit.make(Hit.Kind.BOLT, 5.0, h, h.chest())); check("новая серия с нуля: %.0f" % plain.sum, plain.sum == 5.0)
	# щит: спереди гасит, сильное отбрасывает, сзади открыт
	var front := guard.global_position + Vector3(-2, 1, 0); var back := guard.global_position + Vector3(2, 1, 0)
	guard.take_hit(Hit.make(Hit.Kind.BOLT, 10.0, h, front)); var one := guard.last
	guard.take_hit(Hit.make(Hit.Kind.BOLT, 10.0, h, back)); var two := guard.last
	check("щит спереди %.1f, сзади %.1f" % [one, two], one <= 3.01 and two == 10.0)
	guard.take_hit(Hit.make(Hit.Kind.GUST, 5.0, h, front)); check("порыв отбросил щит", guard.flung())
	guard.take_hit(Hit.make(Hit.Kind.BOLT, 10.0, h, front)); check("пока щит в стороне, проходит всё: %.1f" % guard.last, guard.last == 10.0)
	# настоящий снаряд в щит, и порыв с двух шагов
	await wait(3.0); put(12.0, 2.9, guard.global_position); act = "bolt"; await wait(0.2); act = ""; await wait(0.6)
	check("снаряд в щит: прошло %.1f" % guard.last, guard.last < Balance.BOLT_DAMAGE * 0.5)
	# вылетело за ограду, погасло; вышел с зарядом, погас заряд
	put(9.3, 0, Vector3(-9, 0, 0)); act = "bolt"; await wait(0.15); act = ""; var far := 99.0
	for i in 90: await get_tree().physics_frame; for p: Node3D in get_tree().get_nodes_in_group("projectiles"): far = minf(far, p.global_position.x)
	check("снаряд с площадки погас у ограды, x %.1f" % far, far > 6.5 and litter() == 0)
	put(10.0, 0, Vector3.ZERO); act = "fireball"; await wait(0.5); var was := h.act; h.global_position.x = 6.0; await wait(0.1)
	check("вышел с зарядом: погас", was == Mage.Act.CHARGE and h.act == Mage.Act.NONE and litter() == 0); act = ""; await wait(0.2)
	# разговор и лавка
	put(-9.6, -1.4, Vector3(-9.6, 0, -3)); await wait(0.1); check("рядом торговец", life.near != null and life.near.id == "trader")
	await tap(KEY_G); check("заговорил", life.busy() and life.talk.visible and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE or DisplayServer.get_name() == "headless" and life.talk.visible)
	var p0 := h.global_position; h.set_brain(PlayerBrain.new()); (h.brain as PlayerBrain).camera = duel.camera
	key(KEY_S, true); await wait(0.3); key(KEY_S, false); check("пока говорит, стоит", h.global_position.distance_to(p0) < 0.05)
	check("в ответе деньги: %s" % Talks.fill("{coins}"), Talks.fill("{coins}") == "150 монет")
	await tap(KEY_2); check("второй ответ ведёт дальше", life._line == "from" and life.talk.visible)
	await tap(KEY_1); check("лавка открылась из разговора", life.shop.visible and not life.talk.visible and life.busy())
	var shop := life.shop; shop.open("smith"); shop._choose("head", "helmet"); check("примерка не надевает", not Wardrobe.worn.has("head") and shop._stage != null)
	Purse.coins = Purse.price("helmet") - 1; shop.refresh(); shop._buy(); check("не хватает денег: не продал", not Purse.has("helmet"))
	Purse.coins = 1000; shop._buy(); check("купил и надел", Purse.has("helmet") and Wardrobe.worn.get("head") == "helmet" and Purse.coins == 1000 - Purse.price("helmet"))
	check("шлем даёт здоровье: %.0f" % h.hp_max, h.hp_max == Balance.HP + Wardrobe.THINGS.helmet.gives.hp)
	shop._sell(); check("продал за полцены и снял", not Purse.has("helmet") and not Wardrobe.worn.has("head") and Purse.coins == 1000 - Purse.price("helmet") + Purse.back("helmet"))
	check("торговец: %s, шляп %d" % [Shop.KEEPERS.trader.shelves.keys(), Shop.wares("trader", "head").size()], not Shop.KEEPERS.trader.shelves.has("potions") and Shop.KEEPERS.trader.shelves.size() == 3 and Shop.wares("trader", "head").size() == 6)
	var sold := []; for q: String in Shop.KEEPERS: for sh: String in Shop.KEEPERS[q].shelves: sold.append_array(Shop.wares(q, sh))
	check("каждая вещь у кого-то одного, щитов нет: %d" % sold.size(), Wardrobe.THINGS.keys().all(func(id: String) -> bool: return sold.count(id) == (1 if Purse.sold(id) and Wardrobe.THINGS[id].place != "left" else 0)))
	await tap(KEY_ESCAPE); check("из лавки обратно в разговор", not shop.visible and life._line == "after" and life.talk.visible)
	await tap(KEY_ESCAPE); check("Esc закончил разговор, меню не выскочило", not life.busy() and not duel.menu.visible)
	Purse.owned = {hat = true}; Purse.strict = true; check("только купленное: %s" % [Purse.allowed(Wardrobe.of("head"))], str(Purse.allowed(Wardrobe.of("head"))[0]) == "hat" and Purse.allowed(Wardrobe.of("head")).size() == 1 and Purse.allowed(Wardrobe.of("look")).size() == 2); Purse.strict = false
	# стражник ведёт на бой, за врагов платят
	put(-17.0, 2.0, Vector3(-15.6, 0, 2.6)); await wait(0.1); await tap(KEY_G); check("говорит %s" % (life._with.id if life._with else "никто"), life._with != null and life._with.id == "guard")
	Roster.all["arena"] = Roster.clean([{kind = "mage", level = 2}, {kind = "sword"}])
	await tap(KEY_2); await wait(2.0); check("дорога на арену: там бой", duel.arena.id == "arena" and not duel.visiting and not life.on and duel.team.size() == 2 and not h.orders.is_valid() and h.potions == Balance.POTIONS)
	var c := Purse.coins; for f_ in duel.enemies(): f_.control = true; f_.take_hit(Hit.make(Hit.Kind.SLAM, 9999.0, h, f_.chest()))
	check("за мага и рыцаря %d" % (Purse.coins - c), Purse.coins - c == Purse.MAGE_PAY[1] + Purse.PAY.sword and duel.state == Duel.State.WON)
	duel.train(); await wait(0.2); c = Purse.coins; h.endless_hp = true; for f_ in duel.enemies(): f_.endless_hp = false; f_.take_hit(Hit.make(Hit.Kind.SLAM, 9999.0, h, f_.chest()))
	check("на тренировке не платят", Purse.coins == c)
	duel.visit(); await wait(0.3); check("снова в деревне", life.on and duel.team.is_empty() and duel.arena.id == "village"); duel.start(); await wait(0.2); check("из деревни в бой", not life.on and duel.arena.id == "arena")
	Wardrobe.worn = worn; Wardrobe._save(); finish()
