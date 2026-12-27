extends "res://tests/bench.gd"
## Как отряд дерётся сообща: обступает, держится дальше заклинаний, уходит по замаху и отскакивает. Без картинки.
## godot --headless --fixed-fps 120 --path . res://tests/team_test.tscn
var place_: Place; var hero: Mage; var squad: Squad; var team: Array[Knight] = []; var hopped := 0; var aimed := Vector3.FORWARD

## Герой в середине, враги дугой перед ним.
func call_out(ids: Array, far := 8.4) -> void:
	for x: Node in team: x.queue_free()
	if squad: squad.queue_free()
	await get_tree().physics_frame
	for g: String in ["projectiles", "pillars", "fields"]: for x in get_tree().get_nodes_in_group(g): x.queue_free()
	team.clear(); hopped = 0; act = ""
	squad = Squad.new(); add_child(squad)
	hero.reset(Vector3.ZERO, Vector3.FORWARD); hero.control = true
	for i in ids.size():
		var k := Foes.make(ids[i]); add_child(k); team.append(k); k.endless_hp = true
		k.reset(Squad.start_at(i, ids.size(), Vector3.ZERO, far), Vector3.ZERO); k.control = true
		k.act_started.connect(func(a: Knight.Act) -> void: if a == Knight.Act.HOP: hopped += 1)
	squad.gather(team, hero, [])
## Самый широкий угол вокруг героя, где никого нет.
func hole() -> float:
	var a := team.map(func(k: Knight) -> float: return rad_to_deg(atan2(k.global_position.x, k.global_position.z))); a.sort()
	var most: float = 360.0 - a[-1] + a[0]
	for i in a.size() - 1: most = maxf(most, a[i + 1] - a[i])
	return most
## Сколько раз из n один враг ушёл от удара, который герой бьёт в него с dist метров.
func dodged(id: String, skill: String, dist: float, n := 12) -> int:
	var out := 0
	for i in n:
		await call_out([id], dist)
		var hurt := [false]; team[0].hurt.connect(func(h_: Hit, _d: float) -> void: if h_.source == hero: hurt[0] = true)
		team[0].endless_hp = false
		await wait(0.5); act = skill; await wait(0.06); act = ""; await wait(1.1)
		if not hurt[0]: out += 1
	return out
func _ready() -> void:
	Rules.use("new"); seed(3)
	var fx := Node3D.new(); add_child(fx); Fx.world = fx
	place_ = Maps.build("arena"); add_child(place_)
	hero = Mage.new(); hero.is_player = true; hero.endless_hp = true; hero.endless_mana = true; add_child(hero)
	var b := Hands.new(); b.does = func(it: Intent) -> void:
		if hero.act == Mage.Act.NONE: aimed = team[0].chest() if not team.is_empty() else Vector3.FORWARD      # рука живого игрока за прыжком не поспевает
		it.aim = aimed; it.ground = aimed
		if act != "": it.set(act, true)
	hero.set_brain(b)
	var crowd := ["heavy", "heavy", "heavy", "heavy", "heavy", "archer", "archer", "archer", "archer", "archer"]
	await call_out(crowd); await wait(6.0); var wide := hole()
	Rules.pick("kn_team", 1); await call_out(crowd); await wait(6.0); var was := hole(); Rules.use("new")
	check("десять врагов обступили: самый широкий просвет %.0f°, без команды %.0f°" % [wide, was], wide < 100.0)
	var stood := func() -> float:                                      # на каком расстоянии в среднем стоят те, кто ждёт
		await call_out(crowd); squad._tricks["wave"] = [Balance.WAVE_RANGE, Balance.WAVE_COST]; await wait(8.0)
		var rest := team.filter(func(k: Knight) -> bool: return Squad.head(k).role != KnightBrain.Role.PRESS)
		return rest.reduce(func(sum: float, k: Knight) -> float: return sum + Vector2(k.global_position.x, k.global_position.z).length(), 0.0) / rest.size()
	Rules.pick("kn_team", 1); var close: float = await stood.call(); Rules.use("new"); var away: float = await stood.call()
	check("волну видели: ждущие стоят в %.1f м, без команды в %.1f м" % [away, close], away > Balance.WAVE_RANGE and away > close + 0.8)
	check("мана есть: круг %.1f м" % squad.ring(), squad.ring() > Balance.WAVE_RANGE)
	hero.endless_mana = false; hero.mana = 0.0
	check("маны нет: круг %.1f м" % squad.ring(), is_equal_approx(squad.ring(), Squad.RING.x))
	hero.endless_mana = true
	await call_out(["archer"], 7.0); act = "wave"; await wait(0.05); squad._study(); act = ""
	check("отряд запомнил волну по замаху", squad._tricks.has(Mage.Act.WAVE))
	await call_out(["archer"], 7.0); check("новый бой: забыл", squad._tricks.is_empty())
	var on := await dodged("archer", "wave", 6.5); Rules.pick("kn_reads", 1); Rules.pick("kn_hops", 1)
	var off := await dodged("archer", "wave", 6.5); Rules.use("new")
	check("лучник ушёл от волны %d раз из 12, раньше %d" % [on, off], on >= off + 3)
	on = await dodged("sword", "wave", 5.0); Rules.pick("kn_reads", 1); Rules.pick("kn_hops", 1)
	off = await dodged("sword", "wave", 5.0); Rules.use("new")
	check("рыцарь с мечом ушёл от волны %d раз из 12, раньше %d" % [on, off], on >= off)
	for id: String in ["heavy", "shield"]: await call_out([id]); check("%s не отскакивает" % id, not team[0].can_hop())
	await call_out(["sword"], 6.0); var at := team[0].global_position
	team[0].orders = func(it: Intent, _dt: float) -> bool: it.hop = true; it.move = Vector2(1, 0); return true
	await wait(0.4); var went := team[0].global_position - at
	check("прыжок %.2f м вбок, второй сразу нельзя (%d)" % [went.x, hopped], hopped == 1 and went.x >= Balance.HOP_FAR * 0.9)
	await call_out(["sword"], 6.0); team[0].bound_left = 1.0; check("ноги примёрзли: не прыгнет", not team[0].can_hop())
	Fx.world = null
	finish()
