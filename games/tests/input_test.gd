extends Node
## Проверка управления без картинки: жмём клавиши, как это сделал бы человек, и смотрим, что делает маг.
## godot --headless --path . res://tests/input_test.tscn
var duel: Duel; var ok := 0; var bad := 0; var got := {}; var dealt := 0.0; var keep := false
func _process(_dt: float) -> void: if keep: duel.foe.hp = 100.0
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Settings.reset_keys(false); Settings.map = "arena"; Roster.list = Roster.clean([{kind = "mage"}]); Settings.grow = true; Rules.use("new"); Kit.slots.assign(Kit.FIRE)
	duel = (load("res://scenes/duel.tscn") as PackedScene).instantiate()
	add_child(duel)
	while not duel.menu.visible: await get_tree().process_frame
	_run()
func check(what: String, yes: bool) -> void:
	if yes: ok += 1
	else: bad += 1
	print(("  да   " if yes else "  НЕТ  "), what)
func key(k: int, down: bool) -> void:
	var e := InputEventKey.new(); e.physical_keycode = k as Key; e.keycode = k as Key; e.pressed = down; Input.parse_input_event(e)
func mouse(b: int, down: bool) -> void:
	var e := InputEventMouseButton.new(); e.button_index = b as MouseButton; e.pressed = down; e.position = _at; e.global_position = _at; Input.parse_input_event(e)
var _at := Vector2.ZERO
func point(p: Vector2) -> void:
	_at = get_window().get_final_transform() * p
	var e := InputEventMouseMotion.new(); e.position = _at; e.global_position = _at; Input.parse_input_event(e)
func wait(s: float) -> void: await get_tree().create_timer(s, true).timeout
func tap(k: int, s := 0.05) -> void:
	key(k, true); await wait(s); key(k, false); await wait(0.02)
## Нажать кнопку в меню по надписи. Первая подходящая сверху вниз.
func press(text: String) -> void:
	for b in duel.menu._root.find_children("*", "Button", true, false):
		if (b as Button).text == text and not b.is_queued_for_deletion():
			(b as Button).pressed.emit()
			return
	check("в меню есть кнопка «%s»" % text, false)
