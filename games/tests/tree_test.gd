extends Node
## Проверка древа и экрана персонажа: мышь и клавиши, как у человека. godot --headless --path . res://tests/tree_test.tscn
## С экраном и shots=/куда снимает страницы, only=build, made, hero или fight: только эта часть. Настоящее дерево игрока на время проверки откладывается.

var duel: Duel; var ok := 0; var bad := 0; var out := ""; var _at := Vector2.ZERO; var _held := 0
var page: TreePage:
	get: return duel.menu._root as TreePage
var cv: TreeCanvas:
	get: return page.canvas
var tree: SkillTree:
	get: return page.tree

func check(what: String, yes: bool) -> void:
	if yes: ok += 1
	else: bad += 1
	print(("  да   " if yes else "  НЕТ  "), what)
func frames(n := 3) -> void: for i in n: await get_tree().process_frame
func key(k: int, ctrl := false, ch := 0) -> void:
	for down: bool in [true, false]:
		var e := InputEventKey.new(); e.physical_keycode = k as Key; e.keycode = k as Key; e.pressed = down; e.ctrl_pressed = ctrl; e.unicode = ch if down else 0
		Input.parse_input_event(e); await frames(2)
func move(p: Vector2, shift := false) -> void:
	var was := _at
	_at = get_window().get_final_transform() * p
	var e := InputEventMouseMotion.new(); e.position = _at; e.global_position = _at; e.relative = _at - was; e.button_mask = _held; e.shift_pressed = shift
	Input.parse_input_event(e); await frames(2)
func button(down: bool, b := 1, shift := false, twice := false) -> void:
	_held = b if down and b < 3 else 0
	var e := InputEventMouseButton.new(); e.button_index = b as MouseButton; e.pressed = down; e.position = _at; e.global_position = _at; e.shift_pressed = shift; e.double_click = twice; e.button_mask = _held
	Input.parse_input_event(e); await frames(2)
func click(p: Vector2, shift := false, twice := false) -> void: await move(p, shift); await button(true, 1, shift, twice); await button(false, 1, shift)
func drag(a: Vector2, b: Vector2, shift := false) -> void:
	await move(a, shift); await button(true, 1, shift)
	await move(a.lerp(b, 0.5), shift); await move(b, shift); await button(false, 1, shift)
func on_field(p: Vector2) -> Vector2: return cv.global_position + p
func at(id: int) -> Vector2: return on_field(cv.to_screen(tree.cells[id].at))
func plus(id: int, side: Vector2) -> Vector2: return on_field(cv.plus_at(id, side))
func press(text: String) -> void:
	for b in duel.menu._root.find_children("*", "Button", true, false):
		if (b as Button).text == text and not b.is_queued_for_deletion():
			await click((b as Button).get_global_rect().get_center())
			return
	check("есть кнопка «%s»" % text, false)
func shot(n: String) -> void:
	if out == "": return
	await frames(6); await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, n])

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args(): if a.begins_with("shots="): out = a.substr(6)
	var mine := FileAccess.get_file_as_string(SkillTree.PATH) if FileAccess.file_exists(SkillTree.PATH) else ""
	DirAccess.remove_absolute(SkillTree.PATH)
	var got := FileAccess.get_file_as_string(ReadyTree.PATH) if FileAccess.file_exists(ReadyTree.PATH) else ""
	DirAccess.remove_absolute(ReadyTree.PATH)
	Settings.reset_keys(false); Settings.map = "arena"
	duel = (load("res://scenes/duel.tscn") as PackedScene).instantiate()
	add_child(duel)
	while not duel.menu.visible: await get_tree().process_frame
	while duel.get_node("Interface").get_children().any(func(n: Node) -> bool: return n is ColorRect and (n as ColorRect).visible): await get_tree().process_frame     # занавес перехватывает мышь
	await frames()                                                     # меню раскладывает кнопки только к следующему кадру
	var only := ""
	for a in OS.get_cmdline_user_args(): if a.begins_with("only="): only = a.substr(5)
	if only == "": await shot("title")
	if out != "" and only == "": duel.menu.open("keys"); await shot("keys"); duel.menu.open("title"); await frames()
	get_viewport().disable_3d = true                                  # страницы непрозрачные, а поле боя под ними рисуется долго
	_data()
	for part: String in ["build", "made", "hero", "fight"]: if only in ["", part]: await call("_" + part)
	DirAccess.remove_absolute(SkillTree.PATH)
	if mine != "": FileAccess.open(SkillTree.PATH, FileAccess.WRITE).store_string(mine)
	DirAccess.remove_absolute(ReadyTree.PATH)
	if got != "": FileAccess.open(ReadyTree.PATH, FileAccess.WRITE).store_string(got)
	print("итог: да %d, нет %d" % [ok, bad])
	get_tree().quit(1 if bad else 0)

