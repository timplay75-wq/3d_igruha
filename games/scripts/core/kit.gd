class_name Kit
## Какие пять скиллов взяты в бой и на каких клавишах. Скиллов больше, чем мест, поэтому набор это выбор.

## id (он же «кнопка» в Intent и имя значка): название, скилл, стихия, подсказка
const SKILLS := {
	bolt = ["Мана-снаряд", Mage.Skill.BOLT, "мана", "держи, и стреляет подряд"],
	shield = ["Мана-щит", Mage.Skill.SHIELD, "мана", "включить и выключить, удары съедают ману"],
	fireball = ["Фаербол", Mage.Skill.FIREBALL, "огонь", "держи, чтобы зарядить, отпусти, чтобы бросить"],
	flame = ["Огнемёт", Mage.Skill.FLAME, "огонь", "держи; вихрь от него загорается"],
	pillar = ["Столб огня", Mage.Skill.PILLAR, "огонь", "бьёт из земли под прицелом"],
	blade = ["Разрез", Mage.Skill.BLADE, "ветер", "широко, насквозь; огонь берёт себе, шар раздувает"],
	vortex = ["Вихрь", Mage.Skill.VORTEX, "ветер", "тянет к себе всё и режет; влей в него огонь"],
	gust = ["Порыв", Mage.Skill.GUST, "ветер", "швыряет врага и снаряды, тебя чуть назад"],
	drill = ["Сверло", Mage.Skill.DRILL, "ветер", "держи и закручивай; прошивает всё, щит ломает рано"],
	sweep = ["Взмах", Mage.Skill.SWEEP, "ветер", "широкая дуга перед тобой режет всё, и щит"],
	rift = ["Рассечение", Mage.Skill.RIFT, "ветер", "линия под прицелом, через миг режет всё, и щит"],
	wave = ["Волна", Mage.Skill.WAVE, "ветер", "серп в 4 метра шириной, насквозь"],
	icicle = ["Сосулька", 100, "лёд", "держи, летят подряд; с четвёртой враг замёрзнет"],
	ice_wall = ["Ледяная стена", 101, "лёд", "закрывает путь; огонь её рушит, ветер хуже"],
	frost = ["Мороз по земле", 102, "лёд", "наледь бежит вперёд, на ней ноги вязнут"],
	chill = ["Холод вокруг", 103, "лёд", "включить и выключить, студит всех рядом"],
	ice_beam = ["Ледяной луч", 104, "лёд", "держи на враге, и он замёрзнет"],
	shackles = ["Оковы", 105, "лёд", "заряди и отпусти: сковывает ноги, ломает щит"],
	hail = ["Град", 106, "лёд", "глыбы льда под прицел, три секунды; бьёт и тебя"],
	shatter = ["Раскол", 107, "лёд", "всплеск маны: взрывает весь лёд вокруг и холод на врагах"],
	ice_mode = ["Ледяной режим", 108, "лёд", "ветер морозит, лёд сильнее, огонь слабее"],
	fire_mode = ["Огненный режим", 109, "огонь", "ветер горит, огонь сильнее, лёд слабее"],
	fire_wall = ["Стена огня", 110, "огонь", "полоса пламени поперёк пути"],
	meteor = ["Метеор", 111, "огонь", "падает под прицел, долго, зато больно"],
	fire_ring = ["Огненное кольцо", 112, "огонь", "вал огня во все стороны, ломает щиты"],
	phoenix = ["Жар феникса", 113, "огонь", "рывок сквозь врага и его щит, след горит"],
	hurricane = ["Ураган", 114, "ветер", "держи: всех вокруг несёт и режет; отпустишь, расшвыряет"],
	blade_fan = ["Веер разрезов", 115, "ветер", "пять разрезов веером, в сторону не уйти"],
	wind_step = ["Шаг ветра", 116, "ветер", "далёкий рывок за ману, сбивает всех на пути"],
	ice_breath = ["Ледяное дыхание", 117, "лёд", "держи: широкая струя холода изо рта, за две секунды враг замёрз"],
	ice_spikes = ["Ледяные клыки", 118, "лёд", "иней под прицелом, миг, и из земли бьют шипы: подбросит"],
	fire_swarm = ["Рой искр", 119, "огонь", "пять искр сами находят врага и поджигают"],
	wind_pull = ["Рывок на себя", 120, "ветер", "рвёт к тебе всех, кто впереди: тащи в огонь или на лёд"],
}
enum { TITLE, SKILL, SCHOOL, NOTE }

