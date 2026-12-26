class_name Kit
## Какие пять скиллов взяты в бой и на каких клавишах. Скиллов больше, чем мест, поэтому набор это выбор.

## id (он же «кнопка» в Intent и имя значка): название, скилл, стихия, подсказка
const SKILLS := {
	bolt = ["Мана-снаряд", Mage.Skill.BOLT, "мана", "держи, и стреляет подряд"],
	shield = ["Мана-щит", Mage.Skill.SHIELD, "мана", "включить и выключить, удары съедают ману"],
	fireball = ["Фаербол", Mage.Skill.FIREBALL, "огонь", "держи, чтобы зарядить, отпусти, чтобы бросить"],
	flame = ["Огнемёт", Mage.Skill.FLAME, "огонь", "держи; вихрь от него загорается"],
	pillar = ["Столб огня", Mage.Skill.PILLAR, "огонь", "бьёт из земли под прицелом"],
	blade = ["Ветряное лезвие", Mage.Skill.BLADE, "ветер", "быстрое, недалеко; сквозь огонь загорается"],
	vortex = ["Вихрь", Mage.Skill.VORTEX, "ветер", "идёт вперёд, тянет и режет; влей в него огонь"],
	gust = ["Порыв", Mage.Skill.GUST, "ветер", "отбрасывает врага, возвращает снаряды"],
}
enum { TITLE, SKILL, SCHOOL, NOTE }

## Клавиша места хранится в Settings под именем скилла, который стоял там сначала: так файл настроек понимают и прежние версии.
const KEYS: Array[String] = ["bolt", "fireball", "flame", "pillar", "shield"]
const FIRE: Array[String] = ["bolt", "fireball", "flame", "pillar", "shield"]
const BOTH: Array[String] = ["blade", "fireball", "flame", "vortex", "shield"]
const WIND: Array[String] = ["bolt", "blade", "gust", "vortex", "shield"]
const READY: Array[Array] = [["Огонь", FIRE], ["Огонь и ветер", BOTH], ["Ветер", WIND]]

static var slots: Array[String] = BOTH.duplicate()

## Поставить скилл на место. Если он уже стоит на другом, они меняются местами.
static func put(slot: int, id: String) -> void:
	var was := slots.find(id)
	if was >= 0: slots[was] = slots[slot]
	slots[slot] = id

static func load_from(from: Variant) -> void:
	if not from is Array or (from as Array).size() != KEYS.size(): return
	var got: Array[String] = []
	for id: Variant in from:
		if not id is String or not SKILLS.has(id) or got.has(id): return
		got.append(id)
	slots = got

## Номер готового набора или -1, если свой.
static func ready_one() -> int:
	for i in READY.size(): if READY[i][1] == slots: return i
	return -1

static func title() -> String:
	var i := ready_one()
	return READY[i][0] if i >= 0 else "Свой"

static func key(id: String) -> String:
	var i := slots.find(id)
	return Settings.hint(KEYS[i]) if i >= 0 else ""

static func color(id: String) -> Color:
	return {"мана": Look.MANA, "огонь": Look.FIRE, "ветер": Look.WIND}[SKILLS[id][SCHOOL]]
