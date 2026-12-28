class_name Gear
extends RefCounted
## Что надетые вещи дают в бою. Одинаковые прибавки складываются. Сами вещи и их числа в Wardrobe.THINGS, поле gives.
## Новая прибавка: переменная здесь, строка в SAYS и место в правилах, где она действует (почти все в Mage).

## Как прибавка звучит. Доли показываем в процентах, у минуса свои слова.
const SAYS := {
	hp = "+%d к здоровью", mana = "+%d к запасу маны",
	regen = "мана возвращается быстрее на %d%%", cost = "скиллы дешевле на %d%%",
	magic = "магия сильнее на %d%%", fire = "огонь сильнее на %d%%", wind = "ветер сильнее на %d%%", ice = "лёд сильнее на %d%%",
	haste = "колдуешь быстрее на %d%%", hits = "удары вблизи сильнее на %d%%", hands = "удары вблизи быстрее на %d%%",
	guard = "урона меньше на %d%%", burnless = "огонь ранит слабее на %d%%", coldless = "холод берёт слабее на %d%%",
	shield = "щит тратит на удары меньше маны на %d%%", heals = "если 4 с не ранили, лечит по %d в секунду",
	potion = "зелье лечит сильнее на %d%%", potions = "+%d зелье", speed = "ходишь быстрее на %d%%",
	dashes = "ещё %d рывок в запасе", dash_back = "рывок возвращается быстрее на %d%%", dash_far = "рывок дальше на %d%%",
	dash_mana = "каждый рывок даёт %d маны", dash_run = "после рывка бежишь быстрее на %d%%",
	dash_fire = "в рывке поджигает тех, кого задел", dash_cold = "в рывке замораживает наполовину тех, кого задел",
	ambush = "первый удар вблизи после рывка сильнее на %d%%",
}
const WHOLE := ["hp", "mana", "heals", "potions", "dashes", "dash_mana"]       ## не доли, а штуки

var weapon := Weapon.new()
var hp := 0.0
var mana := 0.0
var regen := 0.0
var cost := 0.0
var magic := 0.0
var fire := 0.0
var wind := 0.0
var ice := 0.0
var haste := 0.0
var hits := 0.0
var hands := 0.0
var guard := 0.0
var burnless := 0.0
var coldless := 0.0
var shield := 0.0
var heals := 0.0
var potion := 0.0
var potions := 0.0
var speed := 0.0
var dashes := 0.0
var dash_back := 0.0
var dash_far := 0.0
var dash_mana := 0.0
var dash_run := 0.0
var dash_fire := 0.0
var dash_cold := 0.0
var ambush := 0.0

## worn: место и id вещи, как в Wardrobe.worn.
static func of(worn: Dictionary) -> Gear:
	var g := Gear.new()
	for place: String in worn:
		var gives: Dictionary = Wardrobe.THINGS[worn[place]].get("gives", {})
		for k: String in gives: g.set(k, g.get(k) + gives[k])
	g.weapon = Weapon.of(worn.get("right", ""))
	return g

## Во сколько раз сильнее эта стихия.
func power(s: Spells.School) -> float:
	return 1.0 + magic + [0.0, fire, wind, ice][s]

## Прибавки словами, через запятую, с большой буквы.
static func words(gives: Dictionary) -> String:
	var out := PackedStringArray()
	for k: String in gives:
		var v: float = gives[k]
		var line: String = SAYS[k] if v > 0.0 else (SAYS[k] as String).replace("быстрее", "медленнее")
		out.append(line % roundi(absf(v) * (1.0 if k in WHOLE else 100.0)) if "%d" in line else line)
	var all := ", ".join(out)
	return all.left(1).to_upper() + all.substr(1)
