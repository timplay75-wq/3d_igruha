class_name Menu
extends Control
## Заставка, пауза, управление, звук и страницы подготовки к бою. Сами страницы лежат отдельно (scripts/ui/pages),
## меню открывает их, держит над ними ряд вкладок, а под ними ряд «в бой».

signal closed

## Экраны из своих файлов: подпись, скрипт. Нет файла, нет и кнопки. Скрипт это Page или свой экран во всё окно.
## Такому дают setup(duel), а он сообщает: done или leave, когда пора назад, fight, когда пора в бой.
const SCREENS := {
	map = ["Карта", "res://scripts/ui/pages/map_page.gd"],
	foes = ["Противники", "res://scripts/ui/pages/foes_page.gd"],
	camps = ["Лагеря", "res://scripts/ui/pages/camps_page.gd"],
	magic = ["Магия", "res://scripts/ui/pages/magic_page.gd"],
	practice = ["Тренировка", "res://scripts/ui/pages/practice_page.gd"],
	hero = ["Персонаж", "res://scripts/ui/hero_page.gd"],
	chart = ["Карта", "res://scripts/ui/chart_page.gd"],
	tree = ["Древо навыков", "res://scripts/ui/tree_page.gd"],
	rules = ["Правила магии", "res://scripts/ui/pages/rules_page.gd"],
	place = ["Расстановка", "res://scripts/ui/placement.gd"],
}
const TABS: Array[String] = ["map", "foes", "camps", "magic", "practice"]             ## между ними ходят по вкладкам
const LISTED: Array[String] = ["map", "foes", "camps", "magic", "hero", "tree"]   ## строки заставки и паузы

var duel: Duel
var page := ""                        ## открытая страница
var last := "rules"                   ## куда вести из боя по клавише настроек: где был в прошлый раз
var _home := ""                       ## откуда пришли на страницы подготовки: "title", "pause" или "", то есть прямо из боя
var _before := ""                     ## страница, с которой открыли экран во всё окно
var _shade := ColorRect.new()
var _root: Control                    ## текущая страница
var _wait := {}                       ## какую клавишу сейчас назначаем: action, slot

func setup(d: Duel) -> void:
	duel = d
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = Look.theme()
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	g.colors = PackedColorArray([Color(0.02, 0.03, 0.05, 0.90), Color(0.02, 0.03, 0.05, 0.38), Color(0.02, 0.03, 0.05, 0.22)])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	var tr := TextureRect.new()
	tr.texture = tex
	tr.set_anchors_preset(Control.PRESET_FULL_RECT)
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shade.add_child(tr)
	add_child(_shade)
	visible = false

func is_open() -> bool: return visible
static func has_screen(id: String) -> bool: return SCREENS.has(id) and ResourceLoader.exists(SCREENS[id][1])
func _is_prep(id: String) -> bool: return id in TABS or id == "rules"

func open(id: String) -> void:
	if id in ["title", "pause"]: _home = id
	elif not visible: _home = ""
	# вкладки персонажа листают друг друга, и закрывается сразу всё
	if page != id and not (visible and page in BookTabs.ALL and id in BookTabs.ALL): _before = page if visible else ""
	visible = true
	_wait = {}
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	page = id
	if _is_prep(id): last = id
	if _root: _root.queue_free()
	var own: Control = (load(SCREENS[id][1]) as GDScript).new() if SCREENS.has(id) else null
	var whole := own != null and not own is Page                    # свой экран во всё окно: ни полей, ни тени
	_shade.visible = not whole
	# что читают внимательно, под тем фон темнее, чем на заставке
	_shade.color = Color(0.02, 0.03, 0.05, 0.0 if id == "title" else 0.76 if _is_prep(id) else 0.55)
	if whole: _show_whole(own); return
	_root = MarginContainer.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	var edge := {left = 90, right = 90, top = 24, bottom = 30} if _is_prep(id) else {left = 130, right = 90, top = 60, bottom = 50}
	for m: String in edge: _root.add_theme_constant_override("margin_" + m, edge[m])
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	match id:
		"title": _title()
		"pause": _pause()
		"keys": _keys()
		"options": _options()
		"saves": _saves()
		_: _prep(own as Page)