## Само дерево, без картинки.
func _data() -> void:
	var t := SkillTree.new()
	var a := t.add(Vector2.ZERO); var b := t.add(Vector2(160, -80)); var c := t.add(Vector2(160, 80)); var d := t.add(Vector2(320, 0), {all = true, name = "Лёд и \"огонь\"", note = "две\nстроки", school = 3, cost = 2})
	for l: Array in [[a, b], [a, c], [b, d], [c, d]]: t.link(l[0], l[1])
	check("начало цепи открыто, середина нет", t.opens(a, t.taken) and not t.take(b))
	t.take(a); t.take(b)
	check("сходке «все» мало одной ветки", not t.take(d))
	t.take(c)
	check("обе ветки взяты, сходка открылась, потрачено 5", t.take(d) and t.spent() == 5)
	t.give_back(b)
	check("отдали ветку: сходка ушла, вторая ветка осталась", t.taken.size() == 2 and t.taken.has(c))
	t.cells[d].all = false
	check("сходке «любая» хватает одной", t.take(d))
	t.link(d, a); t.give_back(a)
	check("кольцо само себя не держит", t.taken.is_empty())
	var u := SkillTree.new()
	check("файл читается обратно таким же", u.from_json(t.to_json()) and u.to_json() == t.to_json())
	var before_ := u.to_json()
	check("испорченный файл не принимается и дерево не трогает", not u.from_json("{\"cells\": [") and not u.from_json("[]") and u.to_json() == before_)
	check("чужие и кривые записи пропускаются", u.from_json('{"cells":[{"id":1},{"id":1},{"id":"x"},5,{"id":2,"kind":99,"school":"вода","icon":"../x"}],"links":[[1,2],[1,9],[1,1],["a",2],7],"taken":[2,8,null]}') and u.cells.size() == 2 and u.links.size() == 1 and u.taken.is_empty())
	check("новый номер не занимает старый", u.add(Vector2.ZERO) == 3)

