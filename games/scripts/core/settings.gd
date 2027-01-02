extends Node
## Автозагрузка Settings. Клавиши, громкость, экран, выбранные правила боя. Хранится в user://.
## Клавиши запоминаем по месту на клавиатуре (physical), поэтому русская раскладка не мешает.

signal changed

const PATH := "user://settings.cfg"
const RULES_PATH := "user://rules.cfg"
const KIT_PATH := "user://kit.cfg"
const ROSTER_PATH := "user://roster.cfg"

## Пять мест под скиллы названы по скиллам, которые стояли там сначала; что стоит сейчас, знает Kit.
## имя действия: [название, клавиша 1, клавиша 2]. Мышь: "m1" левая, "m2" правая, "m3" колесо, "m4"/"m5" боковые.
const ACTIONS := {
	up = ["Идти вверх", KEY_W, KEY_UP],
	down = ["Идти вниз", KEY_S, KEY_DOWN],
	left = ["Идти влево", KEY_A, KEY_LEFT],
	right = ["Идти вправо", KEY_D, KEY_RIGHT],
	punch = ["Удар", "m1", null],
	dash = ["Рывок", KEY_SPACE, "m2"],
	mana_dash = ["Мана-рывок", KEY_SHIFT, null],
	bolt = ["Скилл 1", KEY_E, null],
	fireball = ["Скилл 2", KEY_R, null],
	flame = ["Скилл 3", KEY_F, null],
	pillar = ["Скилл 4", KEY_Z, null],
	shield = ["Скилл 5", KEY_X, KEY_C],
	potion = ["Зелье", KEY_Q, null],
	use = ["Поговорить", KEY_G, null],
	rules = ["Настройки боя", KEY_TAB, null],
	tree = ["Древо навыков", KEY_K, null],
	hero = ["Персонаж", KEY_N, KEY_I],
	chart = ["Карта", KEY_M, null],
	quicksave = ["Сохранить игру", KEY_F5, null],
}

var volume := {master = 0.8, sfx = 0.9, music = 0.35}
var shake := 0.5
var fullscreen := true
var map := "arena"                    ## на какой карте следующий бой
var posts := 0                        ## расстановка стражи, если карта предлагает несколько
var grow := true                      ## после победы враги становятся сильнее
var seen_intro := false
# коротко о врагах на этой карте: сила первого мага (0 без мага), его стихия, сколько рыцарей с мечом. Весь список в Roster
var level: int:
	get: return Roster.level()
	set(v): Roster.set_level(v)
var school: int:
	get: return Roster.school()
	set(v): Roster.set_school(v)
var knights: int:
	get: return Roster.count("sword")
	set(v): Roster.set_count("sword", v)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a: String in ACTIONS:
		if not InputMap.has_action(a): InputMap.add_action(a, 0.3)
	reset_keys(false)
	_load()
	if not Story.on:                                                 # выбранное в мастерской обычной игры не касается
		_load_rules()
		_load_kit()
		_load_roster()
	apply()

# ------------------------------------------------------------ выход
## Выйти из игры.
func leave() -> void:
	settle()
	get_tree().quit()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST: settle()

## Движок зависает навсегда, если закрыть его, пока он собирает шейдеры (первый запуск, только что сменили карту): его потоки
## засыпают, не дождавшись друг друга. Поэтому картинку останавливаем, чтобы не просила новых, а начатые даём дособрать.
func settle() -> void:
	RenderingServer.render_loop_enabled = false
	WorkerThreadPool.wait_for_task_completion(WorkerThreadPool.add_task(func() -> void: pass))

# ------------------------------------------------------------ клавиши
static func event_of(v: Variant) -> InputEvent:
	if v == null: return null
	if v is String:
		var m := InputEventMouseButton.new()
		m.button_index = {m1 = MOUSE_BUTTON_LEFT, m2 = MOUSE_BUTTON_RIGHT, m3 = MOUSE_BUTTON_MIDDLE, m4 = MOUSE_BUTTON_XBUTTON1, m5 = MOUSE_BUTTON_XBUTTON2}[v]
		return m
	var k := InputEventKey.new()
	k.physical_keycode = v
	return k

static func code_of(e: InputEvent) -> Variant:
	if e is InputEventMouseButton:
		var b := (e as InputEventMouseButton).button_index
		return {MOUSE_BUTTON_LEFT: "m1", MOUSE_BUTTON_RIGHT: "m2", MOUSE_BUTTON_MIDDLE: "m3", MOUSE_BUTTON_XBUTTON1: "m4", MOUSE_BUTTON_XBUTTON2: "m5"}.get(b)
	if e is InputEventKey:
		var k := e as InputEventKey
		return k.physical_keycode if k.physical_keycode != 0 else k.keycode
	return null

