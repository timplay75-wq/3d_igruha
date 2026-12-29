class_name HeroPage
extends Control
## Вкладка «Персонаж»: слева герой и кружки мест под вещи, справа то, что выбрано. Щёлкнул по кружку, там вещи для этого места,
## иначе скиллы, пассивки или характеристики. Вещи лежат в Wardrobe, пятёрка скиллов в Kit, пассивки в ReadyTree.

signal done                           ## пора закрывать: «Закрыть» или Esc
signal turned(id: String)             ## открыть другую вкладку

## место: [название, где кружок относительно середины героя: x в точках, y долей высоты]
const PLACES := {
	head = ["Шлем", 235, 0.12], shoulders = ["Наплечники", 235, 0.32], body = ["Нагрудник", 235, 0.52], wrists = ["Браслеты", 235, 0.72],
	back = ["Плащ", -235, 0.20], right = ["Оружие", -235, 0.44], legs = ["Штаны", -235, 0.66], feet = ["Ботинки", -235, 0.86],
}
const ROUND := 92.0
const PARTS := {skills = "Скиллы", passives = "Пассивки", stats = "Характеристики"}

static var _part := "skills"          ## что справа, пока не открыто место
static var _slot := 0                 ## на какое место ставим скилл
static var _hole := 0                 ## и пассивку

var duel: Duel
var hero: Mage                        ## второй экземпляр героя, только для картинки
var locked := false                   ## идёт бой: смотреть можно, менять нет
var _place := ""                      ## какое место открыто
var _slots := {}                      ## место: его кнопка
var _stage := HeroStage.new()
var _side: VBoxContainer              ## вся правая половина
var _body: VBoxContainer              ## её содержимое под заголовком
var _scroll: ScrollContainer          ## длинный список прокручивается
var _listed := ""                     ## чей он
var _cards := {}                      ## id скилла или пассивки: карточка
var _about: Label
var _wake := 0.0                      ## вспышка надписи «идёт бой»
var _lock: Label

func setup(d: Duel) -> void:
	duel = d
	locked = d.fighting()
	if _side: _refresh()                 # числа страница берёт у героя, без него их нет

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = Look.theme()
	var back_ := ColorRect.new()
	back_.color = Look.INK
	back_.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(back_)
	var v := Ui.column(0, 0)
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(v)
	v.add_child(BookTabs.new().setup("hero", turned.emit, done.emit))
	var h := Ui.line(0)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(h)
	h.add_child(_figure())
	var p := PanelContainer.new()
	var box := Look.box(Color(0.06, 0.08, 0.12), Color.TRANSPARENT, 0, 0, 34)
	box.border_width_left = 1
	box.border_color = Look.LINE
	p.add_theme_stylebox_override("panel", box)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(p)
	_side = Ui.column(0, 14)
	p.add_child(_side)
	if duel: _refresh()

func _button(text: String, on: Callable, least := Vector2(0, 46)) -> Button:
	var b := Ui.button(text, on, least)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 25)
	return b

func _label(text: String, px := 22, c := Look.DIM, font: Font = null) -> Label:
	var l := Look.label(text, px, font, c)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

