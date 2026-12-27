class_name Menu
extends Control
## Заставка, пауза, правила боя с тренировкой, управление, настройки. Страницы собираются кодом.

signal closed

## Большие отдельные страницы: подпись кнопки и файл. У каждой есть setup(duel) и сигнал done.
const SCREENS := {
	hero = ["Персонаж", "res://scripts/ui/hero_page.gd"],
	tree = ["Древо навыков", "res://scripts/ui/tree_page.gd"],
}

var duel: Duel
var _shade := ColorRect.new()
var _page := ""
var _root: Control                    ## текущая страница
var _wait := {}                       ## какую клавишу сейчас назначаем: action, slot, button
var _straight := false                ## правила открыты прямо из боя: закрываются тоже сразу в бой
var _slot := 0                        ## на какую клавишу сейчас ставим скилл
var _cards := {}                      ## id скилла: его карточка на странице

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
	_shade.color = Color(0, 0, 0, 0)
	_shade.add_child(tr)
	add_child(_shade)
	visible = false

func is_open() -> bool: return visible

func open(page: String) -> void:
	if (page == "rules" or SCREENS.has(page)) and _page != page: _straight = not visible
	visible = true
	_wait = {}
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_page = page
	# список клавиш читают внимательно, под ним фон темнее, чем на заставке
	_shade.modulate.a = 1.0
	_shade.color = Color(0.02, 0.03, 0.05, {title = 0.0, rules = 0.72, kit = 0.72, wind = 0.72, knights = 0.72}.get(page, 0.55))
	if _root: _root.queue_free()
	_cards.clear()
	if SCREENS.has(page):
		_root = (load(SCREENS[page][1]) as GDScript).new()
		_root.call("setup", duel)
		_root.connect("done", _leave_straight)
		add_child(_root)
		return
	_root = MarginContainer.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	var edge := {left = 90, right = 90, top = 36, bottom = 36} if page in ["rules", "kit", "wind", "knights"] else {left = 130, right = 90, top = 90, bottom = 60}
	for m: String in edge: _root.add_theme_constant_override("margin_" + m, edge[m])
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	match page:
		"title": _title()
		"pause": _pause()
		"keys": _keys()
		"options": _options()
		"rules": _rules()
		"kit": _kit()
		"wind": _special("Правила ветра", Rules.WIND, "Действуют сразу и на тебя, и на мага. Самый левый вариант предлагаю я.")
		"knights": _special("Правила рыцарей", Rules.KNIGHTS, "Действуют сразу. Самый левый вариант предлагаю я.")

func close() -> void:
	visible = false
	_wait = {}
	_page = ""
	if _root: _root.queue_free(); _root = null
	closed.emit()

func back() -> void:
	open("title" if duel.state == Duel.State.TITLE else "pause")

# ================================================================ кирпичики
func _column(width := 460, gap := 14) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = width
	v.add_theme_constant_override("separation", gap)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return v

func _button(text: String, on: Callable, first := false) -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(420, 58)
	b.pressed.connect(func() -> void:
		Sfx.ui("click")
		on.call())
	b.mouse_entered.connect(func() -> void: Sfx.ui("hover"))
	if first: b.ready.connect(b.grab_focus)
	return b

