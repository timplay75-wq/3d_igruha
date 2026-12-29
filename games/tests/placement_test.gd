extends Node
## Страница расстановки: добавить, перетащить, не пустить в стену, убрать, закрыть. Мышь поддельная, картинки нет.
## godot --headless --fixed-fps 60 --path . res://tests/placement_test.tscn
var good := 0; var bad := 0; var duel: Duel; var page: Placement; var spots: Array[Vector3] = []
func check(what: String, ok: bool) -> void:
	if ok: good += 1
	else: bad += 1
	print("  %s   %s" % ["да " if ok else "НЕТ", what])
func _ready() -> void:
	duel = (load("res://scenes/duel.tscn") as PackedScene).instantiate() as Duel
	add_child(duel)
	await _wait(5)
	Roster.all = {}; Settings.map = "rift"; duel.parade()
	Roster.list = []
	for k: String in ["sword", "sword", "archer"]: Roster.add(k)
	Roster.add("mage", 2, 1)
	await _open()
	print("открылась")
	var real := get_tree().get_nodes_in_group("fighters")
	check("настоящие бойцы спрятаны, панель боя тоже", real.all(func(f: Fighter) -> bool: return not f.visible) and not duel.hud.visible)
	check("кукол столько же, сколько врагов в списке, и в бою их нет", page.dolls.size() == 4 and page.dolls.all(func(f: Fighter) -> bool: return f.visible and not f.is_in_group("fighters") and f.collision_layer == 0))
	check("камера смотрит сверху и видит всю карту", get_viewport().get_camera_3d() == page.cam and _all_seen())
	print("добавить и убрать")
	page.add("heavy", 0)
	check("кнопка «+» добавляет, новый сразу выбран", Roster.list.size() == 5 and Roster.list[4].kind == "heavy" and page.picked == 4)
	for i in 14: page.add("sword", 0)
	check("одного вида сколько угодно", _many("sword") == 16)
	for i in 40: page.add("mage", 1); page.add("shield", 0)
	check("всего не больше %d, магов не больше %d" % [Roster.MOST, Roster.MAGES], Roster.list.size() == Roster.MOST and _many("mage") <= Roster.MAGES)
	spots = page.posts; check("и никто ни на ком не стоит", _apart())
	page.less("mage", 2)
	check("«−» убирает такого же мага, а не любого", _many("mage") > 0 and not Roster.list.any(func(q: Dictionary) -> bool: return q.kind == "mage" and q.level == 2))
	page._clear(); page._changed()
	check("«Убрать всех»", Roster.list.is_empty() and page.dolls.is_empty())
	print("мышь")
	for k: String in ["sword", "shield", "archer"]: page.add(k, 0)
	Roster.add("mage", 3, 2); page.refresh()
	var home := page.posts[0]; var there := page.nearest(home + Vector3(3.0, 0, 2.0), 0)
	var others := [page.posts[1], page.posts[2], page.posts[3]]
	_drag(0, there)
	check("перетащенный стоит там, куда поставили", Roster.list[0].at != null and page.posts[0].distance_to(there) < 0.15)
	check("остальные не сдвинулись", range(3).all(func(i: int) -> bool: return page.posts[i + 1].distance_to(others[i]) < 0.02))
	_press(1); _move(Vector3(0, 0, 0))
	var pit := _bad_spot()
	_move(pit)
	check("над пропастью метка красная", page.bad)
	_release()
	check("а отпустили, и он встал на ближайшую землю", Place.now.fits(page.posts[1]) and page.posts[1].distance_to(pit) < 6.0)
	_drag(2, Place.now.hero_at)
	check("вплотную к герою не поставить", page.posts[2].distance_to(Place.now.hero_at) >= Placement.CLEAR and page.posts[2].distance_to(Place.now.hero_at) < 5.0)
	_drag(3, page.posts[2])
	check("и на другого врага тоже", page.posts[3].distance_to(page.posts[2]) >= Placement.APART)
	var n := Roster.list.size(); var kind: String = Roster.list[2].kind
	_button(MOUSE_BUTTON_RIGHT, page.screen(page.posts[1] + Vector3.UP * 0.8), true)
	check("правая кнопка убирает того, кто под мышью", Roster.list.size() == n - 1 and Roster.list[1].kind == kind)
	var at := page.screen(Vector3(4, 0, -3)); var was := page.ground(at)
	for i in 6: _button(MOUSE_BUTTON_WHEEL_UP, at, true)
	await _wait(90)
	check("колесо приближает туда, где мышь", page._far < page._most * 0.6 and page.ground(at).distance_to(was) < 0.6)
	page._defaults(); page._changed()
	check("«Места по умолчанию» возвращает всех", Roster.list.all(func(q: Dictionary) -> bool: return q.at == null))
	_drag(0, page.nearest(Vector3(-4, 0, -6), 0)); var put := page.posts[0]
	print("закрыть и начать бой")
	await _esc()
	check("Esc возвращает на страницу «Противники»", duel.menu.page == "foes" and duel.menu.visible)
	check("бойцы и панель боя вернулись, камера прежняя, на заставке стоят новые враги", duel.hud.visible and get_viewport().get_camera_3d() == duel.camera and duel.enemies().size() == Roster.list.size() and duel.enemies().all(func(f: Fighter) -> bool: return f.visible))
	await _open(); page.fight.emit(); await _wait(3)
	check("«В бой» начинает бой, и враг стоит там, куда поставили", not duel.menu.visible and duel.state == Duel.State.INTRO and duel.enemies()[0].global_position.distance_to(put) < 0.3 and duel.enemies().all(func(f: Fighter) -> bool: return f.visible))
	print("посреди боя")
	await _wait(120); duel.hero.endless_hp = true; duel.pause(); await _open()
	var stood := duel.enemies().map(func(f: Fighter) -> Vector3: return f.global_position)
	check("показывает карту, на которой бой", page.map == duel.arena and page.dolls.size() == Roster.list.size())
	page._other_map(1); await _wait(4)
	check("другая карта встаёт на время: %s" % page.map.title, page.map != duel.arena and page.map.id == Settings.map and Place.now == page.map and not duel.arena.visible and page.posts.size() == Roster.list.size() and page.posts.all(func(p: Vector3) -> bool: return page.map.fits(p)))
	var heavies := Roster.count("heavy"); page.add("heavy", 1); await _esc()
	check("закрыли, и бой стоит, где стоял", Place.now == duel.arena and duel.arena.visible and duel.enemies().all(func(f: Fighter) -> bool: return f.visible) and range(stood.size()).all(func(i: int) -> bool: return duel.enemies()[i].global_position.distance_to(stood[i]) < 0.01))
	duel.menu._fight(); await _wait(3)
	check("новый бой уже на выбранной карте и с новым врагом: %s, %s" % [duel.arena.title, duel.against()], duel.arena.id == Settings.map and duel.enemies().size() == Roster.list.size() and duel.knights.filter(func(k: Knight) -> bool: return k is HeavyKnight).size() == heavies + 1)
	print("аванпост, мышь по-настоящему, через окно")
	duel.menu.close(); duel.state = Duel.State.TITLE; Roster.all = {}; Settings.map = "outpost"; duel.parade()
	await _open(); await _wait(40)
	check("страница и карта на ней во весь экран", page.size == duel.menu.size and page.board.size == duel.menu.size and page.size.x > 100)
	for i in 2: page.add("sword", 0); page.add("archer", 0)
	await _wait(3)
	var want: Array[Vector3] = []
	for i in Roster.list.size():
		var from := page.posts[i]; var to := page.nearest(from + Vector3(1.6, 0, 1.4), i)
		await _real_drag(i, to); want.append(to)
		if page.posts[i].distance_to(to) > 0.2 or page.posts[i].distance_to(from) < 0.5: check("враг %d не сдвинулся: %s, а надо %s" % [i, page.posts[i], to], false)
	check("каждого из %d перетащили" % want.size(), range(want.size()).all(func(i: int) -> bool: return page.posts[i].distance_to(want[i]) < 0.2))
	Settings.save_roster(); Roster.all = {}; Settings._load_roster()
	check("места записаны в файл", Roster.list.size() == want.size() and range(want.size()).all(func(i: int) -> bool: return Roster.list[i].at != null and Roster.list[i].at.distance_to(want[i]) < 0.2))
	page.fight.emit(); await _wait(3)
	var there_ := func() -> bool: return range(want.size()).all(func(i: int) -> bool: return duel.team[i].global_position.distance_to(want[i]) < 0.3)
	check("бой начался, и все стоят, куда поставили", duel.state == Duel.State.FIGHT and there_.call())
	duel.again(); await _wait(3)
	check("погиб и начал снова: все опять там же", there_.call())
	# с руки занято стандартное место, а нового добавили на странице «Противники»
	Roster.list = []; Roster.add("sword"); Roster.list[0].at = Place.now.spot(1, 2, false); Roster.add("sword")
	spots = Place.now.posts(Roster.list); check("новый не встаёт на занятое место", _apart())
	print("места по умолчанию на всех картах")
	duel.state = Duel.State.TITLE
	for id: String in Maps.LIST:
		Settings.map = id; duel.parade()
		var poor := {}
		for many in Array(range(1, 17)) + [18, 20, 22, 25, 28, Roster.MOST]:
			Roster.list.clear()
			for i in many: if not Roster.add(["mage", "sword", "archer", "shield", "heavy"][i % 5], 1 + i % 3): Roster.add("sword")
			spots = Place.now.posts(Roster.list)
			for p in spots:
				var i := spots.find(p)
				if not Place.now.fits(p): poor["%d из %d не на земле" % [i + 1, many]] = p
				elif p.distance_to(Place.now.hero_at) < Placement.CLEAR: poor["%d из %d вплотную к герою" % [i + 1, many]] = p
			if not _apart(): poor["%d стоят друг на друге" % many] = true
		check("%s%s" % [id, "" if poor.is_empty() else ": %s" % [poor]], poor.is_empty())
	Roster.all = {}; Settings.map = "arena"; Settings.save_roster()
	print("итог: да %d, нет %d" % [good, bad])
	get_tree().quit(1 if bad > 0 else 0)
