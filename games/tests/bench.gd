extends Node
## Общая часть проверок без картинки: дуэль, руки героя по сценарию, подсчёт урона. Сами проверки в wind_test и cuts_test.
var duel: Duel; var h: Mage; var f: Mage; var ok := 0; var bad := 0; var hits := {}; var own := 0.0; var act := ""
var turn := Vector3.ZERO                ## на сколько герой целит мимо врага
const Hands := preload("res://tests/hands.gd")
func check(what: String, yes: bool) -> void:
	if yes: ok += 1
	else: bad += 1
	print(("  да   " if yes else "  НЕТ  "), what)
func wait(s: float) -> void: for i in int(s * 120.0): await get_tree().physics_frame
func key(k: int, down: bool) -> void:
	var e := InputEventKey.new(); e.physical_keycode = k as Key; e.keycode = k as Key; e.pressed = down; Input.parse_input_event(e)
func got(k: Hit.Kind) -> float: return hits.get(k, 0.0)
## Чистая сцена: герой смотрит на врага, между ними dist метров.
func fresh(dist: float) -> void:
	for g: String in ["projectiles", "pillars", "vortexes", "rifts", "fields"]: for n in get_tree().get_nodes_in_group(g): n.remove_from_group(g); n.queue_free()
	f.reset(Vector3(0, 0, -2), Vector3(0, 0, 9)); h.reset(Vector3(0, 0, -2 + dist), f.position)
	h.control = true; f.control = true; act = ""
	await get_tree().physics_frame
	hits.clear(); own = 0.0
func cast(k: String, s := 0.06) -> void: act = k; await wait(s); act = ""
func fire_at(z: float) -> FirePillar:
	var p := FirePillar.spawn(h, Vector3(0, 0, z)); p.age = Balance.PILLAR_DELAY; return p
func open(kit: Array[String]) -> void:
	Wardrobe.worn = {look = "guy"}; Rules.use("new"); Kit.slots.assign(kit); Settings.reset_keys(false); Settings.map = "arena"; Settings.grow = true; crew(1)
	duel = (load("res://scenes/duel.tscn") as PackedScene).instantiate(); add_child(duel)
	while not duel.menu.visible: await get_tree().process_frame
	h = duel.hero; f = duel.foe
	duel.menu.close(); duel.start(1); await wait(1.7)
	f.set_brain(Brain.new())
## Кто выйдет в следующий бой: маг такой силы (0 без мага), столько рыцарей с мечом и кто ещё.
func crew(mage: int, men := 0, more: Array = []) -> void:
	var all := []
	if mage > 0: all.append({kind = "mage", level = mage})
	for i in men: all.append({kind = "sword"})
	Roster.list = Roster.clean(all + more)
## i-й рыцарь с мечом, даже если в бою его нет.
func man(i := 0) -> Knight: return duel._fighter("sword", i) as Knight
## Дальше руки героя водит сценарий: держит то, что в act, и смотрит на врага.
func take_hands() -> void:
	var b := Hands.new(); b.does = func(it: Intent) -> void:
		it.aim = f.chest() + turn; it.ground = f.global_position + turn
		if act != "": it.set(act, true)
	h.set_brain(b)
	for m: Mage in [h, f]: m.hurt.connect(func(x: Hit, d: float) -> void: if m == f: hits[x.kind] = hits.get(x.kind, 0.0) + d
	else: own += d)
func finish() -> void:
	print("итог: да %d, нет %d" % [ok, bad])
	get_tree().quit(1 if bad else 0)
