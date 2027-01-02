class_name Camps
## Лагеря гоблинов: сколько очков стоит каждый, сколько и кого бывает в лагере, и готовые составы по этим правилам.
## Чем больше очков, тем опаснее гоблин. Поменял число здесь, и новые составы сразу считаются по нему.
## Строка лагеря (plan): size, step, map форма лагеря, look её вариант, kinds вид врага и сколько их.

## Орка в игре ещё нет. Появится в Foes.LIST, и составы с ним начнут выпадать сами.
const POINTS := {goblin = 1, goblin_stone = 2, goblin_archer = 2, goblin_dagger = 3, hobgoblin = 5, orc = 10, goblin_shaman = 12}
const WORDS: Array[String] = ["очко", "очка", "очков"]
const STEPS: Array[String] = ["Слабый", "Обычный", "Сильный"]

## heads: сколько голов всего. far: сколько с камнями и луком вместе, но ближних всегда не меньше половины.
## steps: по ступеням сложности. points: во сколько очков укладывается лагерь. mixes: какими бывают сильные,
## hob сколько хобгоблинов, magic шаманов, orc орков. Остальное добирают дубинки и кинжалы.
const SIZES := {
	small = {title = "Малый", full = "Малый лагерь", heads = [3, 8], far = [0, 3], steps = [
		{points = [5, 8], mixes = [{hob = [0, 0]}]},
		{points = [9, 12], mixes = [{hob = [1, 1]}]},
		{points = [13, 16], mixes = [{hob = [1, 1]}, {hob = [2, 2]}]}]},
	medium = {title = "Средний", full = "Средний лагерь", heads = [7, 15], far = [1, 5], steps = [
		{points = [25, 31], mixes = [{hob = [2, 3]}, {hob = [1, 1], magic = [1, 1]}]},
		{points = [32, 39], mixes = [{hob = [3, 3], magic = [1, 1]}, {hob = [4, 5]}, {hob = [1, 2], orc = [1, 1]}]},
		{points = [40, 48], mixes = [{hob = [1, 3], magic = [2, 2]}, {hob = [4, 5], magic = [1, 1]}, {hob = [1, 2], orc = [2, 2]}, {hob = [1, 2], magic = [1, 1], orc = [1, 1]}]}]},
	large = {title = "Большой", full = "Большой лагерь", heads = [16, 25], far = [4, 8], steps = [
		{points = [70, 79], mixes = [{hob = [4, 5], magic = [1, 2]}, {hob = [4, 5], magic = [1, 1], orc = [1, 1]}]},
		{points = [80, 89], mixes = [{hob = [5, 6], magic = [2, 2]}, {hob = [4, 5], magic = [2, 2], orc = [1, 1]}]},
		{points = [90, 100], mixes = [{hob = [6, 7], magic = [2, 2]}, {hob = [4, 6], magic = [3, 3]}, {hob = [4, 5], magic = [2, 2], orc = [1, 1]}]}]},
}
const MELEE: Array[String] = ["goblin", "goblin_dagger", "hobgoblin", "orc"]
const FAR: Array[String] = ["goblin_stone", "goblin_archer"]
const WHERE: Array[String] = ["Везде", "Лес", "Луг", "Пещера"]
const LANDS: Array[String] = ["", "wood", "meadow", "cave"]   ## часть имени карты
const OFFERS := 4                     ## столько составов предлагаем разом

static var size := "small"            ## что выбрано на странице «Лагеря»
static var step := 1
static var where := 0                 ## где: 0 везде, дальше по WHERE
static var look := 0                  ## вариант формы лагеря, который сейчас стоит
static var offers: Array[Dictionary] = []
static var now := {}                  ## какой из них взяли

# ------------------------------------------------------------ счёт
static func words(n: int) -> String: return Roster.many(n, WORDS)
static func sum(kinds: Dictionary) -> int:
	var out := 0
	for id: String in kinds: out += int(POINTS.get(id, 0)) * int(kinds[id])
	return out
static func heads(kinds: Dictionary) -> int: return kinds.values().reduce(func(a: int, b: int) -> int: return a + b, 0)
static func _of(kinds: Dictionary, ids: Array) -> int: return ids.reduce(func(a: int, id: String) -> int: return a + int(kinds.get(id, 0)), 0)
static func _in(n: int, span: Array) -> bool: return n >= span[0] and n <= span[1]