func codes(action: String) -> Array:
	var out := [null, null]
	var i := 0
	for e in InputMap.action_get_events(action):
		if i < 2: out[i] = code_of(e)
		i += 1
	return out

func set_codes(action: String, c: Array) -> void:
	InputMap.action_erase_events(action)
	for v: Variant in c:
		var e := event_of(v)
		if e: InputMap.action_add_event(action, e)

## Назначить клавишу. Если она была занята другим действием, там она освобождается.
func bind_key(action: String, slot: int, v: Variant) -> void:
	for a: String in ACTIONS:
		var c := codes(a)
		var touched := false
		for i in 2:
			if c[i] != null and typeof(c[i]) == typeof(v) and c[i] == v: c[i] = null; touched = true
		if touched: set_codes(a, c)
	var mine := codes(action)
	mine[slot] = v
	set_codes(action, mine)
	save()
	changed.emit()

func reset_keys(store := true) -> void:
	for a: String in ACTIONS: set_codes(a, [ACTIONS[a][1], ACTIONS[a][2]])
	if store: save(); changed.emit()

static func key_name(v: Variant) -> String:
	if v == null: return ""
	if v is String: return {m1 = "ЛКМ", m2 = "ПКМ", m3 = "СКМ", m4 = "Мышь 4", m5 = "Мышь 5"}[v]
	var names := {KEY_SPACE: "Пробел", KEY_SHIFT: "Shift", KEY_CTRL: "Ctrl", KEY_ALT: "Alt", KEY_TAB: "Tab", KEY_CAPSLOCK: "Caps", KEY_ENTER: "Enter", KEY_BACKSPACE: "Backspace", KEY_UP: "↑", KEY_DOWN: "↓", KEY_LEFT: "←", KEY_RIGHT: "→"}
	return names.get(v, OS.get_keycode_string(v))

## Первая назначенная клавиша: для подписи в бою.
func hint(action: String) -> String:
	for v: Variant in codes(action):
		if v != null: return key_name(v)
	return "нет"

# ------------------------------------------------------------ сохранить, загрузить, применить
func apply() -> void:
	for b: String in volume:
		var i := AudioServer.get_bus_index({master = "Master", sfx = "Sfx", music = "Music"}[b])
		if i >= 0:
			AudioServer.set_bus_volume_db(i, linear_to_db(maxf(0.0001, volume[b])))
			AudioServer.set_bus_mute(i, volume[b] < 0.01)
	var clear := AudioServer.get_bus_index("Clear")                  # громкость у неё общая со звуками
	if clear >= 0: AudioServer.set_bus_volume_db(clear, linear_to_db(maxf(0.0001, volume.sfx)))
	if DisplayServer.get_name() != "headless" and not OS.has_feature("editor") and not OS.get_cmdline_user_args().has("window"):
		var want := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_MAXIMIZED
		if DisplayServer.window_get_mode() != want: DisplayServer.window_set_mode(want)

func save() -> void:
	var c := ConfigFile.new()
	if Story.on: c.load(PATH)                                        # чужое в общем файле остаётся как было
	for a: String in ACTIONS: c.set_value("keys", a, codes(a))
	for b: String in volume: c.set_value("sound", b, volume[b])
	c.set_value("game", "shake", shake)
	c.set_value("game", "fullscreen", fullscreen)
	if not Story.on: c.set_value("game", "level", level)
	c.set_value("game", "seen_intro", seen_intro)
	c.save(PATH)

func _load() -> void:
	var c := ConfigFile.new()
	if c.load(PATH) != OK: return
	for a: String in ACTIONS:
		if not c.has_section_key("keys", a):                         # действие появилось в новой версии
			if ACTIONS[a][1] in _taken_keys(c): set_codes(a, [null, null])
			continue
		var v: Variant = c.get_value("keys", a)
		if a == "hero" and v == [KEY_I, null] and not KEY_N in _taken_keys(c): v = [KEY_N, KEY_I]     # так было до меню на N
		if v is Array and (v as Array).size() == 2: set_codes(a, v)
	for b: String in volume: volume[b] = clampf(float(c.get_value("sound", b, volume[b])), 0.0, 1.0)
	shake = clampf(float(c.get_value("game", "shake", shake)), 0.0, 1.0)
	fullscreen = bool(c.get_value("game", "fullscreen", fullscreen))
	level = clampi(int(c.get_value("game", "level", 1)), 0, 3)
	seen_intro = bool(c.get_value("game", "seen_intro", seen_intro))

## Клавиши, которые человек уже раздал сам: новое действие их не отбирает.
static func _taken_keys(c: ConfigFile) -> Array:
	var out := []
	for a in c.get_section_keys("keys") if c.has_section("keys") else PackedStringArray():
		if c.get_value("keys", a) is Array: out.append_array(c.get_value("keys", a))
	return out