func _build() -> void:
	await press("Древо навыков")
	await frames()
	check("страница открылась пустой", page != null and tree.cells.is_empty())
	await shot("tree_empty")
	var mid := on_field(cv.size * 0.5) - Vector2(300, 0)
	await click(mid, false, true)
	check("двойной щелчок ставит ячейку", tree.cells.size() == 1 and cv.chosen == [1])
	for ch in "Щит".length(): await key(KEY_Q, false, "Щит".unicode_at(ch))
	check("начал печатать, и это название", tree.cells[1].name == "Щит")
	await click(plus(1, Vector2.RIGHT))
	check("плюсик делает следующую ячейку и цепь", tree.cells.size() == 2 and tree.links == [Vector2i(1, 2)] and tree.cells[2].at == tree.cells[1].at + Vector2(160, 0))
	await click(plus(2, Vector2.RIGHT)); await click(at(2)); await click(plus(2, Vector2.RIGHT))
	check("вторая ветка из той же ячейки не ложится на первую", tree.cells.size() == 4 and tree.cells[3].at.distance_to(tree.cells[4].at) >= 100.0)
	await drag(plus(4, Vector2.RIGHT), at(4) + Vector2(170, 60))
	check("потянул плюсик в пустоту: ячейка там", tree.cells.size() == 5 and tree.links.has(Vector2i(4, 5)))
	await click(at(3)); await drag(plus(3, Vector2.RIGHT), at(5))
	check("потянул на другую ячейку: ветки сошлись", tree.cells.size() == 5 and tree.links.has(Vector2i(3, 5)))
	await press("все прежние")
	check("сходка требует обе ветки", tree.cells[5].all)
	await press("огонь"); await press("Сходка"); await press("2")
	check("стихия, вид и цена из панели", tree.cells[5].school == 1 and tree.cells[5].kind == SkillTree.Kind.KNOT and tree.cells[5].cost == 2)
	await shot("tree_cell")
	var was: Vector2 = tree.cells[5].at
	await drag(at(5), at(5) + Vector2(80, 0) * cv.zoom)
	check("ячейка перетаскивается по сетке", tree.cells[5].at == was + Vector2(80, 0))
	await key(KEY_Z, true)
	check("Ctrl+Z возвращает её на место", tree.cells[5].at == was)
	await key(KEY_Y, true)
	check("Ctrl+Y двигает снова", tree.cells[5].at == was + Vector2(80, 0))
	var a := at(1).lerp(at(2), 0.3)
	await click(a)
	check("щелчок по цепи выбирает её", cv.chain == Vector2i(1, 2))
	await press("Вставить ячейку посередине")
	check("ячейка вклинилась в цепь", tree.cells.size() == 6 and not tree.links.has(Vector2i(1, 2)) and tree.links.has(Vector2i(1, 6)) and tree.links.has(Vector2i(6, 2)))
	await key(KEY_DELETE)
	check("Delete убирает её вместе с цепями", tree.cells.size() == 5 and tree.links.size() == 4)
	await key(KEY_Z, true); await key(KEY_Z, true)
	check("две отмены: цепь снова целая", tree.links.has(Vector2i(1, 2)) and tree.cells.size() == 5)
	var p0 := cv.pan
	await drag(on_field(Vector2(60, 700)), on_field(Vector2(120, 650)))
	check("потянул поле: сдвинулся вид", cv.pan.is_equal_approx(p0 + Vector2(60, -50)))
	await move(at(5)); var under := at(5); await button(true, 4); await button(false, 4)
	check("колесо приближает к мыши", cv.zoom > 1.1 and at(5).distance_to(under) < 2.0)
	await press("Показать всё")
	await key(KEY_A, true); await key(KEY_D, true)
	check("Ctrl+D копирует ветку с цепями", tree.cells.size() == 10 and tree.links.size() == 10 and cv.chosen.size() == 5)
	await key(KEY_DELETE)
	check("и копия удаляется разом", tree.cells.size() == 5)
	await drag(at(3) - Vector2(70, 60), at(4) + Vector2(70, 60), true)
	check("Shift и рамка выбирают несколько", cv.chosen.has(3) and cv.chosen.has(4) and not cv.chosen.has(1))
	# проба
	await press("Пробую")
	await click(at(2)); await click(at(1)); await click(at(2)); await click(at(3)); await click(at(5))
	check("в пробе берётся только то, до чего дошёл", tree.taken.keys() == [1, 2, 3])
	await click(at(4)); await click(at(5))
	check("обе ветки взяты, сходка открылась", tree.taken.has(5) and tree.spent() == 6)
	await key(KEY_DELETE)
	check("в пробе ничего не удалить", tree.cells.size() == 5)
	await press("Собираю")
	var now := tree.to_json()
	await key(KEY_ESCAPE)
	check("Esc возвращает на заставку", duel.menu.page == "title" and duel.menu.visible)
	await press("Древо навыков"); await frames()
	check("открыл снова: всё на месте", tree.to_json() == now)
	await press("Очистить"); check("одно нажатие ничего не стирает", tree.cells.size() == 5)
	await press("Точно всё?"); check("второе стирает", tree.cells.is_empty())
	await press("Отменить"); check("и это отменяется", tree.cells.size() == 5)
	if out != "": await _show()
	await press("Закрыть")

