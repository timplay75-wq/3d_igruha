class_name Save
## Сохранения обычной игры: одно своё, по клавише, и три последних автоматических. Каждое в своём файле.
## Новое, что герой накопил и что должно пережить выход из игры: строка в take() и строка в restore().

const QUICK := "quick"
const AUTO: Array[String] = ["auto1", "auto2", "auto3"]
const SAME := 20.0                    ## автосохранения чаще, чем раз в столько секунд, ложатся в один и тот же файл

static var _slot := 0
static var _when := -999.0

static func path(slot: String) -> String: return "user://story_save_%s.cfg" % slot

# ------------------------------------------------------------ можно ли
## Почему сейчас сохранить нельзя. Пусто: можно.
static func blocked(d: Duel) -> String:
	if not Story.on or d.state != Duel.State.FIGHT or not d.hero.alive() or not d.journey.on(): return "Сейчас сохранить нельзя"
	if d.journey.busy() or d.homecoming.busy or d.village.busy() or not d.hero.control: return "Сейчас сохранить нельзя"
	return "В бою сохранить нельзя" if d.fighting() else ""

# ------------------------------------------------------------ что хранится
static func take(d: Duel) -> Dictionary:
	var h := d.hero
	var j := d.journey
	return {
		time = Time.get_unix_time_from_system(), place = place(h.global_position),
		stage = int(Story.stage), flask = Story.potions, rest = j.rest, home_at = j.home_at, home_look = j.home_look, stumbled = j.stumbled, wet = j.wet,
		at = h.global_position, facing = h.facing(), hp = h.hp, mana = h.mana, potions = h.potions,
		done = j.bands.done.keys(), won = j.bands.beaten(), dead = j.bands.dead(), given = d.homecoming.given.keys(),
		coins = Purse.coins, owned = Purse.owned.keys(), flasks = Purse.flasks, worn = Wardrobe.worn.duplicate(),
		level = Level.level, xp = Level.xp, got = Level.got.keys(),
		points = ReadyTree.points, taken = Array(ReadyTree._taken), passives = Array(ReadyTree.passives), way = int(ReadyTree.way), slots = Array(Kit.slots),
		taken_posts = Story.taken.keys(),
	}

## Вернуть всё, кроме места героя: его ставит Journey.begin, когда карта готова.
static func restore(d: Duel, q: Dictionary) -> void:
	var j := d.journey
	Story.stage = clampi(q.stage, 0, Story.Stage.HOME) as Story.Stage
	Story.potions = q.flask
	j.rest = clampi(q.rest, -1, OpenWorld.RESTS.size() - 1)
	j.stumbled = q.stumbled
	j.home_at = q.home_at
	j.home_look = q.home_look
	j.bands.done = _keys(q.done)
	Story.taken = _keys(q.get("taken_posts", []))
	j.bands.recall(_keys(q.won), q.dead)
	d.homecoming.given = _keys(q.given)
	Purse.coins = q.coins
	d.hud._coins = q.coins
	Purse.owned = _keys(q.owned.filter(func(id: Variant) -> bool: return Wardrobe.THINGS.has(id)))
	Purse.flasks = q.flasks
	Purse.save()
	Wardrobe.worn = {look = "guy"}
	for p: String in q.worn: if Wardrobe.THINGS.has(q.worn[p]): Wardrobe.worn[p] = q.worn[p]
	if Purse.keeps: Wardrobe._save()
	Level.level = q.level
	Level.xp = q.xp
	Level.got = _keys(q.got)
	ReadyTree.points = q.points
	Level.catch_up(d.homecoming.given.has("point"))
	ReadyTree._taken.assign(q.taken.filter(func(id: Variant) -> bool: return ReadyTree.CELLS.has(id)))
	ReadyTree.passives = ReadyTree._bare()
	for i in mini(ReadyTree.PLACES, q.passives.size()): if q.passives[i] in ReadyTree.PASSIVES and ReadyTree.has(q.passives[i]): ReadyTree.passives[i] = q.passives[i]
	ReadyTree.way = q.way
	var known := Kit.known()
	for i in Kit.slots.size(): Kit.slots[i] = q.slots[i] if i < q.slots.size() and q.slots[i] in known else ""

