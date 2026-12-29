class_name ReadyTree
## Готовое древо. В отличие от того, что собирают в редакторе, оно действует в бою: взял ячейку, и герой это умеет.
## Пока только в мастерской: в обычной игре очков за опыт ещё нет.

const PATH := "user://ready_tree.cfg"

## Как включается мана-рывок: заменяет обычный, живёт на своей клавише или выключен
enum Way { SAME, OWN, OFF }
const WAYS: Array[String] = ["та же", "своя", "выключен"]

## имя: {at (в шагах сетки), after, и то, что понимает SkillTree}. have: умение есть с самого начала, его не отдать
const CELLS := {
	mana = {at = Vector2(0, 0), after = "", name = "Мана", kind = SkillTree.Kind.ROOT, cost = 0, have = true,
		note = "Энергия, из которой сотканы чудеса. Она есть в воздухе, в камнях и в каждом живом существе, но слышат её немногие.\n\nТот, кто услышал, гасит удары взглядом и бросает свет, как камень. А огонь, лёд и ветер лишь формы, которые она принимает.\n\nЭто начало большего."},
	bolt = {at = Vector2(-7, -4), after = "mana", name = "Мана-снаряд", kind = SkillTree.Kind.SKILL, icon = "bolt", cost = 0, have = true,
		note = "Сгусток чистой маны. Летит быстро, стоит дёшево. Держи клавишу, и маг бросает их подряд."},
	shield = {at = Vector2(7, -4), after = "mana", name = "Мана-щит", kind = SkillTree.Kind.SKILL, icon = "shield", cost = 0, have = true,
		note = "Купол вокруг тебя. Пока он держится, удары тратят ману, а не здоровье. Слишком сильный удар его ломает."},
	mana_dash = {at = Vector2(0, 9), after = "mana", name = "Мана-рывок", kind = SkillTree.Kind.SKILL, icon = "mana_dash", cost = 1,
		note = "На миг сам становишься маной: пока длится рывок, урон не проходит, снаряды пролетают насквозь."},
}

static var way := Way.SAME
static var _taken: Array[String] = []
static var _read := false

static func has(id: String) -> bool:
	_load()
	return not Story.on and CELLS.has(id) and (CELLS[id].get("have", false) or _taken.has(id))

## Как сейчас работает мана-рывок. Не взят, значит, выключен.
static func dash() -> Way: return way if has("mana_dash") else Way.OFF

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
		for k: String in ["at", "after", "have"]: c.erase(k)
		c.round = true
		ids[id] = t.add(at, c)
		if CELLS[id].after != "": t.link(ids[CELLS[id].after], ids[id])
		if has(id): t.taken[ids[id]] = true
	return t

static func id_of(cell: int) -> String: return CELLS.keys()[cell - 1]

## Запомнить, что взято на странице.
static func keep(t: SkillTree) -> void:
	_taken.clear()
	for cell in t.taken: if not CELLS[id_of(cell)].get("have", false): _taken.append(id_of(cell))
	_save()

static func _load() -> void:
	if _read: return
	_read = true
	var c := ConfigFile.new()
	if c.load(PATH) != OK: return
	way = clampi(int(c.get_value("dash", "way", 0)), 0, Way.size() - 1) as Way
	for id: Variant in c.get_value("tree", "taken", []): if id is String and CELLS.has(id): _taken.append(id)

static func _save() -> void:
	if Story.on: return
	var c := ConfigFile.new()
	c.set_value("dash", "way", way)
	c.set_value("tree", "taken", Array(_taken))
	c.save(PATH)