func _gap(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = h
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

## Строка с вариантами, все видны сразу. mark: какой вариант предлагаю, он подчёркнут.
func _choice(title: String, names: Array, now: int, on: Callable, mark := -1, wide := 286) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if wide > 0:
		var l := Look.label(title, 23, null, Look.PALE)
		l.custom_minimum_size.x = wide
		h.add_child(l)
	for i in names.size():
		var b := Button.new()
		b.text = names[i]
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.size_flags_stretch_ratio = 1.0
		b.custom_minimum_size = Vector2(60, 40)
		b.clip_text = true
		b.add_theme_font_size_override("font_size", 21 if wide > 0 else 20)
		var on_now := i == now
		var c := Look.MANA if i == 0 or mark < 0 else Look.FIRE
		var box := Look.box(Color(c, 0.30) if on_now else Color(0.10, 0.13, 0.19, 0.85), c if on_now else Look.LINE, 2 if on_now else 1, 5, 4)
		if i == mark and not on_now: box.border_width_bottom = 3; box.border_color = Color(Look.FIRE, 0.6)
		b.add_theme_stylebox_override("normal", box)
		b.add_theme_stylebox_override("hover", box if on_now else Look.box(Color(0.15, 0.22, 0.33, 0.95), Look.PALE, 1, 5, 4))
		b.add_theme_stylebox_override("pressed", box)
		b.add_theme_color_override("font_color", Color.WHITE if on_now else Look.DIM)
		b.pressed.connect(func() -> void:
			Sfx.ui("click")
			on.call(i)
			open(_page))
		h.add_child(b)
	return h

func _head(text: String) -> Label:
	var l := Look.label(text, 25, Look.BOLD, Look.FIRE)
	l.add_theme_constant_override("line_spacing", 0)
	return l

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
		[Settings.hint("punch"), "Кулаки", "три быстрых удара, сбивают заклинание"],
		[Settings.hint("dash"), "Рывок", "два подряд, маны не стоит"],
		[Settings.hint("potion"), "Зелье", "пьётся секунду, могут сбить"],
		["Колесо", "Камера", "ближе и дальше"],
		[Settings.hint("rules"), "Правила", "меняются прямо во время боя"],
	]
	for i in Kit.slots.size():
		var s: Array = Kit.SKILLS[Kit.slots[i]]
		rows.insert(3 + i, [Settings.hint(Kit.KEYS[i]), s[Kit.TITLE], s[Kit.NOTE]])
	for r: Array in rows:
		var k := Look.label(r[0], 24, Look.BOLD, Look.PALE)
		k.add_theme_stylebox_override("normal", Look.box(Color(0.13, 0.17, 0.24), Color(0.45, 0.56, 0.70, 0.8), 1, 5, 6))
		k.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		k.custom_minimum_size.x = 86
		g.add_child(k)
		g.add_child(Look.label(r[1], 26, Look.BOLD))
		g.add_child(Look.label(r[2], 23, null, Look.DIM))
	return p

## Кто выйдет против тебя: маг, рыцари или те и другие. wide: место под подпись.
func _foe_picker(wide := 96) -> Control:
	var v := _column(0, 6)
	var mage := _choice("Маг", ["нет", "ученик", "боевой", "архимаг"], duel.pick, func(i: int) -> void: _against(i, duel.pack), -1, wide)
	(mage.get_child(1) as Control).size_flags_stretch_ratio = 0.7    # короткому слову места меньше, иначе «архимаг» не влезает
	v.add_child(mage)
	v.add_child(_choice("Рыцари", ["нет", "1", "2", "3", "4"], duel.pack, func(i: int) -> void: _against(duel.pick, i), -1, wide))
	return v

func _against(mage: int, knights: int) -> void:
	# совсем без врагов не выйдет: убрал последнего, вместо него выходит другой
	if mage == 0 and knights == 0:
		if duel.pick > 0: knights = 1
		else: mage = 1
	duel.pick = mage
	duel.pack = knights
	if duel.state == Duel.State.TITLE: duel.parade()

# ================================================================ страницы
func _title() -> void:
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(h)
	var v := _column()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(v)
	v.add_child(Look.label("Дуэль магов", 104, Look.TITLE))
	v.add_child(Look.label("Прототип боя: огонь, ветер и рыцари", 28, null, Look.DIM))
	v.add_child(_gap(28))
	v.add_child(_button("В бой", func() -> void: close(); duel.start(), true))
	v.add_child(_button("Тренировка", func() -> void: close(); duel.train()))
	v.add_child(_button("Скиллы и стихии", func() -> void: open("kit")))
	for id: String in SCREENS: v.add_child(_button(SCREENS[id][0], open.bind(id)))
	v.add_child(_button("Правила боя", func() -> void: open("rules")))
	v.add_child(_button("Управление", func() -> void: open("keys")))
	v.add_child(_button("Звук и экран", func() -> void: open("options")))
	v.add_child(_button("Выйти", func() -> void: get_tree().quit()))
	v.add_child(_gap(10))
	v.add_child(Look.label("Против кого", 24, null, Look.DIM))
	v.add_child(_foe_picker())
	var s := Control.new()
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(s)
	h.add_child(_key_list())
	var ver := Look.label("версия %s" % ProjectSettings.get_setting("application/config/version"), 20, null, Look.DIM)
	ver.size_flags_horizontal = Control.SIZE_SHRINK_END
	ver.size_flags_vertical = Control.SIZE_SHRINK_END
	_root.add_child(ver)