func close() -> void:
	visible = false
	_wait = {}
	page = ""
	if _root: _root.queue_free()
	_root = null
	closed.emit()

## Назад со страниц подготовки: на заставку, в паузу или сразу в бой, смотря откуда пришли.
func back() -> void:
	Settings.save()
	if _home == "": close()
	else: open(_home)

# ================================================================ страницы подготовки
func _prep(own: Page) -> void:
	var v := Ui.column(0, 14)
	_root.add_child(v)
	var tabs := Ui.line(44)
	tabs.custom_minimum_size.y = 58
	v.add_child(tabs)
	for id in TABS: tabs.add_child(_tab(id))
	tabs.add_child(Ui.rest())
	for id in LISTED: if not id in TABS and has_screen(id): tabs.add_child(_tab(id))
	v.add_child(own)
	own.setup(duel, self)
	var row := Ui.line()
	v.add_child(row)
	var fighting := duel.state != Duel.State.TITLE
	if fighting: row.add_child(Ui.button("Продолжить", close, Vector2(300, 54), true))
	row.add_child(Ui.button("В бой" if not fighting or duel.training or duel.visiting else "Начать бой заново", _fight, Vector2(300, 54), not fighting and page != "practice"))
	if not (fighting and duel.training): row.add_child(Ui.button("Тренировка", _train, Vector2(300, 54), not fighting and page == "practice"))
	else: row.add_child(Ui.button("Сбросить счёт", func() -> void: duel.reset_score()))
	if _home != "": row.add_child(Ui.button("Назад", back))

## Вкладка: крупная надпись, под открытой черта. Правила магии живут внутри «Магии».
func _tab(id: String) -> Button:
	var here := id == page or id == "magic" and page == "rules"
	var b := Ui.button(SCREENS[id][0], open.bind(id), Vector2(0, 58))
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", Look.TITLE)
	b.add_theme_font_size_override("font_size", 42)
	b.add_theme_color_override("font_color", Color.WHITE if here else Color(Look.DIM, 0.85))
	var line := Look.box(Color.TRANSPARENT, Look.FIRE if here else Color.TRANSPARENT, 0, 0, 2)
	line.border_width_bottom = 3
	var over := line.duplicate() as StyleBoxFlat
	if not here: over.border_color = Color(Look.PALE, 0.5)
	b.add_theme_stylebox_override("normal", line)
	for st: String in ["hover", "pressed"]: b.add_theme_stylebox_override(st, over)
	return b

func _show_whole(own: Control) -> void:
	_root = own
	add_child(own)
	own.call("setup", duel)
	var from := _before
	for s: String in ["done", "leave"]: if own.has_signal(s): own.connect(s, func() -> void: _return(from))
	if own.has_signal("turned"): own.connect("turned", open)
	if own.has_signal("fight"): own.connect("fight", _fight)

func _return(to: String) -> void:
	if to == "": back()
	else: open(to)

func _fight() -> void:
	close()
	duel.start()

func _train() -> void:
	close()
	duel.train()

func _visit() -> void:
	close()
	duel.visit()

# ================================================================ заставка и пауза
func _village() -> Button: return Ui.entry("Деревня", "лавка, жители, манекены", _visit)

## Обычная игра: ничего, кроме «Играть» и настроек.
func _story(title: String, size_: int, rows: Array) -> void:
	var v := Ui.column(460, 14)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_root.add_child(v)
	v.add_child(Look.label(title, size_, Look.TITLE))
	v.add_child(Ui.gap(26))
	for i in rows.size(): v.add_child(Ui.button(rows[i][0], rows[i][1], Vector2(460, 66), i == 0))

func _quit_to_title() -> void:
	close()
	duel.leave()

func _play() -> void:
	close()
	duel.play()

