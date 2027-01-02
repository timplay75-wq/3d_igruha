class_name ReadyTree
## Готовое древо. В отличие от того, что собирают в редакторе, оно действует в бою: взял ячейку, и герой это умеет.
## В мастерской всё берут и отдают даром. В обычной игре на это нужны очки, взятое живёт, пока не сбросят прокачку (reset) или не начнут игру заново.

const PATH := "user://ready_tree.cfg"

## Как включается мана-рывок: заменяет обычный или живёт на своей клавише. OFF: не взят или не стоит среди пассивок
enum Way { SAME, OWN, OFF }
const WAYS: Array[String] = ["та же", "своя"]

const PASSIVES: Array[String] = ["mana_dash"]     ## какие ячейки это пассивки: действуют, только когда стоят на одном из мест
const PLACES := 10                    ## столько у героя мест под пассивки

## learn: в обычной игре этому сначала учатся, first: что там должно быть взято раньше. имя: {at (в шагах сетки), after, и то, что понимает SkillTree}. have: умение есть с самого начала, его не отдать
const CELLS := {
	mana = {at = Vector2(0, 0), after = "", name = "Мана", kind = SkillTree.Kind.ROOT, cost = 0, have = true,
		note = "Энергия, из которой сотканы чудеса. Она есть в воздухе, в камнях и в каждом живом существе, но слышат её немногие.\n\nТот, кто услышал, гасит удары взглядом и бросает свет, как камень. А огонь, лёд и ветер лишь формы, которые она принимает.\n\nЭто начало большего."},
	bolt = {at = Vector2(-7, -4), after = "mana", name = "Мана-снаряд", kind = SkillTree.Kind.SKILL, icon = "bolt", cost = 0, have = true,
		note = "Сгусток чистой маны. Летит быстро, стоит дёшево. Держи клавишу, и маг бросает их подряд."},
	shield = {at = Vector2(7, -4), after = "mana", name = "Мана-щит", kind = SkillTree.Kind.SKILL, icon = "shield", cost = 1, have = true, learn = true,
		note = "Купол вокруг тебя. Пока он держится, удары тратят ману, а не здоровье. Слишком сильный удар его ломает."},
	mana_dash = {at = Vector2(0, 9), after = "mana", name = "Мана-рывок", kind = SkillTree.Kind.SKILL, icon = "mana_dash", cost = 1, first = "shield",
		note = "На миг сам становишься маной: пока длится рывок, урон не проходит, снаряды пролетают насквозь."},
}

static var way := Way.SAME
static var points := 0                ## очки навыков обычной игры
static var passives := _bare()        ## что стоит на местах пассивок, "": пусто
static var _taken: Array[String] = []
static var _read := false

static func has(id: String) -> bool:
	_load()
	return CELLS.has(id) and (born(id) or _taken.has(id))

static func _bare() -> Array[String]:
	var out: Array[String] = []
	out.resize(PLACES)
	return out

## Умеет с самого начала.
static func born(id: String) -> bool: return CELLS[id].get("have", false) and not (Story.on and CELLS[id].get("learn", false))

## Чего не хватает, чтобы взять ячейку в обычной игре. Пусто: можно брать.
static func lacks(id: String) -> String:
	if not Story.on: return ""
	var before: String = CELLS[id].get("first", "")
	if before != "" and not has(before): return "Сначала выучи: %s." % (CELLS[before].name as String).to_lower()
	return "" if points >= CELLS[id].cost else "Не хватает очков навыков."

## Есть очко, и его есть на что потратить.
static func beckons() -> bool: return Story.on and CELLS.keys().any(func(id: String) -> bool: return not has(id) and lacks(id) == "")

## Новая игра: ничего не выучено.
static func forget() -> void:
	points = 0
	way = Way.SAME
	passives = _bare()
	_taken.clear()

## Сбросить прокачку: всё выученное забыто, очки вернулись. Пока даром, чтобы пробовать древо.
static func reset() -> void:
	_load()
	for id: String in _taken:
		if Story.on: points += CELLS[id].cost
		if Kit.SKILLS.has(id) and not born(id): Kit.unlearn(id)
	_taken.clear()
	passives = _bare()
	_save()

## Есть что сбрасывать.
static func grown() -> bool:
	_load()
	return not _taken.is_empty()

# ------------------------------------------------------------ пассивки
static func known_passives() -> Array: return PASSIVES.filter(has)

## Поставить пассивку на место. Стояла на другом, поменяются. Уже стоит на этом, снимется.
static func set_passive(place: int, id: String) -> void:
	var was := passives.find(id) if id != "" else -1
	if was == place: passives[place] = ""
	else:
		if was >= 0: passives[was] = passives[place]
		passives[place] = id
	_save()

## Как сейчас работает мана-рывок. Не взят или снят с места, значит, выключен.
static func dash() -> Way: return way if has("mana_dash") and passives.has("mana_dash") else Way.OFF

static func set_way(w: Way) -> void:
	_load()
	way = w
	_save()

## То же древо для страницы: номера ячеек идут в том же порядке, что в CELLS.
static func build() -> SkillTree:
	_load()
	var t := SkillTree.new()
	var ids := {}
	for id: String in CELLS:
		var c: Dictionary = CELLS[id].duplicate()
		var at: Vector2 = c.at * SkillTree.GRID
		for k: String in ["at", "after", "have", "learn", "first"]: c.erase(k)
		if born(id): c.cost = 0
		c.round = true
		ids[id] = t.add(at, c)
		if CELLS[id].after != "": t.link(ids[CELLS[id].after], ids[id])
		if has(id): t.taken[ids[id]] = true
	return t

static func id_of(cell: int) -> String: return CELLS.keys()[cell - 1]

## Запомнить, что взято на странице. Новое сразу встаёт на свободное место, отданное его освобождает.
static func keep(t: SkillTree) -> void:
	var was := _taken.duplicate()
	_taken.clear()
	for cell in t.taken: if not born(id_of(cell)): _taken.append(id_of(cell))
	for id: String in _taken:
		if was.has(id): continue
		if Story.on: points -= CELLS[id].cost
		if id in PASSIVES: _settle(id)
		elif id == "shield": Kit.learn(id, Kit.KEYS.find("shield"))
	for i in PLACES: if passives[i] != "" and not has(passives[i]): passives[i] = ""
	_save()

static func _settle(id: String) -> void:
	var free := passives.find("")
	if free >= 0 and not passives.has(id): passives[free] = id

static func _load() -> void:
	if _read: return
	_read = true
	if Story.on: return
	var c := ConfigFile.new()
	if c.load(PATH) != OK: return
	var got := int(c.get_value("dash", "way", 0))
	way = Way.OWN if got == Way.OWN else Way.SAME
	for id: Variant in c.get_value("tree", "taken", []): if id is String and CELLS.has(id): _taken.append(id)
	var on: Variant = c.get_value("tree", "passives", null)
	passives = _bare()
	if on is Array:
		for i in mini(PLACES, (on as Array).size()): if on[i] is String and on[i] in PASSIVES and has(on[i]) and not passives.has(on[i]): passives[i] = on[i]
	elif has("mana_dash") and got != Way.OFF: _settle("mana_dash")     # файл прежней версии: мест ещё не было

static func _save() -> void:
	if Story.on: return
	var c := ConfigFile.new()
	c.set_value("dash", "way", way)
	c.set_value("tree", "taken", Array(_taken))
	c.set_value("tree", "passives", Array(passives))
	c.save(PATH)
