class_name Purse
## Кошелёк героя: монеты, купленные вещи и лишние склянки. Хранится отдельным файлом. Список вещей и цены лежат в Wardrobe.THINGS.

const START := 150                    ## столько монет в самом начале мастерской, чтобы было на что купить первую вещь. В обычной игре пусто
## Сколько монет падает с врага.
const PAY := {sword = 10, shield = 14, heavy = 22, spear = 16, spear_strong = 28, hammer = 30, archer = 12, marksman = 24, thief = 14, thief_strong = 24, goblin = 5, goblin_stone = 6, goblin_archer = 12, goblin_dagger = 12, goblin_shaman = 30, hobgoblin = 20}
const MAGE_PAY: Array[int] = [40, 70, 120]   ## с мага по его силе
const PRICE := 60                     ## цена вещи, у которой своей нет
const SELLS := 0.5                    ## за столько от цены торговец берёт обратно
const FLASK := 120                    ## первая лишняя склянка, следующая вдвое дороже
const FLASKS := 2                     ## больше не продаёт
const COIN: Array[String] = ["монета", "монеты", "монет"]

static var keeps := true              ## проверки выключают запись, чтобы не трогать кошелёк игрока
static var coins := 0 if Story.on else START
static var owned := {}                ## id вещи: куплена
static var flasks := 0                ## сколько зелий сверх обычных даётся на бой
static var strict := false            ## на странице «Персонаж» надевать только купленное

static func _static_init() -> void: _load()

static func words(n: int) -> String: return Roster.many(n, COIN)

# ------------------------------------------------------------ заработать и потратить
## Сколько монет несёт враг из списка боя (строка как в Roster.list).
static func worth(q: Dictionary) -> int:
	if q.kind == Roster.MAGE: return MAGE_PAY[clampi(int(q.level), 1, MAGE_PAY.size()) - 1]
	return PAY.get(q.kind, 10)

static func earn(n: int) -> void:
	coins += n
	save()

static func spend(n: int) -> bool:
	if n > coins: return false
	coins -= n
	save()
	return true

# ------------------------------------------------------------ вещи
## Облик не вещь: его не покупают.
static func sold(id: String) -> bool: return Wardrobe.THINGS[id].place != "look"
static func price(id: String) -> int: return int(Wardrobe.THINGS[id].get("price", PRICE))
static func back(id: String) -> int: return int(price(id) * SELLS)
static func has(id: String) -> bool: return owned.has(id) or not sold(id)

static func buy(id: String) -> bool:
	if has(id) or not spend(price(id)): return false
	owned[id] = true
	save()
	return true

static func sell(id: String) -> bool:
	if not owned.has(id): return false
	owned.erase(id)
	earn(back(id))
	return true

static func flask_price() -> int: return FLASK * (flasks + 1)
static func buy_flask() -> bool:
	if flasks >= FLASKS or not spend(flask_price()): return false
	flasks += 1
	save()
	return true

## Что из этих вещей можно надеть на странице «Персонаж».
static func allowed(ids: Array) -> Array: return ids.filter(has) if strict else ids

# ------------------------------------------------------------ файл
static func save() -> void:
	if not keeps: return
	var c := ConfigFile.new()
	c.set_value("purse", "coins", coins)
	c.set_value("purse", "flasks", flasks)
	c.set_value("purse", "strict", strict)
	c.set_value("purse", "owned", owned.keys())
	c.save(Story.file("purse"))

static func _load() -> void:
	owned = {}
	var c := ConfigFile.new()
	if c.load(Story.file("purse")) != OK: return
	coins = maxi(0, int(c.get_value("purse", "coins", coins)))
	flasks = clampi(int(c.get_value("purse", "flasks", 0)), 0, FLASKS)
	strict = bool(c.get_value("purse", "strict", false))
	owned.clear()
	for id: Variant in c.get_value("purse", "owned", []): if Wardrobe.THINGS.has(str(id)): owned[str(id)] = true
