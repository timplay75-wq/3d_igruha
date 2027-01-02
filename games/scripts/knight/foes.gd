class_name Foes
## Враги с готовым видом: кого можно позвать в бой. Все они Knight, поэтому отряд и бой обращаются с ними одинаково.
## Кроме тех, кто в MAGIC: шаман это Mage, живёт по правилам магов, и отряд его прикрывает.
## words: один, два, пять таких врагов.

const LIST := {
	sword = {title = "Рыцарь", words = ["рыцарь", "рыцаря", "рыцарей"], note = "Меч и три удара. Бьют по двое, остальные заходят с боков", scene = "res://scenes/knight.tscn"},
	shield = {title = "Рыцарь со щитом", words = ["щитоносец", "щитоносца", "щитоносцев"], note = "Спереди закрыт, магия проходит слабо. Обойди сбоку или отбрось щит", scene = "res://scenes/knight_shield.tscn"},
	heavy = {title = "Сильный рыцарь", words = ["сильный рыцарь", "сильных рыцаря", "сильных рыцарей"], note = "Больше и медленнее, слабые попадания его не сбивают", scene = "res://scenes/knight_heavy.tscn"},
	spear = {title = "Копейщик", words = ["копейщик", "копейщика", "копейщиков"], note = "Колет издалека из-за щита, на уколе открыт. От разбега уйди вбок, лучше за камень", scene = "res://scenes/knight_spear.tscn"},
	spear_strong = {title = "Сильный копейщик", words = ["сильный копейщик", "сильных копейщика", "сильных копейщиков"], note = "Турнирное копьё: частый разбег с доводкой, вблизи три укола подряд. Еле живой бросает его", scene = "res://scenes/knight_spear_strong.tscn"},
	hammer = {title = "Рыцарь с молотом", words = ["молотобоец", "молотобойца", "молотобойцев"], note = "Самый медленный и крепкий. Гасит снаряды, от удара в землю уходи рывком", scene = "res://scenes/knight_hammer.tscn"},
	archer = {title = "Лучник", words = ["лучник", "лучника", "лучников"], note = "Держится далеко и целится, пока видна линия выстрела. Вплотную отбегает", scene = "res://scenes/archer.tscn"},
	marksman = {title = "Сильный лучник", words = ["сильный лучник", "сильных лучника", "сильных лучников"], note = "Каждая четвёртая стрела тяжёлая, по стоящему чаще. Подойдёшь: кувырок и выстрел", scene = "res://scenes/marksman.tscn"},
	thief = {title = "Вор", words = ["вор", "вора", "воров"], note = "Бьёт кинжалами со спины и сбивает касты. Два рывка подряд, потом три секунды без них", scene = "res://scenes/thief.tscn"},
	thief_strong = {title = "Сильный вор", words = ["сильный вор", "сильных вора", "сильных воров"], note = "Крепче и быстрее, кинжал отравлен. Надолго прячется в дыму", scene = "res://scenes/thief_strong.tscn"},
	goblin = {title = "Гоблин", words = ["гоблин", "гоблина", "гоблинов"], note = "Мелкий, юркий и очень слабый. Сбивает касты дубинкой, издалека прыгает. Мана-щит ему не пробить", scene = "res://scenes/goblin.tscn"},
	goblin_stone = {title = "Гоблин с камнями", words = ["гоблин с камнями", "гоблина с камнями", "гоблинов с камнями"], note = "Кидает камни издалека и сбивает касты. Подойдёшь быстро: убегает и кидает снова", scene = "res://scenes/goblin_stone.tscn"},
	goblin_archer = {title = "Гоблин с луком", words = ["гоблин с луком", "гоблина с луком", "гоблинов с луком"], note = "Крупнее и крепче мелкого. Целится, пока видна линия выстрела, вплотную отбегает", scene = "res://scenes/goblin_archer.tscn"},
	goblin_dagger = {title = "Гоблин с кинжалом", words = ["гоблин с кинжалом", "гоблина с кинжалом", "гоблинов с кинжалом"], note = "Крупнее мелкого и бьёт больнее. В прыжке вонзает кинжал двумя руками", scene = "res://scenes/goblin_dagger.tscn"},
	goblin_shaman = {title = "Гоблин-шаман", words = ["гоблин-шаман", "гоблина-шамана", "гоблинов-шаманов"], note = "Прячется за своими, долго колдует сильный огонь, лечит гоблинов вокруг и приводит их в ярость", scene = "res://scenes/goblin_shaman.tscn"},
	hobgoblin = {title = "Хобгоблин", words = ["хобгоблин", "хобгоблина", "хобгоблинов"], note = "Большой, здоровый и тёмный, с тяжёлой дубиной. Раскручивается, а удар на бегу ломает мана-щит", scene = "res://scenes/hobgoblin.tscn"},
	orc = {title = "Орк", words = ["орк", "орка", "орков"], note = "Огромный, слабое его не сбивает. Режет воздух тесаком, и следы летят в тебя. В прыжке ломает мана-щит", scene = "res://scenes/orc.tscn"},
}

