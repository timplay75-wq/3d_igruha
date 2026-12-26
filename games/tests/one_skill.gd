extends Node
## Насколько силён один скилл. Герой по сценарию бьёт только им, маг дерётся как обычно.
## B.SWEEP_COST=35 меняет число баланса на этот запуск (только static var), foe_edge=2 строку меню правил.
## win=0: оба бессмертны, считаем попадания. win=1: честные бои, считаем победы. Сравнивай с прежними скиллами: flame, fireball.
## godot --headless --fixed-fps 60 --path . res://tests/one_skill.tscn -- skill=drill lv=3 school=0 n=20 win=0
const Hands := preload("res://tests/hands.gd")
const NEAR := {sweep = 3.6, wave = 6.0, blade = 5.5, bolt = 8.0, pillar = 8.0, rift = 8.0, gust = 4.0, drill = 11.0, fireball = 11.0, flame = 4.5}
const FLY := {drill = 0.1, fireball = 0.5, wave = 0.4, blade = 0.2, bolt = 0.35, pillar = 1.0, rift = 0.55, gust = 0.12, sweep = 0.26, flame = 0.1}
var duel: Duel; var skill := "drill"; var lv := 3; var school := 0; var n := 20; var win := 0; var tune := {}; var picks := {}
var side := 1.0; var side_for := 0.0; var rest := false; var dash_in := 0.0
func _ready() -> void:
	for s in OS.get_cmdline_user_args():
		var kv := s.split("=")
		if kv.size() < 2: continue
		if kv[0].begins_with("B."): tune[kv[0].trim_prefix("B.")] = float(kv[1])
		elif Rules.chosen.has(kv[0]): picks[kv[0]] = int(kv[1])
		else: set(kv[0], kv[1] if kv[0] == "skill" else int(kv[1]))
	Rules.use("new"); Kit.slots.assign(Kit.BOTH); seed(5)
	for k: String in picks: Rules.pick(k, picks[k])
	for k: String in tune: (Balance as GDScript).set(k, tune[k])
	duel = (load("res://scenes/duel.tscn") as PackedScene).instantiate(); add_child(duel)
	while not duel.menu.visible: await get_tree().process_frame
	duel.menu.close(); Settings.school = school as AILevel.School
	var b := Hands.new(); b.does = _act; duel.hero.set_brain(b)
	var who := "%s по магу %d уровня, стихия %d %s: " % [skill, lv, school, str(tune if tune else "") + str(picks if picks else "")]
	if win == 0:
		await _begin()
		while duel.score.used[skill] < n and duel.time < 200.0:
			await get_tree().physics_frame
			for m: Mage in [duel.hero, duel.foe]: m.hp = Balance.HP; m.burn_left = 0.0
			duel.hero.mana = Balance.MANA
		print(who, "попал %d из %d за %.0f с" % [duel.score.hit[skill], duel.score.used[skill], duel.time])
	else:
		var won := 0; var sum := 0.0; var used := 0.0; var hit := 0.0
		for i in n:
			await _begin()
			while duel.state == Duel.State.FIGHT and duel.fight_time < 120.0: await get_tree().physics_frame
			won += int(duel.state == Duel.State.WON); sum += duel.fight_time; used += duel.score.used[skill]; hit += duel.score.hit[skill]
		print(who, "победил %d из %d, бой %.0f с, за бой ударов %.1f, попало %.0f%%" % [won, n, sum / n, used / n, 100.0 * hit / maxf(used, 1.0)])
	get_tree().quit()
func _begin() -> void:
	duel.start(lv)
	while duel.state != Duel.State.FIGHT: await get_tree().physics_frame
## Подходит на свою дальность, целится с упреждением наполовину, как целится человек. Кончилась мана: держится подальше и ждёт.
func _act(it: Intent) -> void:
	var h := duel.hero; var f := duel.foe; var dt := 1.0 / Engine.physics_ticks_per_second
	var to := f.global_position - h.global_position; to.y = 0.0
	var at: Vector3 = f.global_position + f.velocity * FLY[skill] * 0.5
	var see := not Combat.wall_between(h, h.chest(), f.chest()); var busy := h.act != Mage.Act.NONE
	it.aim = at + Vector3.UP * 1.1; it.ground = at
	side_for -= dt; dash_in -= dt
	if side_for < 0.0: side_for = randf_range(0.4, 1.4); side = -side
	if h.mana < 12.0 and not busy: rest = true
	elif h.mana > 70.0: rest = false
	var way := to.normalized(); var across := Vector3(-way.z, 0, way.x) * side
	var close: bool = to.length() < NEAR[skill] and see
	var go := across if close else way + across * 0.5
	if rest: go = across - way * (1.0 if to.length() < 9.0 else 0.0)
	it.move = Vector2(go.x, go.z).normalized()
	if rest:
		if h.hp < 60.0 and h.potions > 0 and to.length() > 7.0: it.potion = true
		return
	if not close and see and to.length() > NEAR[skill] + 1.0 and dash_in < 0.0 and h.dash_charges >= 1.0 and not busy: it.dash = true; dash_in = 0.5
	match skill:
		"drill", "fireball": it.set(skill, h.charge < 1.0 or not close)
		"flame": it.flame = close
		_: it.set(skill, close and h.mana >= h.skill_cost(Mage.Skill[skill.to_upper()]))