# ================================================================ герой и кружки
func _figure() -> Control:
	var f := Control.new()
	f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	f.clip_contents = true
	_stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	hero = _stage.hero
	f.add_child(_stage)
	for id: String in PLACES:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.tooltip_text = PLACES[id][0]
		b.pressed.connect(func() -> void: Sfx.ui("click"); _open(id))
		b.mouse_entered.connect(func() -> void: Sfx.ui("hover"))
		b.anchor_left = 0.5; b.anchor_right = 0.5
		b.anchor_top = PLACES[id][2]; b.anchor_bottom = b.anchor_top
		b.offset_left = PLACES[id][1] - ROUND * 0.5; b.offset_right = b.offset_left + ROUND
		b.offset_top = -ROUND * 0.5; b.offset_bottom = ROUND * 0.5
		var pic := Ui.icon("gear_" + id, 0)
		pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 20)
		b.add_child(pic)
		# подпись с наружной стороны: героя не закрывает
		var l := Look.label("", 22, Look.BOLD)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.add_theme_constant_override("outline_size", 6)
		l.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.05, 0.8))
		l.autowrap_mode = TextServer.AUTOWRAP_WORD
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.size = Vector2(170, ROUND)
		var right: bool = PLACES[id][1] > 0
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if right else HORIZONTAL_ALIGNMENT_RIGHT
		l.position = Vector2(ROUND + 14, 0) if right else Vector2(-184, 0)
		b.add_child(l)
		_slots[id] = b
		f.add_child(b)
	if not Story.on:                                                       # в мастерской можно сменить и самого героя
		var looks := _button("Облик", _open.bind("look"), Vector2(130, 44))
		looks.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT, Control.PRESET_MODE_MINSIZE, 24)
		f.add_child(looks)
	return f

func _open(id: String) -> void:
	_place = "" if _place == id else id
	_refresh()

## Менять нельзя, пока идёт бой: надпись об этом вспыхивает.
func _free() -> bool:
	if not locked: return true
	Sfx.flat("no_mana", -6.0)
	_wake = 1.0
	return false

func _wear(id: String) -> void:
	if not _free(): return
	if id == "": Wardrobe.take(_place)
	else: Wardrobe.put(id)
	for m: Mage in [hero, duel.hero]: m.equip()
	_refresh()

func _process(dt: float) -> void:
	_wake = maxf(0.0, _wake - dt * 1.6)
	if is_instance_valid(_lock): _lock.add_theme_color_override("font_color", Look.FIRE.lerp(Color.WHITE, _wake))

func _refresh() -> void:
	for id: String in _slots:
		var b: Button = _slots[id]
		var on := id == _place
		var full := Wardrobe.worn.has(id)
		(b.get_child(0) as Control).modulate = Color.WHITE if full or on else Color(1, 1, 1, 0.5)
		var l := b.get_child(1) as Label
		l.text = Wardrobe.THINGS[Wardrobe.worn[id]].title if full else PLACES[id][0]
		l.add_theme_color_override("font_color", Look.PALE if full or on else Look.DIM.lightened(0.2))
		var edge := Look.MANA if on or full else Look.LINE
		b.add_theme_stylebox_override("normal", Look.box(Color(0.10, 0.13, 0.19, 0.92).lerp(Look.MANA, 0.25 if on else 0.0), edge, 3 if on else 2, int(ROUND * 0.5)))
		for st: String in ["hover", "pressed"]: b.add_theme_stylebox_override(st, Look.box(Color(0.15, 0.22, 0.33, 0.95), Look.MANA, 3, int(ROUND * 0.5)))
	var key := _place if _place != "" else _part
	var at := _scroll.scroll_vertical if is_instance_valid(_scroll) and _listed == key else 0
	for c in _side.get_children(): _side.remove_child(c); c.queue_free()
	_listed = key
	_scroll = null
	_about = null
	_cards.clear()
	_side.add_child(_head())
	_lock = null
	if locked:
		_lock = _label("Идёт бой. Менять вещи, скиллы и пассивки можно, когда он кончится.", 24, Look.FIRE, Look.BOLD)
		_side.add_child(_lock)
	_body = Ui.column(0, 12)
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_side.add_child(_body)
	if _place != "": _things()
	else: call("_" + _part)
	if _scroll: _scroll.set_deferred("scroll_vertical", at)          # чтобы после щелчка список не прыгал в начало

## Заголовок правой половины: над вещами название места и крестик, иначе переключатель.
func _head() -> Control:
	var h := Ui.line(12)
	if _place != "":
		var l := Look.label(PLACES[_place][0] if PLACES.has(_place) else Wardrobe.PLACES[_place], 38, Look.BOLD)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(l)
		h.add_child(_button("✕", _open.bind(_place), Vector2(54, 54)))
		return h
	for id: String in PARTS:
		var b := _button(PARTS[id], func() -> void: _part = id; _refresh(), Vector2(0, 54))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		Ui.paint(b, id == _part)
		h.add_child(b)
	return h