func _pause() -> void:
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(h)
	var v := _column()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(v)
	v.add_child(Look.label("Пауза", 88, Look.TITLE))
	v.add_child(_gap(20))
	v.add_child(_button("Продолжить", close, true))
	v.add_child(_button("В бой" if duel.training else "Начать бой заново", func() -> void: close(); duel.start()))
	if not duel.training: v.add_child(_button("Тренировка", func() -> void: close(); duel.train()))
	v.add_child(_button("Скиллы и стихии", func() -> void: open("kit")))
	for id: String in SCREENS: v.add_child(_button(SCREENS[id][0], open.bind(id)))
	v.add_child(_button("Правила и противник" if duel.training else "Правила боя", func() -> void: open("rules")))
	v.add_child(_button("Управление", func() -> void: open("keys")))
	v.add_child(_button("Звук и экран", func() -> void: open("options")))
	v.add_child(_button("Выйти из игры", func() -> void: get_tree().quit()))
	v.add_child(_gap(10))
	v.add_child(Look.label("Противник" if duel.training else "Противник (со следующего боя)", 24, null, Look.DIM))
	v.add_child(_foe_picker())
	var s := Control.new()
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(s)
	h.add_child(_key_list())

func _keys() -> void:
	var v := _column(900, 10)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	_root.add_child(v)
	v.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	v.add_child(Look.label("Управление", 72, Look.TITLE))
	v.add_child(Look.label("Нажми на клавишу в списке, потом на новую. Правая кнопка мыши по клавише убирает её.", 24, null, Look.DIM))
	v.add_child(_gap(6))
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 14)
	g.add_theme_constant_override("v_separation", 7)
	v.add_child(g)
	for a: String in Settings.ACTIONS:
		var l := Look.label(Settings.ACTIONS[a][0], 26, Look.BOLD)
		l.custom_minimum_size.x = 380
		g.add_child(l)
		if a in Kit.KEYS: l.text += ": " + (Kit.SKILLS[Kit.slots[Kit.KEYS.find(a)]][Kit.TITLE] as String).to_lower()
		var c := Settings.codes(a)
		for i in 2:
			var b := Button.new()
			b.custom_minimum_size = Vector2(230, 44)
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
	v.add_child(_gap(6))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	h.add_child(_button("Назад", back))
	h.add_child(_button("Вернуть как было", func() -> void: Settings.reset_keys(); open("keys")))
	v.add_child(h)