func _run() -> void:
	var h := duel.hero
	h.act_started.connect(func(a: int) -> void: got[Mage.Act.keys()[a]] = got.get(Mage.Act.keys()[a], 0) + 1)
	check("открылась заставка", duel.menu.visible and duel.state == Duel.State.TITLE)
	await wait(0.2)
	key(KEY_ENTER, true); await wait(0.05); key(KEY_ENTER, false)
	await wait(0.2)
	check("Enter на заставке начинает бой", duel.state == Duel.State.INTRO)
	await wait(1.6)
	check("бой начался", duel.state == Duel.State.FIGHT)
	var ai := duel.foe.brain; var idle := Brain.new(); idle.mage = duel.foe; duel.foe.brain = idle            # враг стоит, чтобы не мешал
	keep = true; duel.foe.hurt.connect(func(_h: Hit, d: float) -> void: dealt += d)
	var p0 := h.global_position
	key(KEY_D, true); await wait(0.4); key(KEY_D, false)
	check("D ведёт вправо (%.1f м)" % (h.global_position.x - p0.x), h.global_position.x > p0.x + 1.2)
	p0 = h.global_position; key(KEY_W, true); await wait(0.4); key(KEY_W, false)
	check("W ведёт вверх", h.global_position.z < p0.z - 1.2)
	p0 = h.global_position; key(KEY_A, true); await wait(0.3); key(KEY_A, false)
	check("A ведёт влево", h.global_position.x < p0.x - 0.8)
	p0 = h.global_position; key(KEY_S, true); await wait(0.3); key(KEY_S, false)
	check("S ведёт вниз", h.global_position.z > p0.z + 0.8)
	await wait(0.2)
	var cam := duel.camera
	point(cam.unproject_position(h.global_position + Vector3(5, Balance.CHEST, 0))); await wait(0.3)
	check("маг смотрит туда, куда наведена мышь (вправо), угол %.0f" % rad_to_deg(h.yaw), absf(angle_difference(h.yaw, PI / 2)) < 0.12)
	point(cam.unproject_position(duel.foe.chest())); await wait(0.3)
	var to := duel.foe.global_position - h.global_position
	check("наведено на врага: ошибка %.1f градуса" % rad_to_deg(h.facing().angle_to(to)), rad_to_deg(h.facing().angle_to(to)) < 2.0)
	await tap(KEY_E); await wait(0.9)
	check("E: мана-снаряд долетел, урон %.0f" % dealt, got.get("BOLT", 0) == 1 and dealt == Balance.BOLT_DAMAGE)
	got.clear(); key(KEY_E, true); await wait(1.3); key(KEY_E, false); await wait(0.4)
	check("держать E: стреляет подряд (%d)" % got.get("BOLT", 0), got.get("BOLT", 0) >= 3)
	dealt = 0.0; h.mana = 100.0
	key(KEY_R, true); await wait(0.8); var c := h.charge; key(KEY_R, false); await wait(1.4)
	check("R: фаербол заряжается пока держишь (заряд %.2f) и летит, урон %.0f" % [c, dealt], c > 0.4 and dealt > 25.0)
	h.mana = 100.0; key(KEY_F, true); await wait(0.5); var fl := h.flaming; key(KEY_F, false); await wait(0.3)
	check("F: огнемёт горит, пока держишь", fl and not h.flaming)
	h.mana = 100.0; got.clear(); await tap(KEY_Z); await wait(0.6)
	check("Z: столб огня поставлен", got.get("PILLAR", 0) == 1 and get_tree().get_nodes_in_group("pillars").size() == 1)
	h.mana = 100.0; await tap(KEY_X); await wait(0.1); var up := h.shield; await tap(KEY_X); await wait(0.1)
	check("X: щит включается и выключается", up and not h.shield)
	h.hp = 40.0; await tap(KEY_Q); await wait(1.3)
	check("Q: зелье лечит (стало %.0f, осталось %d)" % [h.hp, h.potions], h.hp > 80.0 and h.potions == 2)
	p0 = h.global_position; key(KEY_A, true); await tap(KEY_SPACE); await wait(0.25); key(KEY_A, false)
	check("Пробел: рывок в сторону движения (%.1f м)" % p0.distance_to(h.global_position), p0.x - h.global_position.x > Balance.DASH_DISTANCE * 0.9)
	got.clear(); mouse(2, true); await wait(0.05); mouse(2, false); await wait(0.3)
	check("ПКМ: тоже рывок", got.get("DASH", 0) == 1)
	got.clear(); mouse(1, true); await wait(1.0); mouse(1, false); await wait(0.4)
	check("ЛКМ: серия кулаков (%d)" % got.get("PUNCH", 0), got.get("PUNCH", 0) >= 3)
	# русская раскладка: физическая клавиша та же, символ другой
	var e := InputEventKey.new(); e.physical_keycode = KEY_E; e.keycode = 0x423 as Key; e.unicode = 0x443; e.pressed = true; got.clear(); h.mana = 100.0; Input.parse_input_event(e); await wait(0.1); e = e.duplicate(); e.pressed = false; Input.parse_input_event(e); await wait(0.2)
	check("в русской раскладке E работает", got.get("BOLT", 0) >= 1)
	key(KEY_ESCAPE, true); key(KEY_ESCAPE, false); await wait(0.1)
	check("Esc: пауза", get_tree().paused and duel.menu.visible)
	key(KEY_ESCAPE, true); key(KEY_ESCAPE, false); await wait(0.1)
	check("Esc ещё раз: игра идёт дальше", not get_tree().paused and not duel.menu.visible)
	# назначение клавиши
	Settings.bind_key("bolt", 0, KEY_T); got.clear(); h.mana = 100.0; await tap(KEY_T); await wait(0.2); var t := got.get("BOLT", 0) as int; await tap(KEY_E); await wait(0.2)
	check("переназначил снаряд на T: T стреляет, E больше нет", t == 1 and got.get("BOLT", 0) == 1)
	Settings.bind_key("flame", 0, KEY_T)
	check("занятая клавиша переезжает к новому действию", Settings.codes("bolt")[0] == null and Settings.codes("flame")[0] == KEY_T)
	Settings.reset_keys()
	# победа и смерть
	duel.foe.brain = ai; keep = false
	duel.foe.take_hit(Hit.make(Hit.Kind.BOLT, 500.0, h, duel.foe.chest())); await wait(0.2)
	check("враг умер: победа", duel.state == Duel.State.WON)
	await wait(1.0); await tap(KEY_G); await wait(0.2)
	check("победу случайно не проскочить: сразу после боя клавиша ничего не делает", duel.state == Duel.State.WON)
	await wait(1.4); await tap(KEY_G); await wait(0.2)
	check("любая клавиша: следующий противник, уровень %d" % duel.level, duel.state == Duel.State.INTRO and duel.level == 2)
	await wait(1.6); h.take_hit(Hit.make(Hit.Kind.BOLT, 500.0, duel.foe, h.chest())); await wait(0.1)
	check("герой умер", duel.state == Duel.State.LOST)
	await wait(1.7); await tap(KEY_G); await wait(0.2)
	check("после смерти тот же противник, здоровье %.0f и зелья %d" % [h.hp, h.potions], duel.state == Duel.State.INTRO and duel.level == 2 and h.hp == 100.0 and h.potions == 3)
	# правила и тренировка
	await wait(1.6)
	await tap(KEY_TAB)
	check("Tab в бою открывает правила, бой стоит", duel.menu.visible and duel.menu.page == "rules" and get_tree().paused)
	press("1,5 с"); press("5 с")
	check("нажал варианты: заряд %.1f с, земля горит %.1f с, набор «%s»" % [Balance.FIREBALL_CHARGE, Balance.PILLAR_BURN_TIME, Rules.current()], Balance.FIREBALL_CHARGE == 1.5 and Balance.PILLAR_BURN_TIME == 5.0 and Rules.current() == "mine")
	press("Как было")
	check("«Как было»: рывок %.1f м, снаряд %.0f м/с, кулаки %s" % [Balance.DASH_DISTANCE, Balance.BOLT_SPEED, Balance.PUNCH_DAMAGE], Balance.DASH_DISTANCE == 4.0 and Balance.BOLT_SPEED == 18.0 and Balance.PUNCH_DAMAGE[2] == 8.0 and Rules.current() == "old")
	press("Мои")
	check("«Мои» помнят смесь", Balance.FIREBALL_CHARGE == 1.5 and Balance.PILLAR_BURN_TIME == 5.0 and Rules.current() == "mine")
	Rules.use("old"); Rules.mine = {}; Settings._load_rules()
	check("после перезапуска правила те же", Rules.current() == "mine" and Balance.PILLAR_BURN_TIME == 5.0 and Rules.mine.size() == Rules.TABLE.size())
	press("Новые")
	await tap(KEY_TAB)
	check("Tab ещё раз: бой идёт дальше", not duel.menu.visible and not get_tree().paused and Rules.current() == "new")
	duel.train(); await wait(0.3)
	check("тренировка началась сразу", duel.training and duel.state == Duel.State.FIGHT and h.control)
	await tap(KEY_TAB); press("Противники"); await wait(0.05); press("архимаг"); press("Тренировка"); await wait(0.05); press("стоят"); await tap(KEY_TAB); await wait(0.1)
	check("маг на тренировке: стоит, %s" % duel.foe_level().title, duel.ai().drill == AIBrain.Drill.STAND and duel.level == 3)
	h.global_position = duel.foe.global_position + Vector3(0, 0, 5); h.yaw = PI
	point(cam.unproject_position(duel.foe.chest())); await wait(0.5); point(cam.unproject_position(duel.foe.chest())); await wait(0.2)
	duel.reset_score(); h.mana = 100.0; await tap(KEY_E); await wait(0.7)
	check("счёт: снаряд %s, урон %.0f" % [duel.score.words("bolt"), duel.score.damage], duel.score.words("bolt") == "1 из 1" and duel.score.damage >= 9.0)
	duel.foe.take_hit(Hit.make(Hit.Kind.BOLT, 500.0, h, duel.foe.chest())); await wait(0.1)
	check("бессмертный маг на тренировке жив (%.0f)" % duel.foe.hp, duel.foe.alive() and duel.state == Duel.State.FIGHT)
	await wait(3.0)
	check("и сам лечится (%.0f)" % duel.foe.hp, duel.foe.hp > 95.0)
	await tap(KEY_TAB)
	check("Tab ведёт туда, где был в прошлый раз", duel.menu.page == "practice")
	press("под щитом"); await tap(KEY_TAB); await wait(0.5)
	check("маг под щитом", duel.foe.shield)
	h.mana = 100.0; point(cam.unproject_position(duel.foe.global_position)); await wait(0.1); await tap(KEY_Z); await wait(Balance.PILLAR_CAST + Balance.PILLAR_DELAY + 0.15)
	check("столб ломает щит (набор «новые»)", not duel.foe.shield and duel.score.hit.pillar == 1.0)
	# огненная стена: снаряд сгорает, фаербол пролетает, врага у ближнего края снаряд достаёт
	await tap(KEY_TAB); press("стоят"); await tap(KEY_TAB); await wait(0.1)
	var at := Vector3(0, 0, -4.4)
	for far: float in [4.0, -1.6]:
		for n in get_tree().get_nodes_in_group("pillars"): n.queue_free()
		duel.foe.global_position = at; h.global_position = at + Vector3(0, 0, 8); h.yaw = PI
		var z := FirePillar.spawn(h, at + Vector3(0, 0, far)); z.age = Balance.PILLAR_DELAY
		point(cam.unproject_position(duel.foe.chest())); await wait(0.3); point(cam.unproject_position(duel.foe.chest())); await wait(0.1)
		duel.reset_score(); h.mana = 100.0; await tap(KEY_E); await wait(0.6)
		if far > 0.0:
			check("снаряд сквозь огонь не долетел: %s" % duel.score.words("bolt"), duel.score.words("bolt") == "0 из 1")
			h.mana = 100.0; key(KEY_R, true); await wait(0.6); key(KEY_R, false); await wait(0.7)
			check("фаербол сквозь огонь попал: %s" % duel.score.words("fireball"), duel.score.words("fireball") == "1 из 1")
		else: check("до врага у ближнего края огня снаряд долетает: %s" % duel.score.words("bolt"), duel.score.words("bolt") == "1 из 1")
	# столб мага: только пока его видно на экране
	await tap(KEY_TAB); press("дерутся"); await tap(KEY_TAB)
	duel.ai().knows = [AIBrain.Plan.PILLAR]
	var placed := [0]; duel.foe.pillar_placed.connect(func(_p: FirePillar) -> void: placed[0] += 1)
	for q: Array in [[Vector3(0, 0, 9), Vector3(0, 0, -3), 0], [Vector3(0, 0, 9), Vector3(0, 0, 2.6), 1]]:
		await wait(0.6); placed[0] = 0
		for i in 420:
			h.global_position = q[0]; duel.foe.global_position = q[1]; duel.foe.mana = 100.0; h.hp = 100.0
			await get_tree().physics_frame
		check("маг %s: столбов за 3,5 с %d" % ["на экране" if q[2] else "за краем экрана", placed[0]], placed[0] > 0 if q[2] else placed[0] == 0)
	h.dash_charges = 0.0; duel.foe.dash_charges = 0.0; duel.ai().drill = AIBrain.Drill.STAND; await wait(1.2)
	check("рывок возвращается: у героя %.2f, у мага %.2f" % [h.dash_charges, duel.foe.dash_charges], absf(h.dash_charges / duel.foe.dash_charges - 3.5 / 2.4) < 0.1)
	# файл правил от версии 0.2.0: включаются «Новые», собранное руками остаётся
	var c2 := ConfigFile.new()
	for r in Rules.TABLE: if not r[Rules.ID] in ["pl_wall", "dash_foe"]: for kind: String in ["now", "mine"]: c2.set_value(kind, r[Rules.ID], 1)
	c2.save(Settings.RULES_PATH); Settings._load_rules()
	var first := Rules.current(); Rules.use("mine")
	check("правила прошлой версии: сначала «%s», в «Мои» заряд %.1f с и рывок %.1f м" % [first, Balance.FIREBALL_CHARGE, Balance.DASH_DISTANCE], first == "new" and Balance.FIREBALL_CHARGE == 1.1 and Balance.DASH_DISTANCE == 3.0)
	Rules.use("new"); Settings.save_rules()
	await tap(KEY_TAB); press("В бой"); await wait(0.3)
	check("из тренировки в бой: правила обычные", not duel.training and duel.state == Duel.State.INTRO and not duel.foe.endless_hp)
	print("итог: да %d, нет %d" % [ok, bad])
	get_tree().quit(1 if bad else 0)