## Кто стоит в списке врагов: вид и сколько.
static func kinds_of(list: Array[Dictionary]) -> Dictionary:
	var out := {}
	for q in list: out[q.kind] = int(out.get(q.kind, 0)) + 1
	return out

## Подходит ли состав под правила этого размера и ступени.
static func suits(kinds: Dictionary, size_: String, step_: int) -> bool:
	var q: Dictionary = SIZES[size_]
	var all := heads(kinds)
	return _in(all, q.heads) and _in(sum(kinds), q.steps[step_].points) and _in(_of(kinds, FAR), q.far) and _of(kinds, MELEE) * 2 >= all \
		and mixes(size_, step_).any(func(m: Dictionary) -> bool: return _in(int(kinds.get("hobgoblin", 0)), m.hob) and _in(int(kinds.get("goblin_shaman", 0)), m.get("magic", [0, 0])) and _in(int(kinds.get("orc", 0)), m.get("orc", [0, 0])))

## Какими тут бывают сильные. Пока орка нет, составы с ним пропускаем.
static func mixes(size_: String, step_: int) -> Array: return (SIZES[size_].steps[step_].mixes as Array).filter(func(m: Dictionary) -> bool: return not m.has("orc") or Foes.LIST.has("orc"))

# ------------------------------------------------------------ состав
## Случайный состав по правилам: сначала сильные, потом дальние, а недостающие очки набирают кинжалами.
static func roll(size_: String, step_: int, rng: RandomNumberGenerator) -> Dictionary:
	var q: Dictionary = SIZES[size_]
	var all := mixes(size_, step_)
	var mix: Dictionary = all[rng.randi() % all.size()]
	for i in 600:
		var out := {hobgoblin = _pick(mix.hob, rng), goblin_shaman = _pick(mix.get("magic", [0, 0]), rng), orc = _pick(mix.get("orc", [0, 0]), rng)}
		var far := _pick(q.far, rng)
		out.goblin_stone = rng.randi_range(0, far)
		out.goblin_archer = far - out.goblin_stone
		var plain := _pick(q.heads, rng) - heads(out)
		if plain < 0: continue
		var lack := _pick(q.steps[step_].points, rng) - sum(out) - plain
		if lack < 0 or lack > plain * 2: continue
		out.goblin_dagger = lack / 2                                      # кинжал вместо дубинки добавляет два очка
		out.goblin = plain - out.goblin_dagger
		for id: String in out.keys(): if out[id] == 0: out.erase(id)
		if suits(out, size_, step_): return out
	push_error("Лагерь %s %d: по этим правилам состав не собрать" % [size_, step_])
	return {goblin = q.heads[0]}

static func _pick(span: Array, rng: RandomNumberGenerator) -> int: return rng.randi_range(span[0], span[1])

## Несколько составов, как можно меньше похожих друг на друга, и каждому своя форма лагеря.
static func deal(size_ := size, step_ := step, n := OFFERS, seed_ := randi()) -> Array[Dictionary]:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var pool: Array[Dictionary] = []
	for i in n * 6: pool.append(roll(size_, step_, rng))
	var maps := Maps.camps(size_).filter(func(id: String) -> bool: return where == 0 or id.contains("_%s_" % LANDS[where]))
	var first := rng.randi() % maps.size()
	var out: Array[Dictionary] = []
	for i in n:
		var best := pool[0]
		var most := -1.0
		for k in pool:
			var near := INF
			for q in out: near = minf(near, _apart(k, q.kinds))
			if near > most: most = near; best = k
		pool.erase(best)
		out.append({size = size_, step = step_, map = maps[(first + i) % maps.size()], look = rng.randi() % 100000, kinds = best})
	return out

## Насколько составы разные: чужой хобгоблин заметнее лишней дубинки.
static func _apart(a: Dictionary, b: Dictionary) -> float:
	var out := 0.0
	for id: String in POINTS: out += absf(int(a.get(id, 0)) - int(b.get(id, 0))) * sqrt(POINTS[id])
	return out

## Список врагов для Roster.
static func crew(kinds: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: String in Foes.LIST: for i in int(kinds.get(id, 0)): out.append(Roster.one(id))
	return out

## Врагов с тех пор не меняли руками: стоит ровно то, что предложили.
static func untouched() -> bool: return not now.is_empty() and now.map == Settings.map and kinds_of(Roster.list) == now.kinds
