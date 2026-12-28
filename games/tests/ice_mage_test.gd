extends "res://tests/bench.gd"
## Ледяной маг: у каждого уровня свои скиллы и облик, чужой магии нет, прежняя голова после смены молчит.
## godot --headless --fixed-fps 120 --path . res://tests/ice_mage_test.tscn
const ICE := AILevel.School.ICE
func used() -> Array: return Score.ROWS.map(func(r: Array) -> String: return r[0]).filter(func(id: String) -> bool: return duel.foe_score.used[id] > 0.0)
## Бой с героем, который стоит и не умирает. Что маг успел применить. until: чего ждём, если за secs он до этого не дошёл (но не дольше трёх сроков). near: герой каждую секунду подходит на столько метров.
func fight(rank: int, secs: float, until := func() -> bool: return true, near := 0.0) -> Array:
	Roster.list = [Roster.one(Roster.MAGE, rank, ICE)]; duel.start()
	while duel.state != Duel.State.FIGHT: await get_tree().physics_frame
	f = duel.foe
	for i in int(secs) * 3:
		if i >= int(secs) and until.call(): break
		h.hp = h.hp_max
		if near > 0.0: h.global_position = f.global_position + (Vector3.ZERO - f.global_position).normalized() * near
		await wait(1.0)
	return used()
func _ready() -> void:
	Rules.use("new"); Settings.map = "arena"; crew(2)
	duel = (load("res://scenes/duel.tscn") as PackedScene).instantiate(); add_child(duel)
	while not duel.menu.visible: await get_tree().process_frame
	h = duel.hero; duel.menu.close(); h.set_brain(Brain.new())
	for rank in [1, 2, 3]:
		var mine: Array = IceWits.skills(rank).map(func(p: int) -> String: return IceWits.ID[p])
		var enough := func() -> bool: var u := used(); return mine.filter(u.has).size() >= 2 and (rank == 1 or u.has("shatter"))      # раскол: копит лёд и взрывает
		var got: Array = await fight(rank, 40.0, enough)
		var alien := got.filter(func(id: String) -> bool: return not mine.has(id) and not id in ["fist", "fists", "punch", "melee", "shield"])
		check("уровень %d: применил %s, чужого %s" % [rank, got, alien], alien.is_empty() and enough.call())
	# враг стоит под щитом: оковы ломают его, при любом из правил, где они это умеют
	for at: float in [0.25, 1.0]:
		Balance.SHACKLES_HEAVY_AT = at; var broke := [0]
		var up := Hands.new(); up.does = func(it: Intent) -> void: h.endless_mana = true; it.shield = Engine.get_physics_frames() % 60 > 2      # сломанный щит встаёт только от нового нажатия
		h.set_brain(up); var count := func(x: Hit) -> void: broke[0] += int(x.skill == "shackles")
		h.shield_broken.connect(count); await fight(3, 25.0); h.shield_broken.disconnect(count)
		check("оковы ломают щит с заряда %.2f: %d раз" % [at, broke[0]], broke[0] > 0)
	Balance.SHACKLES_HEAVY_AT = 0.25; h.endless_mana = false; h.set_brain(Brain.new())
	Balance.FOE_ICE_ALL = true
	check("правило «все ледяные»: %d скиллов" % IceWits.skills(1).size(), IceWits.skills(1).size() == IceWits.ID.size())
	var both := func() -> bool: var u := used(); return u.has("ice_breath") and u.has("ice_spikes")
	var all: Array = await fight(3, 30.0, both, 3.0)
	check("со всеми скиллами дышит льдом и растит клыки: %s" % [all], both.call())
	Balance.FOE_ICE_ALL = false
	# голову меняют, пока каст идёт
	var ears := func() -> int: return f.spell_cast.get_connections().size()
	var before: int = ears.call(); f.set_brain(Brain.new()); await wait(0.1)
	check("прежняя голова больше не слышит кастов: слушателей было %d, стало %d" % [before, ears.call()], ears.call() == before - 1)
	# страница расстановки знает цвет каждой стихии
	for s in AILevel.SCHOOLS.size(): check("цвет на расстановке: %s" % Placement.tint(Roster.one(Roster.MAGE, 1, s)), true)
	check("цветов на странице хватает", load("res://scripts/ui/pages/foes_page.gd").COLORS.size() == AILevel.SCHOOLS.size())
	finish()
