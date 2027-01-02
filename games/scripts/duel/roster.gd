class_name Roster
## Кто выйдет против героя. У каждой карты свой список, меню и редактор расстановки меняют его и зовут duel.parade().
## Строка списка: kind вид врага ("mage" или id из Foes.LIST), level сила мага 1..3, school его стихия, temper характер,
## at место на карте или null, тогда место выбирает карта (Place.spot).

const MAGE := "mage"
const MOST := 30                      ## столько врагов разом, больше процессор не тянет (tests/horde.gd)
const MAGES := 12                     ## и столько из них магов
const CROWD := 16                     ## больше этого уже толпа: шагов в секунду вдвое меньше (Duel._muster)
const ONE_MAGE: Array[String] = ["маг", "мага", "магов"]
const RANKS: Array[String] = ["Ученик", "Боевой маг", "Архимаг"]

static var all := {}                  ## id карты: её список
static var list: Array[Dictionary]:   ## список карты, выбранной сейчас
	get: return of(Settings.map)
	set(v): all[Settings.map] = v
static var _school := AILevel.School.FIRE   ## стихия для мага, которого ещё не позвали

## Список карты. На новой карте сначала те, кого назначила она сама, иначе такие же, как на арене.
static func of(map: String) -> Array[Dictionary]:
	if not all.has(map):
		var own: Array = Maps.about(map).get("foes", []) if Maps.has(map) else []
		all[map] = clean(own if not own.is_empty() else _unplaced(all.get("arena", [{kind = "sword"}])))
	return all[map]

static func one(kind: String, level := 1, school := 0, temper := 0, at: Variant = null) -> Dictionary:
	return {kind = kind, level = clampi(level, 1, RANKS.size()), school = clampi(school, 0, AILevel.SCHOOLS.size() - 1), temper = clampi(temper, 0, AILevel.TEMPERS.size() - 1), at = at if at is Vector3 else null}

## Список из файла или из строк карты: чужого и лишнего в нём не останется.
static func clean(raw: Variant) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not raw is Array: return out
	for q: Variant in raw:
		if not q is Dictionary or not (q.get("kind") is String and (q.kind == MAGE or Foes.LIST.has(q.kind))): continue
		if room(q.kind, out) > 0: out.append(one(q.kind, int(q.get("level", 1)), int(q.get("school", 0)), int(q.get("temper", 0)), q.get("at")))
	return out

## Места с одной карты на другую не переносятся.
static func _unplaced(from: Array) -> Array:
	return from.map(func(q: Dictionary) -> Dictionary: var c := q.duplicate(); c.at = null; return c)

# ------------------------------------------------------------ сколько и кого
static func count(kind: String, from: Array[Dictionary] = list) -> int: return from.filter(func(q: Dictionary) -> bool: return q.kind == kind).size()
static func mages() -> Array[Dictionary]: return list.filter(func(q: Dictionary) -> bool: return q.kind == MAGE)
## Сколько ещё таких поместится.
static func room(kind: String, from: Array[Dictionary] = list) -> int:
	var casts := kind == MAGE or kind in Foes.MAGIC
	return mini(MOST - from.size(), MAGES - from.filter(func(q: Dictionary) -> bool: return q.kind == MAGE or q.kind in Foes.MAGIC).size() if casts else MOST)

## Позвать ещё одного. false: больше не помещается.
static func add(kind: String, level := 1, school := 0, temper := 0, at: Variant = null) -> bool:
	if room(kind) <= 0: return false
	list.append(one(kind, level, school, temper, at))
	return true

## Столько таких врагов, лишние уходят с конца.
static func set_count(kind: String, n: int) -> void:
	for i in range(list.size() - 1, -1, -1):
		if count(kind) <= n: break
		if list[i].kind == kind: list.remove_at(i)
	while count(kind) < n and add(kind, 1, _school): pass

# ------------------------------------------------------------ коротко: первый маг
## Сила первого мага, 0 без магов.
static func level() -> int: return mages()[0].level if count(MAGE) > 0 else 0
static func set_level(v: int) -> void:
	if v <= 0: set_count(MAGE, 0); return
	if count(MAGE) == 0: list.push_front(one(MAGE, v, _school))
	else: mages()[0].level = clampi(v, 1, RANKS.size())
static func school() -> int: return mages()[0].school if count(MAGE) > 0 else _school
static func set_school(v: int) -> void:
	_school = clampi(v, 0, AILevel.SCHOOLS.size() - 1) as AILevel.School
	if count(MAGE) > 0: mages()[0].school = _school

# ------------------------------------------------------------ словами
## «1 рыцарь», «3 рыцаря», «5 рыцарей».
static func many(n: int, words: Array) -> String:
	var i := 2 if n % 100 in [11, 12, 13, 14] or n % 10 == 0 or n % 10 > 4 else 0 if n % 10 == 1 else 1
	return "%d %s" % [n, words[i]]

## Кто в списке, словами: «Архимаг бури и 2 рыцаря».
static func words(from: Array[Dictionary] = list) -> String:
	var out := PackedStringArray()
	var n := count(MAGE, from)
	if n == 1:
		for q in from: if q.kind == MAGE: out.append(AILevel.get_level(q.level, q.school).title)
	elif n > 1: out.append(many(n, ONE_MAGE))
	for id: String in Foes.LIST:
		var k := count(id, from)
		if k == 1: out.append(Foes.LIST[id].words[0])
		elif k > 1: out.append(many(k, Foes.LIST[id].words))
	if out.is_empty(): return "Никого"
	var line := out[0] if out.size() == 1 else ", ".join(out.slice(0, -1)) + " и " + out[-1]
	return line[0].to_upper() + line.substr(1)

# ------------------------------------------------------------ после победы
## Те же, но на шаг труднее: слабейший маг учится, а без магов приходит ещё один такой же рыцарь.
static func harder(from: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for q in from: out.append(q.duplicate())
	var weak: Dictionary = {}
	for q in out: if q.kind == MAGE and (weak.is_empty() or q.level < weak.level): weak = q
	if not weak.is_empty(): weak.level = mini(weak.level + 1, RANKS.size())
	elif not out.is_empty() and room(out[-1].kind, out) > 0: out.append(one(out[-1].kind))
	return out