func _roll(inner: Control) -> void:
	_scroll = Ui.scroll(inner)
	_body.add_child(_scroll)

# ================================================================ вещи
func _things() -> void:
	var all := Purse.allowed(Wardrobe.of(_place))
	if all.is_empty():
		var l := _label("Пусто", 34, Look.DIM)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_body.add_child(l)
	else:
		var list := Ui.column(0, 10)
		for id: String in all + ([""] if _place != "look" else []):         # облик не снять, только сменить
			var on: bool = Wardrobe.worn.get(_place, "") == id
			var tells := "" if id == "" else Wardrobe.perk(id) if Wardrobe.perk(id) != "" else str(Wardrobe.THINGS[id].note)
			var in_ := Ui.column(0, 0)
			in_.alignment = BoxContainer.ALIGNMENT_CENTER
			in_.add_child(_label(Wardrobe.THINGS[id].title if id != "" else "Ничего", 26, Look.PALE, Look.BOLD))
			if id != "": in_.add_child(_label(tells, 21))
			var b := Ui.tile(Vector2(0, 58 if id == "" else 52 + 27 * _lines(tells)), in_, _wear.bind(id))
			Ui.tint(b, Look.MANA, on, 0.22 if on else 0.0)
			list.add_child(b)
		_roll(list)
	if not Story.on and _place in Wardrobe.PLACES and _place != "look":
		_body.add_child(_button("Показаны только купленные" if Purse.strict else "Показаны все вещи", func() -> void:
			Purse.strict = not Purse.strict
			Purse.save()
			_refresh()))

static func _lines(t: String) -> int: return maxi(1, roundi(Look.TEXT.get_multiline_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, 780.0, 21).y / Look.TEXT.get_height(21)))

## Числа вместе с вещами. Что вещи изменили, горит зелёным.
func _stats() -> void:
	var g := duel.hero.gear
	var w := g.weapon
	var hot := func(on: bool, c: Color) -> Color: return Look.HEAL if on else c
	var rows := [
		["Здоровье", _num(duel.hero.hp_max), hot.call(g.hp > 0.0, Look.HP)],
		["Мана", _num(duel.hero.mana_max()), hot.call(g.mana > 0.0, Look.MANA)],
		["Возврат маны", "%s в секунду" % _num(Balance.MANA_REGEN * (1.0 + g.regen)), hot.call(g.regen > 0.0, Look.MANA)],
		["Скорость", "%s м/с" % _num(Balance.SPEED * (1.0 + g.speed)), Look.HP if g.speed < 0.0 else hot.call(g.speed > 0.0, Look.PALE)],
		["Рывок", "%d по %s м" % [duel.hero.dash_max(), _num(duel.hero.dash_far())], hot.call(g.dashes + g.dash_far > 0.0, Look.PALE)],
		["Мана-рывок", "%d маны, %s" % [Balance.MANA_DASH_COST, Settings.hint("dash" if ReadyTree.dash() == ReadyTree.Way.SAME else "mana_dash")], Look.MANA],
		["Возврат рывка", "%s с" % _num(Balance.DASH_RECHARGE / (1.0 + g.dash_back)), hot.call(g.dash_back > 0.0, Look.PALE)],
		["Удары", ", ".join([0, 1, 2].map(func(i: int) -> String: return _num(w.bite(i) * (1.0 + g.hits)))), hot.call(not w.fists() or g.hits > 0.0, Look.PALE)],
		["Зелья", "%d, лечат по %s" % [duel.hero.potions_max, _num(Balance.POTION_HEAL * (1.0 + g.potion))], Look.HEAL],
	]
	# остальное, чего у голого героя нет
	var more := {}
	for place: String in Wardrobe.worn:
		var gives: Dictionary = Wardrobe.THINGS[Wardrobe.worn[place]].get("gives", {})
		for k: String in gives: if not k in ["hp", "mana", "regen", "speed", "dashes", "dash_far", "dash_back", "hits", "potion", "potions"]: more[k] = g.get(k)
	if ReadyTree.dash() == ReadyTree.Way.OFF: rows = rows.filter(func(r: Array) -> bool: return r[0] != "Мана-рывок")
	for r: Array in rows:
		var h := HBoxContainer.new()
		var l := Look.label(r[0], 25, null, Look.DIM)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(l)
		h.add_child(Look.label(r[1], 26, Look.BOLD, r[2]))
		_body.add_child(h)
	if Balance.GEAR: for k: String in more: _body.add_child(_label(Gear.words({k: more[k]}), 23, Look.HEAL))
	else: _body.add_child(_label("Вещи сейчас только для вида: так выбрано в правилах, раздел «Стиль».", 22))