## Готовое древо: выбрать, взять, отдать, скопировать к себе.
func _made() -> void:
	await press("Древо навыков"); await frames()
	var mine := tree.to_json(); var many := tree.cells.size()
	await press("Древо Claude"); await frames()
	check("открылось готовое: мана и три ветки от неё", cv.tree == page.made and page.made.links == [Vector2i(1, 2), Vector2i(1, 3), Vector2i(1, 4)] and page._shown == 1)
	await shot("made_root")
	await click(at_made(2)); check("щелчок выбирает, а не отдаёт", page._shown == 2 and page.made.taken.has(2))
	await drag(at_made(2), at_made(2) + Vector2(90, 0)); await key(KEY_DELETE); await key(KEY_Z, true)
	check("переставить и удалить нельзя", page.made.cells.size() == 4 and page.made.cells[2].at == ReadyTree.CELLS.bolt.at * SkillTree.GRID)
	cv.fit(); await click(at_made(4)); check("мана-рывок ещё не взят", not ReadyTree.has("mana_dash") and ReadyTree.dash() == ReadyTree.Way.OFF)
	await shot("made_dash")
	await press("Взять"); check("взят, и действует сразу", ReadyTree.has("mana_dash") and ReadyTree.dash() == ReadyTree.Way.SAME)
	await press("своя"); check("своя клавиша", ReadyTree.dash() == ReadyTree.Way.OWN)
	await shot("made_taken")
	ReadyTree._read = false; ReadyTree._taken.clear(); ReadyTree.way = ReadyTree.Way.SAME
	check("после перезапуска помнится", ReadyTree.has("mana_dash") and ReadyTree.dash() == ReadyTree.Way.OWN)
	ReadyTree.set_passive(0, "mana_dash"); check("снят с места пассивки: не действует, но не потерян", ReadyTree.has("mana_dash") and ReadyTree.dash() == ReadyTree.Way.OFF)
	await press("Отдать"); check("отдан", not ReadyTree.has("mana_dash") and not ReadyTree.passives.has("mana_dash"))
	check("своё древо не тронуто", tree.to_json() == mine)
	await press("Взять за основу"); await frames()
	check("копия встала рядом со своим", cv.tree == tree and tree.cells.size() == many + 4 and cv.chosen.size() == 4 and not cv.trying)
	await shot("made_copy")
	await press("Отменить"); check("и отменяется", tree.cells.size() == many)
	await press("Древо Claude"); await key(KEY_ESCAPE); check("Esc закрывает", duel.menu.page == "title")
	await press("Древо навыков"); await frames(); check("открывается то древо, что смотрел", cv.ready_made)
	await press("Моё древо"); await press("Закрыть")
func at_made(id: int) -> Vector2: return on_field(cv.to_screen(page.made.cells[id].at))

## Дерево побольше, только чтобы посмотреть, как оно выглядит.
func _show() -> void:
	var t := tree; t.remember(); t.remove(t.cells.keys())
	var put := func(x: float, y: float, s: int, k: int, n: String, i := "", more := {}) -> int:
		var c := {school = s, kind = k, name = n, icon = i}; c.merge(more, true); return t.add(Vector2(x, y) * 40.0, c)
	var ids := []
	for q: Array in [[0, 0, 0, 1, "Ячейка", "shield"], [4, -3, 0, 0, "Ветка А"], [4, 3, 0, 0, "Ветка Б"], [8, -3, 0, 0, ""], [8, 3, 0, 0, ""], [12, 0, 0, 2, "Сходка", "bolt", {all = true, cost = 2}], [16, -4, 0, 0, ""], [16, 4, 0, 0, ""],
		[0, 12, 1, 1, "Ячейка", "fireball"], [4, 9, 1, 0, ""], [4, 15, 1, 0, ""], [8, 9, 1, 0, ""], [8, 15, 1, 1, "", "flame"], [12, 12, 1, 2, "Сходка", "pillar"], [16, 9, 1, 0, ""], [16, 15, 1, 0, ""],
		[20, 6, 7, 2, "Общая ячейка двух стихий", "", {all = true, cost = 3}], [24, 6, 2, 1, "Ячейка", "vortex"], [28, 3, 2, 0, ""], [28, 9, 2, 0, "Длинное название в три строки"]]: ids.append(put.callv(q))
	for l: Array in [[0, 1], [0, 2], [1, 3], [2, 4], [3, 5], [4, 5], [5, 6], [5, 7], [8, 9], [8, 10], [9, 11], [10, 12], [11, 13], [12, 13], [13, 14], [13, 15], [7, 16], [14, 16], [16, 17], [17, 18], [17, 19]]: t.link(ids[l[0]], ids[l[1]])
	page._edited(); cv.fit(); page._fill()
	await shot("tree_all")
	cv.choose([ids[16]]); await move(at(ids[16])); await shot("tree_pick")
	await press("Пробую")
	for i: int in [0, 1, 2, 3, 4, 5, 7, 8]: t.take(ids[i])
	await move(at(ids[16])); await shot("tree_try")
	await press("Собираю"); await press("Отменить")