func _load(q: Dictionary) -> void:
	close()
	duel.resume(q)

func _keep() -> void:
	close()
	duel.quicksave()

## Список сохранений, новые сверху.
func _saves() -> void:
	var v := Ui.column(760, 12)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_root.add_child(v)
	v.add_child(Look.label("Загрузить", 72, Look.TITLE))
	v.add_child(Ui.gap(10))
	var all := Save.list()
	if all.is_empty(): v.add_child(Look.label("Сохранений пока нет", 28, null, Look.DIM))
	for q in all: v.add_child(Ui.entry(q.place, "%s, уровень %d, %s" % ["твоё" if q.slot == Save.QUICK else "авто", q.level, _ago(q.time)], _load.bind(q)))
	v.add_child(Ui.gap(10))
	v.add_child(Ui.button("Назад", back, Vector2(420, 58)))

## Когда сохранено, по часам игрока.
static func _ago(t: float) -> String:
	var shift := int(Time.get_time_zone_from_system().bias) * 60
	var d := Time.get_datetime_dict_from_unix_time(int(t) + shift)
	var now := Time.get_datetime_dict_from_system()
	var clock := "%02d:%02d" % [d.hour, d.minute]
	return "сегодня в " + clock if d.day == now.day and d.month == now.month and d.year == now.year else "%02d.%02d в %s" % [d.day, d.month, clock]

func _title() -> void:
	if Story.on:
		var old := Save.list()
		var first: Array = [["Играть", _play]] if old.is_empty() else [["Продолжить", _load.bind(old[0])], ["Новая игра", _play], ["Загрузить", open.bind("saves")]]
		_story("Дуэль магов", 104, first + [["Управление", open.bind("keys")], ["Звук и экран", open.bind("options")], ["Выйти", Settings.leave]])
		_version()
		return
	var v := _left()
	v.add_child(Look.label("Дуэль магов", 104, Look.TITLE))
	v.add_child(Look.label("Прототип боя", 28, null, Look.DIM))
	v.add_child(Ui.gap(22))
	v.add_child(_pair(["В бой", _fight], ["Тренировка", _train]))
	v.add_child(_village())
	_list(v)
	_version()

func _version() -> void:
	var ver := Look.label("версия %s" % ProjectSettings.get_setting("application/config/version"), 20, null, Look.DIM)
	ver.size_flags_horizontal = Control.SIZE_SHRINK_END
	ver.size_flags_vertical = Control.SIZE_SHRINK_END
	_root.add_child(ver)

func _pause() -> void:
	if Story.on:
		_story("Пауза", 88, [["Продолжить", close], ["Сохранить", _keep], ["Загрузить", open.bind("saves")], ["Управление", open.bind("keys")], ["Звук и экран", open.bind("options")], ["На главный экран", _quit_to_title]])
		return
	var v := _left()
	v.add_child(Look.label("Пауза", 88, Look.TITLE))
	v.add_child(Ui.gap(14))
	var on := Ui.button("Продолжить", close, Vector2(620, 66), true)
	v.add_child(on)
	if duel.training: v.add_child(_pair(["В бой", _fight], ["Сбросить счёт", func() -> void: duel.reset_score(); close()], false))
	else: v.add_child(_pair(["В бой" if duel.visiting else "Начать бой заново", _fight], ["Тренировка", _train], false))
	if not duel.visiting: v.add_child(_village())
	_list(v)
	if not duel.training and not duel.visiting: v.add_child(Ui.note("Карта и противники сменятся со следующего боя, магия сразу."))

## Левая колонка заставки и паузы. Справа всегда видно, на какой клавише что.
func _left() -> VBoxContainer:
	var h := Ui.line()
	_root.add_child(h)
	var v := Ui.column(620, 10)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(v)
	h.add_child(Ui.rest())
	h.add_child(_key_list())
	return v

func _pair(a: Array, b: Array, first := true) -> Control:
	var h := Ui.line(12)
	h.add_child(Ui.button(a[0], a[1], Vector2(304, 66), first))
	h.add_child(Ui.button(b[0], b[1], Vector2(304, 66)))
	return h