static func _num(x: float) -> String: return Wardrobe.num(x)

# ================================================================ скиллы
func _skills() -> void:
	var top := Ui.line(10)
	_body.add_child(top)
	for i in Kit.slots.size(): top.add_child(_skill_place(i))
	_about = _label("", 22, Look.PALE)
	_about.custom_minimum_size.y = 58
	_body.add_child(_about)
	_tell("")
	var known := Kit.known()
	var grid := _grid(3 if known.size() > 9 else 2)
	for id: String in known:
		var at := Kit.slots.find(id)
		var b := _card(id, Kit.name_of(id), Kit.cost(id), Kit.color(id), at >= 0, _put.bind(id))
		if at >= 0: (b.get_child(0) as Control).add_child(Ui.cap(Kit.cap(at), 20, 38))
		grid.add_child(b)
	_roll(grid)

func _grid(n: int) -> GridContainer:
	var g := GridContainer.new()
	g.columns = n
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 10)
	return g

## Одно из пяти мест: клавиша, значок, название. Выбранное обведено.
func _skill_place(i: int) -> Control:
	var id := Kit.slots[i]
	var v := Ui.column(0, 4)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var k := Ui.cap(Kit.cap(i), 21, 42)
	k.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(k)
	var pic := Ui.icon(id, 54)
	pic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(pic)
	var l := Look.label(Kit.name_of(id) if id != "" else "пусто", 20, Look.BOLD, Color.WHITE if id != "" else Look.DIM)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.clip_text = true
	v.add_child(l)
	var b := Ui.tile(Vector2(0, 136), v, func() -> void: _slot = i; _refresh(), 8)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Ui.tint(b, Kit.color(id) if id != "" else Look.MANA, i == _slot, 0.30 if i == _slot else 0.12 if id != "" else 0.0)
	return b

func _card(id: String, title: String, tells: String, c: Color, on: bool, act: Callable) -> Button:
	var h := Ui.line(12)
	h.add_child(Ui.icon(id, 46))
	var v := Ui.column(0, -4)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for q: Array in [[title, 23, Look.BOLD, Color.WHITE], [tells, 19, null, c]]:
		var l := Look.label(q[0], q[1], q[2], q[3])
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(l)
	h.add_child(v)
	var b := Ui.tile(Vector2(0, 70), h, act, 10)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Ui.tint(b, c, on, 0.18 if on else 0.0)
	b.mouse_entered.connect(func() -> void: _tell(id))
	b.mouse_exited.connect(func() -> void: _tell(""))
	_cards[id] = b
	return b

func _tell(id: String) -> void:
	if not is_instance_valid(_about): return
	if _part == "passives": _about.text = "%s. %s" % [_cell(id).name, _cell(id).note] if id != "" else "Выбери место, потом пассивку. Второй щелчок по ней снимает."
	else: _about.text = "%s: %s" % [Kit.name_of(id), Kit.row(id)[Kit.NOTE]] if id != "" else "Выбери место, потом скилл. Или наведи мышь на скилл и нажми клавишу места."