## Все переключатели правил на одном экране. Нажал, и вариант уже действует.
func _rules() -> void:
	var v := _column(1740, 8)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	_root.add_child(v)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	v.add_child(top)
	var name_ := Look.label("Правила боя", 60, Look.TITLE)
	name_.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(name_)
	var kinds := ["old", "new", "mine"]
	var sets := _choice("", ["Как было", "Новые", "Мои"], kinds.find(Rules.current()), func(i: int) -> void:
		Rules.use(kinds[i])
		Settings.save_rules(), -1, 0)
	sets.custom_minimum_size = Vector2(560, 46)
	sets.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(sets)
	v.add_child(Look.label("Действуют сразу и на тебя, и на мага. Самый левый вариант: как было в начале. Подчёркнут тот, что предлагаю я. Твоя смесь сохраняется в «Мои».", 22, null, Look.DIM))
	v.add_child(_gap(2))
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 60)
	v.add_child(cols)
	var sides: Array[VBoxContainer] = [_column(840, 6), _column(840, 6)]
	for c in sides:
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cols.add_child(c)
	var last := ""
	for r in Rules.TABLE:
		if r[Rules.GROUP] in [Rules.WIND, Rules.FOES, Rules.KNIGHTS]: continue        # эти на странице «Скиллы и стихии»
		var side := sides[0 if r[Rules.GROUP] in ["Фаербол", "Столб огня"] else 1]
		if r[Rules.GROUP] != last:
			last = r[Rules.GROUP]
			side.add_child(_head(last))
		side.add_child(_rule(r))
	v.add_child(_gap(6))
	v.add_child(_head("На тренировке"))
	var low := HBoxContainer.new()
	low.add_theme_constant_override("separation", 60)
	v.add_child(low)
	var a := _column(840, 6)
	var b := _column(840, 6)
	for c: VBoxContainer in [a, b]: c.size_flags_horizontal = Control.SIZE_EXPAND_FILL; low.add_child(c)
	a.add_child(_choice("Враг", ["стоит", "под щитом", "уворачивается", "дерётся"], duel.drill, func(i: int) -> void: duel.drill = i as AIBrain.Drill, -1, 130))
	a.add_child(_foe_picker(130))
	b.add_child(_choice("Здоровье", ["кончается", "не кончается"], int(duel.endless_hp), func(i: int) -> void: duel.endless_hp = i == 1))
	b.add_child(_choice("Мана", ["кончается", "не кончается"], int(duel.endless_mana), func(i: int) -> void: duel.endless_mana = i == 1))
	v.add_child(_gap(6))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	v.add_child(row)
	var fighting := duel.state != Duel.State.TITLE
	if fighting: row.add_child(_button("Продолжить", close, true))
	if not (fighting and duel.training): row.add_child(_button("Тренировка", func() -> void: close(); duel.train(), not fighting))
	if not fighting or duel.training: row.add_child(_button("В бой", func() -> void: close(); duel.start()))
	if fighting and duel.training: row.add_child(_button("Сбросить счёт", func() -> void: duel.reset_score()))
	if not _straight: row.add_child(_button("Назад", back))
	for q in row.get_children(): (q as Button).custom_minimum_size = Vector2(300, 54)

func _rule(r: Array, wide := 286) -> Control:
	var id: String = r[Rules.ID]
	return _choice(r[Rules.TITLE], (r[Rules.VARIANTS] as Array).map(func(q: Array) -> String: return q[0]), Rules.chosen[id], func(i: int) -> void:
		Rules.pick(id, i)
		Settings.save_rules(), r[Rules.ADVICE], wide)

## Вверху пять клавиш, под ними все скиллы карточками, сбоку готовые наборы и противник.
func _kit() -> void:
	var v := _column(1740, 10)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	_root.add_child(v)
	v.add_child(Look.label("Скиллы и стихии", 60, Look.TITLE))
	v.add_child(Look.label("Нажми на клавишу, потом на скилл. Или наведи мышь на скилл и нажми саму клавишу. Если он уже стоял на другой, они поменяются.", 22, null, Look.DIM))
	v.add_child(_gap(4))
	var both := HBoxContainer.new()
	both.add_theme_constant_override("separation", 56)
	v.add_child(both)
	var left := _column(1264, 14)
	both.add_child(left)
	var keys := HBoxContainer.new()
	keys.add_theme_constant_override("separation", 14)
	left.add_child(keys)
	for i in Kit.KEYS.size(): keys.add_child(_place(i))
	left.add_child(_gap(6))
	var cards := GridContainer.new()
	cards.columns = 4
	cards.add_theme_constant_override("h_separation", 14)
	cards.add_theme_constant_override("v_separation", 14)
	left.add_child(cards)
	for id: String in Kit.SKILLS: cards.add_child(_card(id))
	var right := _column(420, 6)
	both.add_child(right)
	var names: Array = Kit.READY.map(func(q: Array) -> String: return q[0])
	right.add_child(_head("Готовые наборы"))
	right.add_child(_choice("", names, Kit.ready_one(), func(i: int) -> void:
		Kit.slots.assign(Kit.READY[i][1])
		Settings.save_kit(), -1, 0))
	right.add_child(_gap(10))
	right.add_child(_head("Противник"))
	right.add_child(_choice("", AILevel.SCHOOLS, Settings.school, func(i: int) -> void:
		Settings.school = i as AILevel.School
		if duel.state == Duel.State.TITLE: duel.parade()
		Settings.save_kit(), -1, 0))
	right.add_child(_foe_picker(90))
	for r in Rules.TABLE:
		if r[Rules.GROUP] != Rules.FOES: continue
		right.add_child(Look.label(r[Rules.TITLE], 22, null, Look.DIM))
		right.add_child(_rule(r, 0))
	if duel.state != Duel.State.TITLE and not duel.training: right.add_child(Look.label("Сменится со следующего боя.", 22, null, Look.DIM))
	right.add_child(_gap(10))
	var more := HBoxContainer.new()
	more.add_theme_constant_override("separation", 10)
	right.add_child(more)
	for q: Array in [["Правила ветра", "wind"], ["Правила рыцарей", "knights"]]:
		var b := _button(q[0], open.bind(q[1]))
		b.custom_minimum_size = Vector2(205, 52)
		b.add_theme_font_size_override("font_size", 23)
		more.add_child(b)
	v.add_child(_gap(10))
	_go_row(v)

