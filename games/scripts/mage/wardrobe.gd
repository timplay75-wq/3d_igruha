class_name Wardrobe
## Гардероб героя: какие есть вещи и что сейчас надето. Что вещь даёт в бою, говорит gives (см. Gear), чем бьёт оружие, Balance.WEAPONS.
## Надевает картинка героя: MageVisual.wear(). Новая вещь: строка в THINGS, а если нужна своя модель, файл в assets/models/things.
##
## mesh: кусок модели героя, его только показать. file: отдельная модель в руку, hold: как её держат.
## tint: во сколько раз ярче красный, зелёный и синий. glow: то же для того, что светится. size: размер. hides: какие волосы прячет.
## gives: прибавки в бою. price: сколько стоит у торговца. Новая вещь может взять чужую модель и другой цвет.
## cloth: плащ из ткани, цвета снаружи, изнутри и у каймы.

const PLACES := {look = "Облик", head = "Голова", shoulders = "Плечи", body = "Тело", back = "Спина", wrists = "Запястья", right = "Правая рука", left = "Левая рука"}
const THINGS := {
	guy = {title = "Парень", place = "look", note = "Всё надевается отдельно", model = "res://assets/models/hero.glb"},
	elder = {title = "Седой маг", place = "look", note = "Прежний герой, доспехи свои", model = "res://assets/models/mage_hero.glb"},
	# ---- голова
	helmet = {title = "Стальной шлем", place = "head", note = "Лицо открыто, щёки и затылок закрыты", mesh = "Helmet", hides = ["Hair", "HairTop"], gives = {hp = 25}, price = 80},
	helmet_gold = {title = "Золочёный шлем", place = "head", note = "Тот же, но праздничный", mesh = "Helmet", hides = ["Hair", "HairTop"], tint = Vector3(1.85, 0.98, 0.20), gives = {hp = 15, mana = 15}, price = 180},
	hat = {title = "Соломенная шляпа", place = "head", note = "С кожаной лентой", mesh = "Hat", hides = ["HairTop"], gives = {regen = 0.20}, price = 60},
	hat_blue = {title = "Синяя шляпа", place = "head", note = "В ней легче копить силу", mesh = "Hat", hides = ["HairTop"], tint = Vector3(0.28, 0.75, 4.2), gives = {mana = 30}, price = 90},
	hat_green = {title = "Зелёная шляпа", place = "head", note = "Для бережливых", mesh = "Hat", hides = ["HairTop"], tint = Vector3(0.32, 1.05, 0.85), gives = {cost = 0.12}, price = 160},
	hat_red = {title = "Шляпа огня", place = "head", note = "Чуть пахнет дымом", mesh = "Hat", hides = ["HairTop"], tint = Vector3(1.45, 0.28, 0.45), gives = {fire = 0.20}, price = 200},
	hat_sky = {title = "Шляпа ветра", place = "head", note = "Никогда не слетает", mesh = "Hat", hides = ["HairTop"], tint = Vector3(0.62, 1.9, 4.6), gives = {wind = 0.20}, price = 200},
	hat_white = {title = "Шляпа льда", place = "head", note = "Холодит лоб", mesh = "Hat", hides = ["HairTop"], tint = Vector3(2.1, 3.2, 8.0), gives = {ice = 0.20}, price = 200},
	# ---- плечи
	pauldrons = {title = "Стальные наплечники", place = "shoulders", note = "По три пластины на плечо", mesh = "Pauldrons", gives = {hp = 10}, price = 50},
	pauldrons_gold = {title = "Золочёные наплечники", place = "shoulders", note = "Пара к золочёному шлему", mesh = "Pauldrons", tint = Vector3(1.85, 0.98, 0.20), gives = {mana = 10}, price = 70},
	# ---- тело
	plate = {title = "Стальная кираса", place = "body", note = "Поверх рубахи", mesh = "Breastplate", gives = {hp = 35}, price = 120},
	plate_black = {title = "Чёрная кираса", place = "body", note = "Воронёная сталь", mesh = "Breastplate", tint = Vector3(0.26, 0.28, 0.34), gives = {guard = 0.15}, price = 200},
	plate_gold = {title = "Золочёная кираса", place = "body", note = "Для парада", mesh = "Breastplate", tint = Vector3(1.85, 0.98, 0.20), gives = {hp = 20, mana = 20}, price = 250},
	plate_bronze = {title = "Тяжёлая кираса", place = "body", note = "Толстая бронза", mesh = "Breastplate", tint = Vector3(0.95, 0.52, 0.26), gives = {hp = 60, speed = -0.08}, price = 180},
	plate_red = {title = "Кираса огня", place = "body", note = "Калёная", mesh = "Breastplate", tint = Vector3(1.25, 0.20, 0.13), gives = {hp = 15, burnless = 0.40}, price = 160},
	plate_blue = {title = "Кираса льда", place = "body", note = "Подбита мехом", mesh = "Breastplate", tint = Vector3(0.24, 0.62, 1.45), gives = {hp = 15, coldless = 0.50}, price = 160},
	plate_green = {title = "Кираса лекаря", place = "body", note = "Внутри вшиты травы", mesh = "Breastplate", tint = Vector3(0.26, 0.85, 0.36), gives = {heals = 2}, price = 220},
	plate_white = {title = "Кираса странника", place = "body", note = "С петлями под склянки", mesh = "Breastplate", tint = Vector3(1.65, 1.65, 1.60), gives = {potions = 1, potion = 0.30}, price = 200},
	# ---- спина
	cape = {title = "Синий плащ", place = "back", note = "Летит за движением", mesh = "Mantle", cloth = [Color(0.17, 0.30, 0.50), Color(0.09, 0.14, 0.24), Color(0.18, 0.7, 1.0)], gives = {dashes = 1}, price = 300},
	cape_gray = {title = "Плащ гонца", place = "back", note = "Лёгкий, дорожный", mesh = "Mantle", cloth = [Color(0.42, 0.43, 0.46), Color(0.20, 0.20, 0.23), Color(0.85, 0.88, 0.95)], gives = {dash_back = 0.40}, price = 180},
	cape_green = {title = "Плащ следопыта", place = "back", note = "Цвета леса", mesh = "Mantle", cloth = [Color(0.16, 0.36, 0.20), Color(0.08, 0.17, 0.10), Color(0.45, 0.95, 0.40)], gives = {dash_far = 0.40}, price = 160},
	cape_red = {title = "Огненный плащ", place = "back", note = "С огненной каймой", mesh = "Mantle", cloth = [Color(0.44, 0.12, 0.12), Color(0.20, 0.07, 0.08), Color(1.0, 0.42, 0.10)], gives = {dash_fire = 1}, price = 260},
	cape_white = {title = "Плащ инея", place = "back", note = "Кайма не тает", mesh = "Mantle", cloth = [Color(0.74, 0.82, 0.90), Color(0.36, 0.46, 0.60), Color(0.55, 0.88, 1.0)], gives = {dash_cold = 0.5}, price = 260},
	cape_black = {title = "Плащ убийцы", place = "back", note = "Кайма горит фиолетовым", mesh = "Mantle", cloth = [Color(0.12, 0.12, 0.15), Color(0.07, 0.06, 0.09), Color(0.62, 0.30, 1.0)], gives = {ambush = 1.0}, price = 240},
	cape_sky = {title = "Плащ ветра", place = "back", note = "Подталкивает в спину", mesh = "Mantle", cloth = [Color(0.18, 0.48, 0.48), Color(0.08, 0.22, 0.24), Color(0.40, 1.0, 0.85)], gives = {dash_run = 0.30}, price = 170},
	cape_gold = {title = "Плащ маны", place = "back", note = "Расшит золотой нитью", mesh = "Mantle", cloth = [Color(0.52, 0.38, 0.12), Color(0.24, 0.16, 0.07), Color(0.30, 0.75, 1.0)], gives = {dash_mana = 8}, price = 220},
	# ---- запястья
	mana_rings = {title = "Браслеты запаса", place = "wrists", note = "Тускнеют, когда кончается мана", mesh = "ManaRings", glow = Vector3(0.05, 0.60, 1.5), gives = {mana = 30}, price = 100},
	mana_rings_green = {title = "Браслеты прилива", place = "wrists", note = "Тёплые на ощупь", mesh = "ManaRings", glow = Vector3(0.15, 1.3, 0.35), gives = {regen = 0.25}, price = 140},
	mana_rings_violet = {title = "Браслеты бережливости", place = "wrists", note = "Звенят перед кастом", mesh = "ManaRings", glow = Vector3(0.85, 0.22, 1.5), gives = {cost = 0.15}, price = 200},
	mana_rings_gold = {title = "Браслеты мастера", place = "wrists", note = "Всего понемногу", mesh = "ManaRings", glow = Vector3(1.5, 0.85, 0.12), gives = {mana = 12, regen = 0.10, cost = 0.05}, price = 260},
	rings = {title = "Медные браслеты", place = "wrists", note = "По два на руку, руки в них легче", mesh = "Rings", gives = {haste = 0.15}, price = 180},
	bracers = {title = "Кожаные наручи", place = "wrists", note = "На ремнях, до локтя", mesh = "Bracers", gives = {hits = 0.25}, price = 80},
	bracers_black = {title = "Наручи вора", place = "wrists", note = "Чёрная кожа", mesh = "Bracers", tint = Vector3(0.30, 0.32, 0.42), gives = {hands = 0.20}, price = 150},
	bracers_steel = {title = "Наручи стража", place = "wrists", note = "Обиты серебром", mesh = "Bracers", tint = Vector3(2.2, 3.1, 4.6), gives = {shield = 0.30}, price = 160},
	# ---- правая рука. Чем бьют: Balance.WEAPONS, ключ тот же. pair: такая же вещь и в левой
	dagger = {title = "Кинжал", place = "right", note = "Короткий и быстрый", file = "dagger", hold = "blade", price = 50},
	daggers = {title = "Парные кинжалы", place = "right", note = "Занимают обе руки", file = "dagger", hold = "blade", pair = true, price = 120},
	sword = {title = "Меч", place = "right", note = "Обычный, одной рукой", file = "sword", hold = "blade", price = 80},
	falchion = {title = "Фальшион", place = "right", note = "Кривой и широкий, рубит всех вокруг", file = "falchion", hold = "blade", price = 110},
	sword_golden = {title = "Королевский меч", place = "right", note = "Золотой клинок, видно издалека", file = "sword_golden", hold = "blade", price = 350},
	greatsword = {title = "Двуручный меч", place = "right", note = "Медленный и тяжёлый", file = "greatsword", hold = "heavy", price = 250},
	spear = {title = "Копьё", place = "right", note = "Достаёт дальше всех, но бьёт узко", file = "spear", hold = "spear", price = 100},
	staff = {title = "Посох маны", place = "right", note = "Кристалл светит, пока есть мана", file = "staff_crystal", hold = "staff", gives = {magic = 0.10}, price = 200},
	staff_orb = {title = "Посох с шаром", place = "right", note = "Шар светит, пока есть мана", file = "staff_orb", hold = "staff", glow = Vector3(0.45, 0.75, 0.8), gives = {magic = 0.18}, price = 280},
	wand = {title = "Волшебная палочка", place = "right", note = "Короткая, с кристаллом", file = "wand", hold = "blade", gives = {cost = 0.18}, price = 150},
	# ---- левая рука, пока только для вида
	shield = {title = "Стальной щит", place = "left", note = "Дерево и железо", file = "shield_heater", hold = "shield", price = 60},
	shield_round = {title = "Круглый щит", place = "left", note = "Поменьше и полегче", file = "shield_round", hold = "shield", price = 50},
	shield_blue = {title = "Синий щит", place = "left", note = "С белым полем", file = "shield_blue", hold = "shield", price = 70},
	book = {title = "Книга заклинаний", place = "left", note = "Открыта на нужной странице", file = "book", hold = "book", price = 60},
}