func _put(id: String) -> void: _put_at(_slot, id)
func _put_at(i: int, id: String) -> void:
	if not _free(): return
	Kit.put(i, id)
	Settings.save_kit()
	_refresh()

# ================================================================ пассивки
static func _cell(id: String) -> Dictionary: return ReadyTree.CELLS[id]

func _passives() -> void:
	var holes := _grid(5)
	_body.add_child(holes)
	for i in ReadyTree.PLACES:
		var id := ReadyTree.passives[i]
		var v := Ui.column(0, 4)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		if id != "":
			var pic := Ui.icon(id, 50)
			pic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			v.add_child(pic)
		var l := Look.label(_cell(id).name if id != "" else "пусто", 20, Look.BOLD, Color.WHITE if id != "" else Color(Look.DIM, 0.7))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.clip_text = true
		v.add_child(l)
		var b := Ui.tile(Vector2(0, 104), v, func() -> void: _hole = i; _refresh(), 8)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		Ui.tint(b, Look.MANA, i == _hole, 0.30 if i == _hole else 0.12 if id != "" else 0.0)
		holes.add_child(b)
	var known := ReadyTree.known_passives()
	if known.is_empty():
		_body.add_child(_label("Пассивок пока нет. Их открывает древо навыков.", 24))
		return
	_about = _label("", 22, Look.PALE)
	_about.custom_minimum_size.y = 58
	_body.add_child(_about)
	_tell("")
	var grid := _grid(2)
	for id: String in known:
		var on := ReadyTree.passives.has(id)
		grid.add_child(_card(id, _cell(id).name, "стоит на месте %d" % (ReadyTree.passives.find(id) + 1) if on else "не выбрана", Look.MANA, on, func() -> void:
			if not _free(): return
			ReadyTree.set_passive(_hole, id)
			_refresh()))
	_body.add_child(grid)
	if ReadyTree.passives.has("mana_dash"): _dash_way()

## У мана-рывка можно выбрать клавишу.
func _dash_way() -> void:
	_body.add_child(_label("Клавиша мана-рывка", 24, Look.PALE, Look.BOLD))
	var h := Ui.line(10)
	_body.add_child(h)
	for i in 2:
		var b := _button("Вместо обычного: %s" % Settings.hint("dash") if i == 0 else "Своя: %s" % Settings.hint("mana_dash"), func() -> void:
			if not _free(): return
			ReadyTree.set_way(i as ReadyTree.Way)
			_refresh())
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		Ui.paint(b, ReadyTree.way == i)
		h.add_child(b)
	_body.add_child(_label("Каждый стоит %d маны. " % Balance.MANA_DASH_COST + ("Маны мало, выйдет обычный рывок." if ReadyTree.way == ReadyTree.Way.SAME else "Обычный остаётся на клавише %s." % Settings.hint("dash")), 22))
	if ReadyTree.way == ReadyTree.Way.SAME and not Kit.dashes(): _body.add_child(_label("Сейчас не сработает: рывка нет среди пяти скиллов.", 22, Look.FIRE))

# ================================================================ клавиши
func _input(e: InputEvent) -> void:
	if not e.is_pressed() or e.is_echo(): return
	if e is InputEventKey and (e as InputEventKey).keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		if _place != "": _open(_place)
		else: done.emit()
		return
	# мышь над скиллом, нажата клавиша места: ставим его прямо туда
	if _place == "" and _part == "skills" and not (e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT):
		for i in Kit.KEYS.size():
			if not e.is_action_pressed(Kit.KEYS[i]): continue
			for id: String in _cards:
				var card := _cards[id] as Control
				if not _scroll.get_global_rect().has_point(get_global_mouse_position()) or not card.get_global_rect().has_point(get_global_mouse_position()): continue
				get_viewport().set_input_as_handled()
				Sfx.ui("click")
				_slot = i
				_put_at(i, id)
				return
	var to := BookTabs.asked(e)
	if to == "": return
	get_viewport().set_input_as_handled()
	if to == "hero": done.emit()
	else: turned.emit(to)