static func _keys(from: Array) -> Dictionary:
	var out := {}
	for k: Variant in from: out[k] = true
	return out

## Где это, словами для списка.
static func place(p: Vector3) -> String:
	var at := BuiltArena.v2(p)
	if Wilds.FORT_BOX.has_point(at): return "Аванпост" if Story.taken.has(Fort.ID) else "У аванпоста"
	if Wilds.path_at(at) < 2.0 and at.distance_to(Wilds.GLADE) < 12.0: return "Поляна за деревней"
	if p.x > OpenWorld.HOME.x + 20.5 or p.z > OpenWorld.HOME.y + 13.5 and p.x > OpenWorld.GATE.x: return "Луг за деревней"
	if p.x < 30.0: return "Пещера" if p.z > -33.0 else "Лагерь гоблинов"
	return "Луг у телеги" if p.x < 86.0 else "Лесная дорога" if p.x < 126.0 else "Дорога к деревне" if p.x < 176.0 else "Деревня"

# ------------------------------------------------------------ файлы
## Сначала рядом, потом на место прежнего: если игру закроют посреди записи, прежнее уцелеет.
static func write(slot: String, q: Dictionary) -> bool:
	if not Purse.keeps: return true
	var c := ConfigFile.new()
	for k: String in q: c.set_value("save", k, q[k])
	var near := path(slot) + ".new"
	return c.save(near) == OK and DirAccess.rename_absolute(near, path(slot)) == OK

## Пусто: такого сохранения нет или файл испорчен.
static func read(slot: String) -> Dictionary:
	var c := ConfigFile.new()
	if not FileAccess.file_exists(path(slot)) or c.load(path(slot)) != OK or not c.has_section("save"): return {}
	var out := {slot = slot}
	for k in c.get_section_keys("save"): out[k] = c.get_value("save", k)
	return out if KINDS.keys().all(func(k: String) -> bool: return out.has(k) and typeof(out[k]) == KINDS[k]) else {}

## Без этого сохранение не читаем. Добавленное позже сюда не вписывать, а в restore() брать через q.get(имя, как было раньше):
## иначе прежние сохранения пропадут.
const KINDS := {time = TYPE_FLOAT, place = TYPE_STRING, stage = TYPE_INT, flask = TYPE_INT, rest = TYPE_INT, home_at = TYPE_VECTOR2, home_look = TYPE_VECTOR2, stumbled = TYPE_BOOL, wet = TYPE_FLOAT, at = TYPE_VECTOR3, facing = TYPE_VECTOR3,
	hp = TYPE_FLOAT, mana = TYPE_FLOAT, potions = TYPE_INT, done = TYPE_ARRAY, won = TYPE_ARRAY, dead = TYPE_DICTIONARY, given = TYPE_ARRAY, coins = TYPE_INT, owned = TYPE_ARRAY, flasks = TYPE_INT,
	worn = TYPE_DICTIONARY, level = TYPE_INT, xp = TYPE_INT, got = TYPE_ARRAY, points = TYPE_INT, taken = TYPE_ARRAY, passives = TYPE_ARRAY, way = TYPE_INT, slots = TYPE_ARRAY}

## Все сохранения, новые сверху.
static func list() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s: String in [QUICK] + AUTO:
		var q := read(s)
		if not q.is_empty(): out.append(q)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.time > b.time)
	return out

## Автоматическое ложится на место самого старого. Сказать ли игроку: подряд не говорим.
static func auto(q: Dictionary) -> bool:
	var now := Time.get_ticks_msec() / 1000.0
	var again := now - _when < SAME
	if not again:
		var old := INF
		for i in AUTO.size():
			var was := read(AUTO[i])
			var t: float = was.time if not was.is_empty() else -1.0
			if t < old: old = t; _slot = i
	_when = now
	return write(AUTO[_slot], q) and not again

## Другая игра началась: её первое сохранение не должно лечь поверх последнего из прежней.
static func part() -> void: _when = -999.0