static var worn := _load()            ## место: id вещи. Нет места: там пусто

static func put(id: String) -> void:
	worn[THINGS[id].place] = id
	_save()

## Снять. Облик снять нельзя, только вернуть обычный.
static func take(place: String) -> void:
	if place == "look": worn.look = "guy"
	else: worn.erase(place)
	_save()

## Что вещь даёт в бою, словами. Пусто: только для вида.
static func perk(id: String) -> String:
	var out := PackedStringArray()
	if Balance.WEAPONS.has(id):
		var w := Weapon.of(id)
		out.append("Урон %s, раз в %s с, достаёт на %s м" % [", ".join(w.damage.map(num)), num(w.time, 2), num(w.reach)])
		if w.mana[0] > 0.0: out.append("За попадание даёт маны %s" % ", ".join(w.mana.map(num)))
	if THINGS[id].has("gives"): out.append(Gear.words(THINGS[id].gives))
	return ". ".join(out)

static func num(x: float, digits := 1) -> String:
	var t := String.num(x, digits)
	return t.trim_suffix(".0").replace(".", ",")

static func of(place: String) -> Array: return THINGS.keys().filter(func(id: String) -> bool: return THINGS[id].place == place)
static func model() -> PackedScene: return load(THINGS[worn.look].model)
static func thing(id: String) -> PackedScene: return load("res://assets/models/things/%s.glb" % THINGS[id].file)

static func _save() -> void:
	var c := ConfigFile.new()
	for place: String in worn: c.set_value("worn", place, worn[place])
	c.save(Story.file("wardrobe"))

## Вторая рука пустует: щитов у героя больше нет, снять старый было бы негде.
static func _load() -> Dictionary:
	var out := {look = "guy"}
	var c := ConfigFile.new()
	if c.load(Story.file("wardrobe")) != OK or not c.has_section("worn"): return out
	for place in c.get_section_keys("worn"):
		var id := str(c.get_value("worn", place))
		if THINGS.has(id) and THINGS[id].place == place and place != "left": out[place] = id
	return out