## Что можно настроить перед боем и что там выбрано, под этим остальное.
func _list(v: Control) -> void:
	v.add_child(Ui.gap(8))
	var now := {map = Maps.about(Settings.map).title, foes = Roster.words(), camps = "размер и сложность", magic = "набор «%s»" % Kit.title().to_lower()}
	for id in LISTED: if has_screen(id): v.add_child(Ui.entry(SCREENS[id][0], now.get(id, ""), open.bind(id)))
	v.add_child(Ui.gap(8))
	var low := Ui.line(12)
	v.add_child(low)
	for q: Array in [["Управление", open.bind("keys")], ["Звук и экран", open.bind("options")], ["Выйти из игры", Settings.leave]]:
		var b := Ui.button(q[0], q[1], Vector2(198, 52))
		b.add_theme_font_size_override("font_size", 24)
		low.add_child(b)

func _key_list() -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Look.box(Look.PANEL, Look.LINE, 1, 8, 26))
	p.size_flags_horizontal = Control.SIZE_SHRINK_END
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 22)
	g.add_theme_constant_override("v_separation", 13)
	p.add_child(g)
	var walk := " ".join([Settings.hint("up"), Settings.hint("left"), Settings.hint("down"), Settings.hint("right")])
	var rows := [
		[walk, "Идти", "целишься мышью"],
		[Settings.hint("punch"), "Удар", "три подряд кулаком или оружием, сбивают заклинание"],
		[Settings.hint("dash"), "Рывок", "два подряд, маны не стоит" if ReadyTree.dash() != ReadyTree.Way.SAME else "сквозь урон, %d маны" % Balance.MANA_DASH_COST],
		[Settings.hint("potion"), "Зелье", "пьётся секунду, могут сбить"],
		["Колесо", "Камера", "ближе и дальше"],
		[Settings.hint("rules"), "Настройки боя", "меняются прямо посреди боя"],
	]
	for i in Kit.slots.size():
		var s: Array = Kit.SKILLS[Kit.slots[i]]
		rows.insert(3 + i, [Settings.hint(Kit.KEYS[i]), s[Kit.TITLE], s[Kit.NOTE]])
	for r: Array in rows:
		var k := Ui.cap(r[0], 24, 86)
		g.add_child(k)
		g.add_child(Look.label(r[1], 26, Look.BOLD))
		g.add_child(Look.label(r[2], 23, null, Look.DIM))
	return p

# ================================================================ управление, звук и экран
func _keys() -> void:
	var v := Ui.column(900, 10)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	_root.add_child(v)
	v.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	v.add_child(Look.label("Управление", 72, Look.TITLE))
	v.add_child(Look.label("Нажми на клавишу в списке, потом на новую. Правая кнопка мыши по клавише убирает её.", 24, null, Look.DIM))
	v.add_child(Ui.gap(6))
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 14)
	g.add_theme_constant_override("v_separation", 5)
	v.add_child(g)
	for a: String in Settings.ACTIONS:
		if _later(a) if Story.on else a == "quicksave": continue
		var l := Look.label(Settings.ACTIONS[a][0], 26, Look.BOLD)
		l.custom_minimum_size.x = 380
		g.add_child(l)
		if a in Kit.KEYS and Kit.slots[Kit.KEYS.find(a)] != "": l.text += ": " + Kit.name_of(Kit.slots[Kit.KEYS.find(a)]).to_lower()
		var c := Settings.codes(a)
		for i in 2:
			var b := Button.new()
			b.custom_minimum_size = Vector2(230, 40)
			b.add_theme_font_size_override("font_size", 24)
			for st: String in ["normal", "hover", "pressed", "focus"]:
				var sb := theme.get_stylebox(st, "Button").duplicate() as StyleBoxFlat
				sb.set_content_margin_all(5)
				b.add_theme_stylebox_override(st, sb)
			b.text = Settings.key_name(c[i]) if c[i] != null else "·"
			b.focus_mode = Control.FOCUS_NONE
			b.gui_input.connect(func(e: InputEvent) -> void:
				if e is InputEventMouseButton and e.pressed and _wait.is_empty():
					if e.button_index == MOUSE_BUTTON_LEFT:
						_wait = {action = a, slot = i}
						b.text = "нажми клавишу"
						Sfx.ui("click")
						get_viewport().set_input_as_handled()
					elif e.button_index == MOUSE_BUTTON_RIGHT:
						Settings.bind_key(a, i, null)
						open.call_deferred("keys"))
			g.add_child(b)
	v.add_child(Ui.gap(6))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	h.add_child(Ui.button("Назад", back))
	h.add_child(Ui.button("Вернуть как было", func() -> void: Settings.reset_keys(); open("keys")))
	v.add_child(h)