func _wait(n: int) -> void: for i in n: await get_tree().process_frame
func _open() -> void: duel.menu.open("foes"); duel.menu.open("place"); page = duel.menu._root as Placement; await _wait(3)
func _esc() -> void:
	var e := InputEventKey.new(); e.keycode = KEY_ESCAPE; e.pressed = true; Input.parse_input_event(e); await _wait(4)
func _many(kind: String) -> int: return Roster.list.filter(func(q: Dictionary) -> bool: return q.kind == kind).size()
func _apart() -> bool:
	for i in spots.size(): for k in i: if spots[i].distance_to(spots[k]) < Placement.APART - 0.05: return false
	return true
func _all_seen() -> bool:
	var b := Place.now.bounds(); var win := page.get_viewport_rect()
	return [Vector3(b.position.x, 0, b.position.y), Vector3(b.end.x, 0, b.position.y), Vector3(b.position.x, 0, b.end.y), Vector3(b.end.x, 0, b.end.y)].all(func(p: Vector3) -> bool: return win.grow(60).has_point(page.screen(p)) and page.screen(p).x > Placement.SIDE - 60)
## Точка, где стоять нельзя: ищем подальше от края карты.
func _bad_spot() -> Vector3:
	var b := Place.now.bounds(); var best := Vector3.INF
	for x in range(1, 40): for z in range(1, 40):
		var p := Vector3(b.position.x + b.size.x * x / 40.0, 0, b.position.y + b.size.y * z / 40.0)
		if not Place.now.fits(p) and p.length() < best.length(): best = p
	return best