func _hero() -> void:
	await press("Персонаж"); await frames(6)
	var h := duel.menu._root as HeroPage
	check("экран персонажа открылся", h != null and h.hero != null)
	check("второй герой не на поле боя", get_tree().get_nodes_in_group("fighters").filter(func(f: Fighter) -> bool: return f.is_player).size() == 1)
	await shot("hero")
	var y := h.hero.yaw; var c: Vector2 = h.hero.get_viewport().get_parent().get_global_rect().get_center()
	await drag(c, c + Vector2(200, 0))
	check("герой крутится мышью", absf(h.hero.yaw - y) > 1.0)
	await shot("hero_back")
	var worn := Wardrobe.worn.duplicate()
	var fits := true; var wrong := PackedStringArray()
	for place: String in Wardrobe.PLACES:
		h._open(place); await frames(2)
		for id: String in Wardrobe.of(place): h._wear(id); await frames(1); if Wardrobe.worn.get(place) != id: wrong.append(id)
		var low: Rect2 = (h._side.get_child(-1) as Control).get_global_rect()
		fits = fits and low.end.y <= h.size.y
	check("каждая вещь надевается щелчком, не вышло: %s" % ", ".join(wrong), wrong.is_empty())
	check("список не выталкивает кнопку за экран", fits)
	h._open(h._place)
	Wardrobe.worn = worn.duplicate(); Wardrobe.put("guy"); Wardrobe.put("cape"); h._refresh()
	await click((h._slots.back as Button).get_global_rect().get_center())
	check("щелчок по месту открывает его вещи", h._place == "back")
	await shot("hero_things")
	for b in h._side.find_children("*", "Button", true, false): if b.get_child_count() > 0 and b.get_child(0).get_child_count() == 1: await click((b as Button).get_global_rect().get_center()); break
	check("«Ничего» снимает вещь", not Wardrobe.worn.has("back"))
	Wardrobe.worn = worn; Wardrobe._save()
	await key(KEY_ESCAPE); check("Esc сначала закрывает место", duel.menu._root == h and h._place == "")
	await key(KEY_ESCAPE); check("потом страницу", duel.menu.page == "title")

func _fight() -> void:
	duel.menu.close(); duel.start(); await get_tree().create_timer(1.8).timeout
	check("бой идёт", duel.state == Duel.State.FIGHT)
	for q: Array in [[KEY_K, "tree"], [KEY_N, "hero"], [KEY_I, "hero"], [KEY_M, "chart"]]:
		await key(q[0]); await frames()
		check("%s: страница открылась, бой стоит" % q[1], duel.menu.page == q[1] and get_tree().paused)
		await key(q[0]); await frames()
		check("та же клавиша возвращает в бой", not duel.menu.visible and not get_tree().paused)
	await key(KEY_ESCAPE); await press("Персонаж"); await key(KEY_ESCAPE)
	check("из паузы назад в паузу", duel.menu.page == "pause" and get_tree().paused)