## Место под скилл: клавиша, значок и название. Выбранное обведено.
func _place(i: int) -> Control:
	var id := Kit.slots[i]
	var here := i == _slot
	var b := _tile(Vector2(241, 118), Kit.color(id), here, 0.34 if here else 0.16)
	b.pressed.connect(func() -> void: Sfx.ui("click"); _slot = i; open("kit"))
	var h := b.get_child(0) as HBoxContainer
	h.add_child(_cap(Settings.hint(Kit.KEYS[i])))
	h.add_child(_icon(id, 54))
	var l := Look.label(Kit.SKILLS[id][Kit.TITLE], 25, Look.BOLD, Color.WHITE)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(l)
	return b

## Карточка скилла. Нажал, и он встал на выбранную клавишу.
func _card(id: String) -> Control:
	var at := Kit.slots.find(id)
	var c := Kit.color(id)
	var b := _tile(Vector2(305, 148), c, at >= 0, 0.13 if at >= 0 else 0.0)
	b.pressed.connect(func() -> void: _put(_slot, id))
	_cards[id] = b
	var h := b.get_child(0) as HBoxContainer
	var side := _column(0, 8)
	side.add_child(_icon(id, 58))
	if at >= 0:
		var k := _cap(Settings.hint(Kit.KEYS[at]))
		k.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		side.add_child(k)
	h.add_child(side)
	var v := _column(0, 0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	v.add_child(Look.label(Kit.SKILLS[id][Kit.TITLE], 26, Look.BOLD, Color.WHITE))
	v.add_child(Look.label(Kit.cost(id), 20, null, c))
	var note := Look.label(Kit.SKILLS[id][Kit.NOTE], 20, null, Look.PALE if at >= 0 else Look.DIM)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD
	note.add_theme_constant_override("line_spacing", -3)
	v.add_child(note)
	return b

func _put(place: int, id: String) -> void:
	Sfx.ui("click")
	Kit.put(place, id)
	Settings.save_kit()
	open("kit")

## Кнопка-плитка цвета стихии с пустой строкой внутри.
func _tile(size_: Vector2, c: Color, lit: bool, fill: float) -> Button:
	var b := Button.new()
	b.custom_minimum_size = size_
	b.focus_mode = Control.FOCUS_NONE
	var back_ := Color(0.09, 0.12, 0.18, 0.92).lerp(Color(c, 0.92), fill)
	b.add_theme_stylebox_override("normal", Look.box(back_, c if lit else Color(c, 0.28), 2 if lit else 1, 7))
	for st: String in ["hover", "pressed"]: b.add_theme_stylebox_override(st, Look.box(back_.lightened(0.07), c.lightened(0.35), 2, 7))
	b.mouse_entered.connect(func() -> void: Sfx.ui("hover"))
	var h := HBoxContainer.new()
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 13)
	h.add_theme_constant_override("separation", 12)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	return b