## В обычной игре рывок тоже занимает одно из пяти мест. Он слушается и своей клавиши, и клавиши места.
const DASH := ["Рывок", -1, "мана", "отскочить, маны не стоит"]

## Клавиша места хранится в Settings под именем скилла, который стоял там сначала: так файл настроек понимают и прежние версии.
const KEYS: Array[String] = ["bolt", "fireball", "flame", "pillar", "shield"]
const FIRE: Array[String] = ["bolt", "fireball", "flame", "pillar", "shield"]
const BOTH: Array[String] = ["blade", "fireball", "flame", "vortex", "shield"]
const WIND: Array[String] = ["bolt", "blade", "gust", "vortex", "shield"]
const ICE: Array[String] = ["bolt", "shackles", "ice_beam", "ice_wall", "shield"]
const COLD: Array[String] = ["blade", "shackles", "ice_beam", "vortex", "shield"]
const READY: Array[Array] = [["Огонь", FIRE], ["Огонь и ветер", BOTH], ["Ветер", WIND], ["Лёд", ICE], ["Лёд и ветер", COLD]]

static var slots: Array[String] = Story.START.duplicate() if Story.on else BOTH.duplicate()   ## "": место пустое

static func row(id: String) -> Array: return DASH if id == "dash" else SKILLS[id]
static func name_of(id: String) -> String: return row(id)[TITLE]

## Что герой умеет: из этого собирают пятёрку.
static func known() -> Array:
	if not Story.on: return SKILLS.keys()
	return ["bolt", "dash"] + (["shield"] if ReadyTree.has("shield") else [])

## Есть ли у героя обычный рывок. В мастерской он всегда при нём.
static func dashes() -> bool: return not Story.on or slots.has("dash")

## Выучил новый скилл: он встаёт на любимое место или на первое пустое.
static func learn(id: String, at: int) -> void:
	if slots.has(id): return
	var free := at if slots[at] == "" else slots.find("")
	if free >= 0: slots[free] = id

## Клавиша места, как её подписать.
static func cap(i: int) -> String: return Settings.hint("dash" if slots[i] == "dash" else KEYS[i])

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

## Сколько стоит, словами. Числа берём из Balance: их меняют правила.
static func cost(id: String) -> String:
	if id == "dash": return "без маны"
	if Spells.has(id): return Spells.make(id, null).price()
	match id:
		"shield": return "ману снимают удары"
		"fireball": return "до %d маны за полный" % roundi(Balance.FIREBALL_COST_FULL)
		"flame": return "%d маны в секунду" % roundi(Balance.FLAME_COST)
		"drill": return "до %d маны за полное" % roundi(Balance.DRILL_COST_FULL)
	return "%d маны" % roundi({"bolt": Balance.BOLT_COST, "pillar": Balance.PILLAR_COST, "blade": Balance.BLADE_COST, "vortex": Balance.VORTEX_COST, "gust": Balance.GUST_COST, "sweep": Balance.SWEEP_COST, "rift": Balance.RIFT_COST, "wave": Balance.WAVE_COST}[id])

static func color(id: String) -> Color:
	return {"мана": Look.MANA, "огонь": Look.FIRE, "ветер": Look.WIND, "лёд": Look.ICE}[row(id)[SCHOOL]]
