class_name Wardrobe
## Гардероб героя: какие есть вещи и что сейчас надето. Пока только для вида, на бой не влияет.
## Надевает картинка героя: MageVisual.wear(). Новая вещь: строка в THINGS, а если нужна своя модель, файл в assets/models/things.
##
## mesh: кусок модели героя, его только показать. file: отдельная модель в руку, hold: как её держат.
## tint: во сколько раз ярче красный, зелёный и синий. glow: то же для того, что светится. size: размер. grip: на сколько ниже по древку рука.
## cloth: плащ из ткани, цвета снаружи, изнутри и у каймы.

const PATH := "user://wardrobe.cfg"
const PLACES := {look = "Облик", head = "Голова", shoulders = "Плечи", body = "Тело", back = "Спина", wrists = "Запястья", right = "Правая рука", left = "Левая рука"}
const THINGS := {
	guy = {title = "Парень", place = "look", note = "Всё надевается отдельно", model = "res://assets/models/hero.glb"},
	elder = {title = "Седой маг", place = "look", note = "Прежний герой, доспехи свои", model = "res://assets/models/mage_hero.glb"},
	helmet = {title = "Стальной шлем", place = "head", note = "Закрывает щёки и затылок", mesh = "Helmet"},
	helmet_gold = {title = "Золочёный шлем", place = "head", note = "Тот же, но праздничный", mesh = "Helmet", tint = Vector3(1.9, 1.25, 0.45)},
	hat = {title = "Соломенная шляпа", place = "head", note = "Как у магов ветра", mesh = "Hat"},
	pauldrons = {title = "Стальные наплечники", place = "shoulders", note = "По две пластины на плечо", mesh = "Pauldrons"},
	pauldrons_gold = {title = "Золочёные наплечники", place = "shoulders", note = "Пара к золочёному шлему", mesh = "Pauldrons", tint = Vector3(1.9, 1.25, 0.45)},
	plate = {title = "Стальная кираса", place = "body", note = "Поверх рубахи", mesh = "Breastplate"},
	plate_black = {title = "Чёрная кираса", place = "body", note = "Воронёная сталь", mesh = "Breastplate", tint = Vector3(0.26, 0.28, 0.34)},
	plate_gold = {title = "Золочёная кираса", place = "body", note = "Для парада", mesh = "Breastplate", tint = Vector3(1.9, 1.25, 0.45)},
	cape = {title = "Синий плащ", place = "back", note = "Летит за движением", mesh = "Mantle", cloth = [Color(0.17, 0.30, 0.50), Color(0.09, 0.14, 0.24), Color(0.18, 0.7, 1.0)]},
	cape_red = {title = "Красный плащ", place = "back", note = "С огненной каймой", mesh = "Mantle", cloth = [Color(0.44, 0.12, 0.12), Color(0.20, 0.07, 0.08), Color(1.0, 0.42, 0.10)]},
	cape_black = {title = "Чёрный плащ", place = "back", note = "Кайма горит фиолетовым", mesh = "Mantle", cloth = [Color(0.12, 0.12, 0.15), Color(0.07, 0.06, 0.09), Color(0.62, 0.30, 1.0)]},
	bracers = {title = "Кожаные наручи", place = "wrists", note = "На ремнях, до локтя", mesh = "Bracers"},
	rings = {title = "Медные браслеты", place = "wrists", note = "По два на руку", mesh = "Rings"},
	mana_rings = {title = "Браслеты маны", place = "wrists", note = "Тускнеют, когда кончается мана", mesh = "ManaRings", glow = Vector3(0.05, 0.60, 1.5)},
	sword = {title = "Меч", place = "right", note = "Обычный, одной рукой", file = "sword", hold = "blade"},
	falchion = {title = "Фальшион", place = "right", note = "Кривой и широкий", file = "falchion", hold = "blade"},
	sword_golden = {title = "Королевский меч", place = "right", note = "Золотой клинок, видно издалека", file = "sword_golden", hold = "blade"},
	greatsword = {title = "Двуручный меч", place = "right", note = "Лежит на плече", file = "greatsword", hold = "heavy"},
	staff = {title = "Посох с кристаллом", place = "right", note = "Кристалл светит, пока есть мана", file = "staff_crystal", hold = "staff", grip = 0.26},
	staff_orb = {title = "Посох с шаром", place = "right", note = "Шар светит, пока есть мана", file = "staff_orb", hold = "staff", grip = 0.26, size = 0.94, glow = Vector3(0.45, 0.75, 0.8)},
	wand = {title = "Жезл", place = "right", note = "Короткий, с кристаллом", file = "wand", hold = "blade", size = 1.25},
	shield = {title = "Стальной щит", place = "left", note = "Дерево и железо", file = "shield_heater", hold = "shield", size = 0.86},
	shield_round = {title = "Круглый щит", place = "left", note = "Поменьше и полегче", file = "shield_round", hold = "shield", size = 0.86},
	shield_blue = {title = "Синий щит", place = "left", note = "С белым полем", file = "shield_blue", hold = "shield", size = 0.82},
	book = {title = "Книга заклинаний", place = "left", note = "Открыта на нужной странице", file = "book", hold = "book"},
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

static func of(place: String) -> Array: return THINGS.keys().filter(func(id: String) -> bool: return THINGS[id].place == place)
static func model() -> PackedScene: return load(THINGS[worn.look].model)
static func thing(id: String) -> PackedScene: return load("res://assets/models/things/%s.glb" % THINGS[id].file)

static func _save() -> void:
	var c := ConfigFile.new()
	for place: String in worn: c.set_value("worn", place, worn[place])
	c.save(PATH)

static func _load() -> Dictionary:
	var out := {look = "guy", wrists = "mana_rings"}
	var c := ConfigFile.new()
	if c.load(PATH) != OK or not c.has_section("worn"): return out
	out = {look = "guy"}
	for place in c.get_section_keys("worn"):
		var id := str(c.get_value("worn", place))
		if THINGS.has(id) and THINGS[id].place == place: out[place] = id
	return out