func _button(b: MouseButton, at: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new(); e.button_index = b; e.position = at; e.pressed = down; page._mouse(e)
var _last := Vector2.ZERO; var _grab := Vector2.ZERO
func _press(i: int) -> void:
	var foot := page.screen(page.dolls[i].global_position); _last = page.screen(page.dolls[i].global_position + Vector3.UP * 0.9); _grab = _last - foot
	_button(MOUSE_BUTTON_LEFT, _last, true)
func _move(p: Vector3) -> void:
	# ведём не ноги, а то место, за которое взялись
	var to := page.screen(p - page._grip)
	for k in 5:
		var e := InputEventMouseMotion.new(); e.position = _last.lerp(to, (k + 1) / 5.0); e.relative = (to - _last) / 5.0; page._mouse(e)
	_last = to
func _release() -> void: _button(MOUSE_BUTTON_LEFT, _last, false)
func _drag(i: int, p: Vector3) -> void: _press(i); _move(p); _release()

## То же мышью через окно: событие само должно дойти до карты.
func _real_drag(i: int, p: Vector3) -> void:
	var a := page.screen(page.dolls[i].global_position + Vector3.UP * 0.8); var b := a + page.screen(p) - page.screen(page.posts[i])
	_real(a, 0); await get_tree().process_frame
	_real(a, 1)
	b = page.screen(p - page._grip) if page.held == i else b
	for k in 6: _real(a.lerp(b, (k + 1) / 6.0), 0, (b - a) / 6.0); await get_tree().process_frame
	_real(b, -1); await _wait(2)
func _real(at: Vector2, press: int, by := Vector2.ZERO) -> void:
	var e: InputEventMouse = InputEventMouseMotion.new() if press == 0 else InputEventMouseButton.new()
	e.position = at; e.global_position = at
	if press == 0: (e as InputEventMouseMotion).relative = by
	else: (e as InputEventMouseButton).button_index = MOUSE_BUTTON_LEFT; (e as InputEventMouseButton).pressed = press > 0
	get_viewport().push_input(e, true)