## Клавиша того, чего в обычной игре ещё нет. Откроется, вернётся в список.
func _later(a: String) -> bool: return a in ["rules"] or a == "mana_dash" and not ReadyTree.has("mana_dash") or a == "potion" and duel.hero.potions_max == 0 or a in Kit.KEYS and Kit.slots[Kit.KEYS.find(a)] == ""

func _options() -> void:
	var v := Ui.column(760, 16)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_root.add_child(v)
	v.add_child(Look.label("Звук и экран", 72, Look.TITLE))
	v.add_child(Ui.gap(10))
	for q: Array in [["master", "Общая громкость"], ["sfx", "Звуки боя"], ["music", "Музыка"]]:
		v.add_child(_slider(q[1], Settings.volume[q[0]], func(x: float) -> void: Settings.volume[q[0]] = x; Settings.apply()))
	v.add_child(_slider("Тряска камеры", Settings.shake, func(x: float) -> void: Settings.shake = x))
	var b := Ui.button("", func() -> void: pass, Vector2(420, 58))
	var show := func() -> void: b.text = "Экран: %s" % ("на весь экран" if Settings.fullscreen else "в окне")
	b.pressed.connect(func() -> void: Settings.fullscreen = not Settings.fullscreen; Settings.apply(); show.call())
	show.call()
	v.add_child(b)
	v.add_child(Ui.gap(10))
	v.add_child(Ui.button("Назад", back, Vector2(420, 58)))

func _slider(text: String, value: float, on: Callable) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	var l := Look.label(text, 27, Look.BOLD)
	l.custom_minimum_size.x = 260
	h.add_child(l)
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.05
	s.value = value
	s.custom_minimum_size = Vector2(330, 34)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(s)
	var n := Look.label("%d%%" % roundi(value * 100), 25, null, Look.DIM)
	n.custom_minimum_size.x = 70
	h.add_child(n)
	s.value_changed.connect(func(x: float) -> void: n.text = "%d%%" % roundi(x * 100); on.call(x))
	s.drag_ended.connect(func(_c: bool) -> void: Settings.save(); Sfx.ui("click"))
	return h

# ================================================================ ввод
func _input(e: InputEvent) -> void:
	if not visible: return
	if not _wait.is_empty():
		if not (e is InputEventKey or e is InputEventMouseButton) or not e.is_pressed() or e.is_echo(): return
		get_viewport().set_input_as_handled()
		if not (e is InputEventKey and (e as InputEventKey).keycode == KEY_ESCAPE):
			var c: Variant = Settings.code_of(e)
			if c != null: Settings.bind_key(_wait.action, _wait.slot, c)
		_wait = {}
		open.call_deferred("keys")
		return
	var esc: bool = e is InputEventKey and e.pressed and not e.echo and (e as InputEventKey).keycode == KEY_ESCAPE
	if not _root is MarginContainer: return                         # экран во всё окно сам знает, когда ему закрыться
	if esc and page == "pause": get_viewport().set_input_as_handled(); close()
	elif esc and page != "title" or _is_prep(page) and e.is_action_pressed("rules"): get_viewport().set_input_as_handled(); back()