## На что смотреть, когда он выходит.
## Кто стреляет издалека: им место в заднем ряду.
const SHOOTERS := ["archer", "marksman", "goblin_stone", "goblin_archer", "goblin_shaman"]
const MAGIC := ["goblin_shaman"]
const HINTS := {
	sword = "Блеснул меч: уходи вбок",
	shield = "Щитоносца обходи сбоку",
	heavy = "Сильного рыцаря слабый удар не собьёт",
	spear = "Копейщик на уколе открыт",
	spear_strong = "Еле живой копейщик бросит копьё",
	hammer = "От молота в землю уходи рывком",
	archer = "Видна линия выстрела: уходи с неё",
	marksman = "Стрела светится: сбей его или уходи",
	thief = "Вор отпрыгнул дважды: лови его",
	thief_strong = "В дыму вора выдаёт пыль",
	goblin = "Присел гоблин: сейчас прыгнет",
	goblin_stone = "Полез в мешок: сейчас бросит камень",
	goblin_archer = "Гоблин натянул лук: уходи с линии",
	goblin_dagger = "Поднял кинжал над головой: уходи вбок",
	goblin_shaman = "Шаман колдует долго: успей попасть",
	hobgoblin = "Раскрутится хобгоблин: отойди и бей, когда встанет",
	orc = "Орк приземлился: тесак застрял, бей",
}

## Любой гоблин: таких шаман лечит и злит.
static func goblin(f: Fighter) -> bool: return f is Goblin or f is StoneGoblin or f is GoblinArcher or f is Hobgoblin or f is GoblinShaman

## Готовый враг с мозгом: осталось добавить в сцену и сказать мозгу, где камни (covers) и край экрана (view).
static func make(id: String) -> Knight:
	var k := (load(LIST[id].scene) as PackedScene).instantiate() as Knight
	k.set_brain(brain_for(k))
	return k

## То же для того, кто колдует.
static func caster(id: String) -> Mage:
	var m := (load(LIST[id].scene) as PackedScene).instantiate() as Mage
	m.set_brain(ShamanBrain.new())
	return m
static func level(id: String) -> AILevel: return ShamanBrain.level() if id in MAGIC else null

static func brain_for(k: Knight) -> KnightBrain:
	if k is Marksman: return MarksmanBrain.new()
	if k is StoneGoblin: return StoneGoblinBrain.new()
	if k is Archer: return ArcherBrain.new()
	if k is Orc: return OrcBrain.new()
	if k is Hobgoblin: return HobgoblinBrain.new()
	if k is SpearKnight: return SpearBrain.new()
	if k is HammerKnight: return HammerBrain.new()
	if k is Thief: return ThiefBrain.new()
	if k is Goblin: return GoblinBrain.new()
	return KnightBrain.new()
