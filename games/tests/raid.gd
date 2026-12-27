extends Node
## Бот проходит аванпост от костра до знамени в настоящей игре, без картинки. Показывает, не застревает ли кто и насколько это трудно. Запуск:
## godot --headless --fixed-fps 60 --path . res://tests/raid.tscn -- map=outpost n=4 knights=4 mage=2 posts=0 [log=1]
class Raider extends CrowdBot:
	var all := Callable(); var stay := false
	func _near(f: Fighter) -> bool:
		var far := Place.flat(f.global_position).distance_to(Place.flat(mage.global_position))
		return f.alive() and far < 11.0 and not Combat.wall_between(mage, mage.chest(), f.chest())
	func think(it: Intent, dt: float) -> void:
		var live: Array = all.call()
		foes.assign(live.filter(_near))
		var goal := Place.now.banner_at
		if not foes.is_empty() and not (foes.size() == 1 and foes[0] is Mage and _flat(foes[0].global_position).distance_to(_flat(mage.global_position)) > 8.0): super(it, dt); return
		_target = null
		it.aim = mage.chest() + mage.facing() * 4.0
		if mage.hp < 60.0 and mage.potions > 0 and mage.act == Mage.Act.NONE: it.potion = true; return
		if stay: return
		var at := _flat(mage.global_position)
		if not live.is_empty():
			live.sort_custom(func(a: Fighter, b: Fighter) -> bool: return _road(at, a) < _road(at, b))
			goal = _flat((live[0] as Fighter).global_position)
		if at.distance_to(goal) < 1.0: return
		var to := Place.now.toward(at, goal, Balance.BODY_RADIUS, 1.0) - at
		it.move = Vector2(to.x, to.z).limit_length(1.0)
		it.aim = mage.chest() + to.normalized() * 4.0
	func _road(at: Vector3, f: Fighter) -> float: return absf(at.z - f.global_position.z) + 0.3 * absf(at.x - f.global_position.x)

var duel: Duel; var o := {"n": "4", "knights": "4", "mage": "2", "posts": "0", "log": "0", "limit": "150"}
var bot := Raider.new(); var t := 0.0; var res: Array = []; var _say := 0.0; var _still := {}; var worst := 0.0; var who := ""
func _ready() -> void:
	for a in OS.get_cmdline_user_args(): var kv := a.split("="); o[kv[0]] = kv[1]
	Settings.knights = int(o.knights); Settings.level = int(o.mage); Settings.seen_intro = true
	Kit.slots.assign(["bolt", "fireball", "flame", "vortex", "shield"]); Rules.use("new")
	duel = (load("res://scenes/duel.tscn") as PackedScene).instantiate(); add_child(duel)
	for i in 5: await get_tree().process_frame
	duel.pack = int(o.knights); duel.pick = int(o.mage); (duel.arena as Outpost).layout = int(o.posts)
	duel.menu.close(); duel.start(int(o.mage))
	bot.all = func() -> Array: return duel.enemies().filter(func(f: Fighter) -> bool: return f.alive())
	bot.sips = true; duel.hero.set_brain(bot)
	duel.siege.trophy.taken.connect(func() -> void: _end(true))
	duel.hero.died.connect(func(h: Hit) -> void: _end(false, Hit.Kind.keys()[h.kind]))
func _end(won: bool, by := "") -> void:
	var left := duel.enemies().filter(func(f: Fighter) -> bool: return f.alive())
	res.append([won, t, duel.hero.hp, left.size()])
	print("%d: %s за %.0f с, здоровья %d, зелий %d, врагов осталось %d %s" % [res.size(), "взял" if won else "погиб", t, duel.hero.hp, duel.hero.potions, left.size(), by])
	t = 0.0
	if res.size() >= int(o.n): _sum(); return
	if won: await get_tree().create_timer(1.0).timeout; duel.next()
func _sum() -> void:
	print("взял %d из %d, в среднем %.0f с; дольше всего стоял на месте в бою: %.1f с %s" % [res.filter(func(r: Array) -> bool: return r[0]).size(), res.size(), res.reduce(func(s: float, r: Array) -> float: return s + r[1], 0.0) / res.size(), worst, who])
	get_tree().quit()
func _physics_process(dt: float) -> void:
	if duel == null or duel.siege == null or duel.state != Duel.State.FIGHT: return
	t += dt; _say += dt
	# рыцарь в бою стоит, а до героя далеко: застрял
	for k in duel.enemies():
		if k is Knight and k.alive() and duel.siege.garrison.mood_of(k) == Garrison.Mood.FIGHT and k.velocity.length() < 0.4 and k.global_position.distance_to(duel.hero.global_position) > 4.5: _still[k] = _still.get(k, 0.0) + dt
		else: _still[k] = 0.0
		if _still[k] > worst: worst = _still[k]; who = "(%.1f %.1f), герой (%.1f %.1f)" % [k.global_position.x, k.global_position.z, duel.hero.global_position.x, duel.hero.global_position.z]
	if o.log == "1" and _say > 2.0:
		_say = 0.0
		print("  %.0f с: герой %d (%.1f %.1f) %s" % [t, duel.hero.hp, duel.hero.global_position.x, duel.hero.global_position.z, " | ".join(duel.siege.garrison.guards.map(func(g: Garrison.Guard) -> String: return "%s %d %s (%.1f %.1f)" % ["маг" if g.who is Mage else "р", g.who.hp, Garrison.Mood.keys()[g.mood], g.who.global_position.x, g.who.global_position.z] if g.who.alive() else "-"))])
	if t > float(o.limit): print("  время вышло, герой (%.1f %.1f)" % [duel.hero.global_position.x, duel.hero.global_position.z]); _end(false, "ВРЕМЯ"); duel.start(int(o.mage))
