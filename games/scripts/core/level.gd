class_name Level
## Опыт и уровни обычной игры. Игра начинается с нулевого, каждый новый уровень даёт очко навыков и чуть прибавляет здоровья, маны и её возврата.
## Числа подобраны так: путь от пещеры до деревни вместе с её солдатами даёт 60, сама зачистка ещё 40: первый уровень.
## Опыт за врага даётся один раз: кто вернулся на место после гибели героя, второй раз опыта не принесёт.

const STEP := 100                     ## на первый уровень 100, на второй 200, на третий 300
const GIVES := {goblin = 1, goblin_stone = 2, goblin_archer = 2, goblin_dagger = 2, hobgoblin = 4, orc = 8, goblin_shaman = 5,
	sword = 2, archer = 2, shield = 3, spear = 3, thief = 3, heavy = 5, spear_strong = 5, hammer = 5, marksman = 5, thief_strong = 5}
const MAGE_GIVES: Array[int] = [12, 20, 35]   ## с мага по его силе
## Прибавка за каждый уровень. Маленькая: хорошо драться без вещей и пассивок герой должен нескоро. Рывка и возврата здоровья уровень не касается.
const HP := 4.0
const MANA := 4.0
const REGEN := 0.03                   ## доля от обычного возврата маны
## Задания и отбитые места. Новое: строка здесь и вызов Duel.deed(имя).
const DEEDS := {
	healer = 18,                      # лекарь у телеги спасён
	village = 40,                     # деревня отбита
	outpost = 20,                     # первый аванпост зачищен
}

static var level := 0
static var xp := 0                    ## набрано на этом уровне
static var got := {}                  ## за что опыт уже дали

static func need(l := level) -> int: return STEP * (l + 1)

static func worth(q: Dictionary) -> int:
	if q.kind == Roster.MAGE: return MAGE_GIVES[clampi(int(q.level), 1, MAGE_GIVES.size()) - 1]
	return GIVES.get(q.kind, 2)

## Сколько за это дадут. Деревня всегда доводит до первого уровня, даже если кого-то по дороге обошли: без очка не выучить щит.
static func prize(id: String) -> int: return maxi(DEEDS[id], need() - xp) if id == "village" and level == 0 else DEEDS[id]

## Дать опыт за то, за что ещё не давали. Сколько дали на самом деле.
static func gain(n: int, why: String) -> int:
	if got.has(why): return 0
	got[why] = true
	xp += n
	while xp >= need():
		xp -= need()
		level += 1
		ReadyTree.points += 1
	return n

static func hp() -> float: return HP * level if Story.on else 0.0
static func mana() -> float: return MANA * level if Story.on else 0.0
static func regen() -> float: return REGEN * level if Story.on else 0.0

## Сохранение версий 0.22 и 0.23: деревня уже отбита, а уровня за неё ещё не давали. Очко тогда дарил лекарь, had: он успел.
static func catch_up(had: bool) -> void:
	if level > 0 or not got.has("village"): return
	level = 1
	xp = 0
	if not had: ReadyTree.points += 1

static func forget() -> void:
	level = 0
	xp = 0
	got.clear()