func _icon(id: String, side: float) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load("res://assets/icons/%s.svg" % id)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(side, side)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t

func _cap(text: String) -> Label:
	var k := Look.label(text, 24, Look.BOLD, Look.PALE)
	k.add_theme_stylebox_override("normal", Look.box(Color(0.13, 0.17, 0.24), Color(0.45, 0.56, 0.70, 0.8), 1, 5, 6))
	k.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	k.custom_minimum_size.x = 46
	k.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return k

## Отдельная страница для своей группы правил.
func _special(title: String, group: String, note: String) -> void:
	var v := _column(1740, 8)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	_root.add_child(v)
	v.add_child(Look.label(title, 60, Look.TITLE))
	v.add_child(Look.label(note, 22, null, Look.DIM))
	v.add_child(_gap(8))
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 60)
	v.add_child(cols)
	var sides: Array[VBoxContainer] = [_column(840, 10), _column(840, 10)]
	for c in sides: c.size_flags_horizontal = Control.SIZE_EXPAND_FILL; cols.add_child(c)
	var rows := Rules.TABLE.filter(func(r: Array) -> bool: return r[Rules.GROUP] == group)
	for i in rows.size(): sides[0 if i < ceili(rows.size() * 0.5) else 1].add_child(_rule(rows[i]))
	v.add_child(_gap(16))
	_go_row(v, "kit")

## Нижний ряд: в бой, на тренировку или назад.
func _go_row(v: Control, to := "") -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	v.add_child(row)
	var fighting := duel.state != Duel.State.TITLE
	if fighting: row.add_child(_button("Продолжить", close, true))
	if not (fighting and duel.training): row.add_child(_button("Тренировка", func() -> void: close(); duel.train(), not fighting))
	row.add_child(_button("В бой", func() -> void: close(); duel.start()))
	row.add_child(_button("Назад", back if to == "" else open.bind(to)))
	for q in row.get_children(): (q as Button).custom_minimum_size = Vector2(300, 54)

func _options() -> void:
	var v := _column(760, 16)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_root.add_child(v)
	v.add_child(Look.label("Звук и экран", 72, Look.TITLE))
	v.add_child(_gap(10))
	for q: Array in [["master", "Общая громкость"], ["sfx", "Звуки боя"], ["music", "Музыка"]]:
		v.add_child(_slider(q[1], Settings.volume[q[0]], func(x: float) -> void: Settings.volume[q[0]] = x; Settings.apply()))
	v.add_child(_slider("Тряска камеры", Settings.shake, func(x: float) -> void: Settings.shake = x))
	var b := _button("", func() -> void: pass)
	var show := func() -> void: b.text = "Экран: %s" % ("на весь экран" if Settings.fullscreen else "в окне")
	b.pressed.connect(func() -> void: Settings.fullscreen = not Settings.fullscreen; Settings.apply(); show.call())
	show.call()
	v.add_child(b)
	v.add_child(_gap(10))
	v.add_child(_button("Назад", func() -> void: Settings.save(); back()))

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
	if e is InputEventKey and e.pressed and not e.echo and (e as InputEventKey).keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		match _page:
			"pause": close()
			"keys", "options", "kit": Settings.save(); back()
			"wind", "knights": open("kit")
			"rules": _leave_straight()
	elif _page == "kit" and not (e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT):
		# мышь над скиллом, нажата клавиша места: ставим его прямо туда
		for i in Kit.KEYS.size():
			if not e.is_action_pressed(Kit.KEYS[i]): continue
			for id: String in _cards:
				var card := _cards[id] as Control
				if not card.get_global_rect().has_point(card.get_global_mouse_position()): continue
				get_viewport().set_input_as_handled()
				_put(i, id)
				return
	elif _page == "rules" and e.is_action_pressed("rules"):
		get_viewport().set_input_as_handled()
		_leave_straight()

func _leave_straight() -> void:
	if _straight: close()
	else: back()