# ------------------------------------------------------------ правила боя
## Отдельный файл: прежняя версия игры, сохраняя свои настройки, о правилах не знает и стёрла бы их.
func _load_rules() -> void:
	var c := ConfigFile.new()
	if c.load(RULES_PATH) != OK: return
	# «Новые» стали другими с прошлого запуска: включаем их, а собранное руками ждёт в «Мои»
	var fresh := int(c.get_value("about", "edition", 0)) == Rules.EDITION
	for kind: String in ["mine", "now"]:
		if not c.has_section(kind): continue
		var got := {}
		for id in c.get_section_keys(kind): got[id] = c.get_value(kind, id)
		if kind == "mine": Rules.mine = got
		elif fresh: Rules.load_set(got)
	if not fresh: save_rules()                                       # и в файле рядом с игрой тоже

func save_rules() -> void:
	if Story.on: return
	var c := ConfigFile.new()
	c.set_value("about", "edition", Rules.EDITION)
	for id: String in Rules.chosen: c.set_value("now", id, Rules.chosen[id])
	for id: String in Rules.mine: c.set_value("mine", id, Rules.mine[id])
	c.save(RULES_PATH)
	note("Мои правила.txt", "Набор: %s\nКод: %s\n\n%s" % [{old = "как было", new = "новые", mine = "свой"}[Rules.current()], Rules.code(), Rules.text()])

# ------------------------------------------------------------ набор скиллов
## Тоже отдельным файлом и по той же причине.
func save_kit() -> void:
	if Story.on: return
	var c := ConfigFile.new()
	c.set_value("kit", "slots", Kit.slots)
	c.set_value("foe", "school", school)
	c.set_value("foe", "mage", level > 0)
	c.set_value("foe", "knights", knights)
	c.save(KIT_PATH)

func _load_kit() -> void:
	var c := ConfigFile.new()
	var got := c.load(KIT_PATH) == OK
	# первый запуск версии с рыцарями начинается с одного рыцаря
	knights = clampi(int(c.get_value("foe", "knights", 1)), 0, 4)
	if not bool(c.get_value("foe", "mage", false)): level = 0
	if not got: return
	Kit.load_from(c.get_value("kit", "slots", []))
	school = int(c.get_value("foe", "school", school))

# ------------------------------------------------------------ карта и враги
## Полный список врагов и карта. В kit.cfg остаётся короткая запись о них: её понимают прежние версии, а эта берёт её в первый запуск.
func save_roster() -> void:
	if Story.on: return
	var c := ConfigFile.new()
	c.set_value("game", "map", map)
	c.set_value("game", "posts", posts)
	c.set_value("game", "grow", grow)
	c.set_value("camp", "now", Camps.now)
	c.set_value("camp", "look", Camps.look)
	for id: String in Roster.all: c.set_value("foes", id, Array(Roster.all[id]))
	c.save(ROSTER_PATH)

func _load_roster() -> void:
	var c := ConfigFile.new()
	if c.load(ROSTER_PATH) != OK: return
	var was: String = str(c.get_value("game", "map", map))
	map = was if Maps.has(was) else "arena"
	posts = maxi(0, int(c.get_value("game", "posts", posts)))
	grow = bool(c.get_value("game", "grow", grow))
	Camps.look = int(c.get_value("camp", "look", 0))
	var camp: Variant = c.get_value("camp", "now", {})
	if camp is Dictionary and Camps.SIZES.has(camp.get("size", "")) and Maps.CAMPS.has(camp.get("map", "")) and camp.get("kinds") is Dictionary:
		Camps.now = camp
		Camps.size = camp.size
		Camps.step = clampi(int(camp.get("step", 1)), 0, Camps.STEPS.size() - 1)
	if not c.has_section("foes"): return
	Roster.all.clear()
	for id in c.get_section_keys("foes"): Roster.all[id] = Roster.clean(c.get_value("foes", id))

# ------------------------------------------------------------ файлы рядом с игрой
## Набор правил и итоги боёв лежат обычным текстом в папке игры, чтобы по ним можно было настраивать баланс.
func note(file: String, text: String, add := false) -> void:
	if not OS.has_feature("template"): return
	var path := OS.get_executable_path().get_base_dir().get_base_dir().path_join(file)
	var f := FileAccess.open(path, FileAccess.READ_WRITE if add and FileAccess.file_exists(path) else FileAccess.WRITE)
	if f == null: return
	if f.get_length() == 0: f.store_buffer([0xEF, 0xBB, 0xBF])       # метка UTF-8: Блокнот покажет русские буквы
	f.seek_end()
	f.store_string(text.replace("\n", "\r\n") + "\r\n")
