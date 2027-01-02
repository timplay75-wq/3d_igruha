class_name TreePage
extends Control
## Страница «Древо навыков»: сверху кнопки, слева поле, справа то, что выбрано. Сохраняет само после каждой правки.
## Древ два: своё собирают сами, готовое (ReadyTree) можно только прокачивать, зато оно действует в бою.

signal done                           ## пора закрывать: «Закрыть» или Esc
signal turned(id: String)             ## открыть другую вкладку

const SIDE := 400.0
const HELP: Array[Array] = [
	["Двойной щелчок по полю", "новая ячейка"],
	["Плюсик у ячейки", "щёлкни: следующая ячейка цепи. Потяни на другую ячейку: цепь к ней"],
	["Потянуть ячейку", "передвинуть"],
	["Потянуть поле", "подвинуть вид, колесо приближает"],
	["Shift", "обвести несколько ячеек или добавить к выбранным"],
	["Delete", "удалить выбранное"],
	["Ctrl+Z, Ctrl+Y", "отменить, вернуть"],
	["Ctrl+D", "копия выбранного вместе с цепями"],
]

static var _view := {}                ## где стояло поле своего древа, когда страницу закрыли
static var _ready_open := false       ## какое древо смотрели последним

var tree := SkillTree.new()           ## своё
var made: SkillTree                   ## готовое
var canvas := TreeCanvas.new()
var duel: Duel
var _side: VBoxContainer
var _name: LineEdit
var _bar := {}                        ## кнопки верхнего ряда
var _state: Label
var _save := Timer.new()
var _dirty := false
var _shown := 0                       ## о какой ячейке рассказываем в пробе
var _pinned := 1                      ## какую выбрали в готовом древе

func setup(d: Duel) -> void: duel = d

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = Look.theme()
	tree.load_file()
	made = ReadyTree.build()
	canvas.tree = tree
	var back_ := ColorRect.new()
	back_.color = Look.INK
	back_.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(back_)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.add_theme_constant_override("separation", 0)
	add_child(v)
	v.add_child(BookTabs.new().setup("tree", turned.emit, done.emit))
	v.add_child(_top())
	var h := HBoxContainer.new()
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	h.add_theme_constant_override("separation", 0)
	v.add_child(h)
	canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(canvas)
	var p := PanelContainer.new()
	var box := Look.box(Color(0.06, 0.08, 0.12), Color.TRANSPARENT, 0, 0, 24)
	box.border_width_left = 1
	box.border_color = Look.LINE
	p.add_theme_stylebox_override("panel", box)
	h.add_child(p)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.x = SIDE
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	p.add_child(scroll)
	_side = VBoxContainer.new()
	_side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_side.add_theme_constant_override("separation", 10)
	scroll.add_child(_side)
	_save.one_shot = true
	_save.wait_time = 0.6
	_save.timeout.connect(_store)
	add_child(_save)
	canvas.picked.connect(_fill)
	canvas.edited.connect(_edited)
	canvas.pointed.connect(func(id: int) -> void:
		if canvas.ready_made: _show(id if id > 0 else _pinned)
		elif canvas.trying and id > 0: _show(id))
	canvas.tapped.connect(_tap)
	_fill()
	_refresh()
	await get_tree().process_frame                                    # размер поля известен только теперь
	if _ready_open or Story.on: _switch(true)
	else: _look()

func _exit_tree() -> void:
	if not canvas.ready_made: _view = {pan = canvas.pan, zoom = canvas.zoom}
	if _dirty: _store()

func _look() -> void:
	if _view.is_empty(): canvas.fit()
	else: canvas.pan = _view.pan; canvas.zoom = _view.zoom; canvas.queue_redraw()

## Показать готовое древо или своё.
func _switch(to_made: bool) -> void:
	if to_made == canvas.ready_made: return
	if to_made: _view = {pan = canvas.pan, zoom = canvas.zoom}
	_ready_open = to_made
	canvas.ready_made = to_made
	canvas.trying = to_made
	canvas.tree = made if to_made else tree
	canvas.chain = Vector2i.ZERO
	canvas.chosen = []
	canvas.check()
	if to_made: canvas.fit(); _tap(_pinned)
	else: _shown = 0; _look(); _fill()
	_refresh()

func _show(id: int) -> void:
	if id == _shown: return
	_shown = id
	_fill()

## Щелчок в готовом древе только выбирает. Берут и отдают кнопкой справа: случайно не потеряешь.
func _tap(id: int) -> void:
	_pinned = id
	_shown = id
	canvas.chosen = [id]
	canvas.queue_redraw()
	_fill()

func _edited() -> void:
	_dirty = true
	_save.start()
	_refresh()
	if canvas.trying: _fill()

func _store() -> void:
	_dirty = not tree.save()
	_refresh()

# ================================================================ верхний ряд
func _top() -> Control:
	var p := PanelContainer.new()
	var box := Look.box(Color(0.06, 0.08, 0.12), Color.TRANSPARENT, 0, 0, 14)
	box.border_width_bottom = 1
	box.border_color = Look.LINE
	box.content_margin_left = 28
	box.content_margin_right = 28
	p.add_theme_stylebox_override("panel", box)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	p.add_child(h)
	p.visible = not Story.on                                          # редактор живёт в мастерской
	_bar.build = _small("Собираю", _try.bind(false))
	_bar.test = _small("Пробую", _try.bind(true))
	_bar.undo = _small("Отменить", _undo)
	_bar.redo = _small("Вернуть", _redo)
	_bar.fit = _small("Показать всё", canvas.fit)
	_bar.wipe = _small("Очистить", _wipe)
	_bar.mine = _small("Моё древо", _switch.bind(false))
	_bar.made = _small("Древо Claude", _switch.bind(true))
	_bar.base = _small("Взять за основу", _graft)
	for k: String in ["mine", "made"]: h.add_child(_bar[k])
	h.add_child(_space(18))
	for k: String in ["build", "test"]: h.add_child(_bar[k])
	_bar.gap = _space(18)
	h.add_child(_bar.gap)
	for k: String in ["undo", "redo", "fit", "wipe", "base"]: h.add_child(_bar[k])
	_state = Look.label("", 22, null, Look.DIM)
	_state.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_state.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(_state)
	return p

func _space(w: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size.x = w
	return c

func _small(text: String, on: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 23)
	b.custom_minimum_size.y = 46
	for st: String in ["normal", "hover", "pressed", "disabled"]:
		var s := get_theme_stylebox(st, "Button").duplicate() as StyleBoxFlat
		s.content_margin_top = 5
		s.content_margin_bottom = 5
		b.add_theme_stylebox_override(st, s)
	b.pressed.connect(func() -> void: Sfx.ui("click"); on.call())
	b.mouse_entered.connect(func() -> void: if not b.disabled: Sfx.ui("hover"))
	return b

## Кнопка-переключатель. pad: поля по бокам, одинаковые во всех состояниях, чтобы она не дышала под мышью.
func _light(b: Button, on: bool, c := Look.MANA, pad := 10) -> void:
	for st: String in ["normal", "hover", "pressed"]:
		var hot := st != "normal"
		var s := Look.box(Color(c, 0.38 if hot else 0.30) if on else Color(0.15, 0.22, 0.33) if hot else Color(0.10, 0.13, 0.19, 0.85), c if on or hot else Look.LINE, 2 if on else 1, 5, 5)
		s.content_margin_left = pad
		s.content_margin_right = pad
		b.add_theme_stylebox_override(st, s)
	b.add_theme_color_override("font_color", Color.WHITE if on else Look.DIM)

func _refresh() -> void:
	var ours := canvas.ready_made
	_light(_bar.mine, not ours)
	_light(_bar.made, ours)
	for k: String in ["build", "test", "gap", "undo", "redo", "wipe"]: _bar[k].visible = not ours
	_bar.base.visible = ours
	if ours: _state.text = ""; return
	_light(_bar.build, not canvas.trying)
	_light(_bar.test, canvas.trying, Look.HEAL)
	_bar.undo.disabled = canvas.trying or not tree.can_undo()
	_bar.redo.disabled = canvas.trying or not tree.can_redo()
	_bar.wipe.disabled = tree.taken.is_empty() if canvas.trying else tree.cells.is_empty()
	_bar.wipe.text = "Отдать всё" if canvas.trying else "Очистить"
	_state.text = "сохраняю" if _dirty else "сохранено" if not tree.cells.is_empty() else ""

func _try(on: bool) -> void:
	canvas.trying = on
	_shown = 0
	canvas.choose([])
	_refresh()

func _undo() -> void: _step(tree.undo)
func _redo() -> void: _step(tree.redo)

## Копия готового древа в своём, рядом с тем, что там уже есть. Отменяется как любая правка.
func _graft() -> void:
	_switch(false)
	_try(false)
	tree.remember()
	var got := tree.graft(made)
	_edited()
	canvas.fit()
	canvas.choose(got)

func _step(how: Callable) -> void:
	how.call()
	canvas.check()
	_edited()
	_fill()

## Очистить можно только вторым нажатием, и это тоже отменяется.
func _wipe() -> void:
	if canvas.trying: tree.taken.clear(); canvas.queue_redraw(); _edited(); return
	if _bar.wipe.text == "Очистить":
		_bar.wipe.text = "Точно всё?"
		get_tree().create_timer(3.0).timeout.connect(func() -> void: if is_instance_valid(self) and is_inside_tree(): _refresh())
		return
	tree.remember()
	tree.remove(tree.cells.keys())
	canvas.check()
	_edited()

# ================================================================ панель справа
func _fill() -> void:
	for c in _side.get_children(): _side.remove_child(c); c.queue_free()
	_name = null
	if canvas.ready_made: _side_made()
	elif canvas.trying: _side_try()
	elif canvas.chain != Vector2i.ZERO: _side_chain()
	elif canvas.chosen.size() == 1: _side_cell(canvas.chosen[0])
	elif canvas.chosen.size() > 1: _side_many()
	else: _side_help()

func _text(s: String, px := 22, c := Look.DIM) -> Label:
	var l := Look.label(s, px, null, c)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	_side.add_child(l)
	return l

func _head(s: String, px := 30) -> void:
	var l := Look.label(s, px, Look.BOLD, Look.PALE)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	_side.add_child(l)

func _side_help() -> void:
	_head("Как собирать" if tree.cells.is_empty() else "Всё древо")
	if not tree.cells.is_empty():
		_text("Ячеек %d, цепей %d. На всё нужно очков: %d." % [tree.cells.size(), tree.links.size(), tree.price()], 23, Look.PALE)
		for s in SkillTree.SCHOOLS.size():
			var n := 0
			for id in tree.cells: if tree.cells[id].school == s: n += 1
			if n > 0: _text("%s: %d" % [SkillTree.SCHOOLS[s], n], 23, SkillTree.COLORS[s])
		_side.add_child(HSeparator.new())
	else:
		_side.add_child(_small("Поставить первую ячейку", func() -> void: canvas.new_cell(canvas.to_field(canvas.size * 0.5))))
	for q: Array in HELP:
		var l := Look.label(q[0], 22, Look.BOLD)
		_side.add_child(l)
		_text(q[1], 21)

func _side_cell(id: int) -> void:
	var c := tree.cells[id]
	_text("Название", 21)
	_name = LineEdit.new()
	_name.text = c.name
	_name.placeholder_text = "без названия"
	_name.max_length = 60
	_name.add_theme_font_size_override("font_size", 25)
	_name.add_theme_stylebox_override("normal", Look.box(Look.INK, Look.LINE, 1, 5, 10))
	_name.add_theme_stylebox_override("focus", Look.box(Color.TRANSPARENT, Look.MANA, 2, 5, 10))
	_name.text_changed.connect(func(t: String) -> void: tree.remember("name%d" % id); c.name = t; _typed())
	_name.text_submitted.connect(func(_t: String) -> void: canvas.grab_focus())
	_side.add_child(_name)
	_text("Что даёт", 21)
	var note := TextEdit.new()
	note.text = c.note
	note.placeholder_text = "можно потом"
	note.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	note.custom_minimum_size.y = 116
	note.add_theme_font_size_override("font_size", 22)
	note.add_theme_stylebox_override("normal", Look.box(Look.INK, Look.LINE, 1, 5, 10))
	note.add_theme_stylebox_override("focus", Look.box(Color.TRANSPARENT, Look.MANA, 2, 5, 10))
	note.text_changed.connect(func() -> void: tree.remember("note%d" % id); c.note = note.text; _typed())
	_side.add_child(note)
	_looks([id])
	_text("Цена в очках", 21)
	_row(["0", "1", "2", "3", "4", "5"], int(c.cost), func(i: int) -> void: _change([id], "cost", i))
	if tree.before(id).size() > 1:
		_text("Чтобы взять, нужны", 21)
		_row(["любая из прежних", "все прежние"], int(c.all), func(i: int) -> void: _change([id], "all", i == 1))
	_text("Значок", 21)
	_icons(id)
	_last_row([id])

## То, что можно поменять и у одной ячейки, и у многих сразу.
func _looks(ids: Array[int]) -> void:
	var first := tree.cells[ids[0]]
	_text("Стихия", 21)
	var g := GridContainer.new()
	g.columns = 4
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	_side.add_child(g)
	for s in SkillTree.SCHOOLS.size():
		var b := _small(SkillTree.SCHOOLS[s], func() -> void: _change(ids, "school", s))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 21)
		var on := ids.all(func(q: int) -> bool: return tree.cells[q].school == s)
		_light(b, on, SkillTree.COLORS[s])
		if not on: b.add_theme_color_override("font_color", SkillTree.COLORS[s])
		g.add_child(b)
	_text("Вид", 21)
	_row(SkillTree.KINDS, first.kind if ids.all(func(q: int) -> bool: return tree.cells[q].kind == first.kind) else -1, func(i: int) -> void: _change(ids, "kind", i))

func _row(names: Array, now: int, on: Callable) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	_side.add_child(h)
	for i in names.size():
		var b := _small(names[i], on.bind(i))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 21)
		_light(b, i == now)
		h.add_child(b)

func _icons(id: int) -> void:
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", 6)
	f.add_theme_constant_override("v_separation", 6)
	_side.add_child(f)
	var all: Array = [""] + Kit.SKILLS.keys() + ["punch", "dash", "potion"]
	for i: String in all:
		var tex := canvas.icon(i)
		if i != "" and tex == null: continue
		var b := _small("нет" if i == "" else "", func() -> void: _change([id], "icon", i))
		b.custom_minimum_size = Vector2(51, 51)
		b.add_theme_font_size_override("font_size", 18)
		_light(b, tree.cells[id].icon == i, Look.MANA, 5)
		if tex:
			b.icon = tex
			b.expand_icon = true
			b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		f.add_child(b)

func _last_row(ids: Array[int]) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	_side.add_child(_gap(4))
	_side.add_child(h)
	for q: Array in [["Копия", _copy], ["Удалить", _remove]]:
		var b := _small(q[0] if ids.size() == 1 else q[0] + " (%d)" % ids.size(), q[1])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(b)

func _gap(y: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = y
	return c

func _side_many() -> void:
	_head("Выбрано ячеек: %d" % canvas.chosen.size())
	_looks(canvas.chosen)
	_last_row(canvas.chosen)

func _side_chain() -> void:
	var l := canvas.chain
	_head("Цепь")
	_text("От «%s» к «%s»." % [tree.title(l.x), tree.title(l.y)], 23, Look.PALE)
	_side.add_child(_small("Развернуть", func() -> void:
		tree.remember()
		tree.unlink(l)
		tree.link(l.y, l.x)
		_edited()
		canvas.choose_chain(Vector2i(l.y, l.x))))
	_side.add_child(_small("Вставить ячейку посередине", func() -> void:
		tree.remember()
		var id := tree.split(l)
		_edited()
		canvas.choose([id])))
	_side.add_child(_small("Удалить", _remove))

## Готовое древо: что за ячейка, взять или отдать, а у мана-рывка ещё и клавиша.
func _side_made() -> void:
	if not made.cells.has(_shown): return
	var c := made.cells[_shown]
	var id := ReadyTree.id_of(_shown)
	if Story.on: _text("Очков навыков: %d" % ReadyTree.points, 24, Look.PALE if ReadyTree.points > 0 else Look.DIM)
	_head(c.name, 40)
	var born := ReadyTree.born(id)
	var lacks := ReadyTree.lacks(id)
	var has := made.taken.has(_shown)
	if c.kind != SkillTree.Kind.ROOT:
		_text("Есть с самого начала" if born else "Взято" if has else "Цена: %d %s" % [c.cost, "очко" if c.cost == 1 else "очка"], 22, Look.HEAL if has else Look.MANA)
	_text(c.note, 24, Look.PALE)
	if not born: _side_learn(id, c, has, lacks)
	_side.add_child(_gap(18))
	_side.add_child(HSeparator.new())
	var b := _small("Сбросить прокачку", _reset)
	b.disabled = not ReadyTree.grown()
	_side.add_child(b)
	_text("Пока бесплатно: всё выученное забудется, очки вернутся." if Story.on else "Отдаст разом всё, что взято.", 21)

func _side_learn(id: String, c: Dictionary, has: bool, lacks: String) -> void:
	if id == "mana_dash": _text("Стоит %d маны и один заряд рывка." % Balance.MANA_DASH_COST, 23, SkillTree.COLORS[c.school])
	_side.add_child(_gap(6))
	if has and Story.on: pass                                         # в игре по одному не отдают, только сброс
	elif has: _side.add_child(_small("Отдать", _own.bind(_shown, false)))
	elif lacks != "": _text(lacks, 23, Look.PALE)
	elif made.opens(_shown, made.taken): _side.add_child(_small("Выучить" if Story.on else "Взять", _own.bind(_shown, true)))
	if id == "mana_dash" and has: _side_dash()

func _own(id: int, on: bool) -> void:
	if on: made.take(id)
	else: made.give_back(id)
	ReadyTree.keep(made)
	_tap(id)

## Забыть всё выученное и начать древо с чистого листа.
func _reset() -> void:
	ReadyTree.reset()
	if duel and duel.hero.shield and not ReadyTree.has("shield"): duel.hero._drop_shield()
	made = ReadyTree.build()
	canvas.tree = made
	canvas.check()
	_tap(_pinned)

func _side_dash() -> void:
	_side.add_child(_gap(6))
	if not ReadyTree.passives.has("mana_dash"): _text("Сейчас не действует: поставь его на место пассивки во вкладке «Персонаж».", 23, Look.PALE); return
	_text("Это пассивка: стоит на одном из десяти мест во вкладке «Персонаж».", 22)
	_text("Клавиша", 21)
	_row(ReadyTree.WAYS, ReadyTree.way, func(i: int) -> void: ReadyTree.set_way(i as ReadyTree.Way); _tap(_shown))
	_text([
		"%s: каждый рывок тратит %d маны и проходит сквозь урон. Мало маны, выйдет обычный." % [Settings.hint("dash"), Balance.MANA_DASH_COST],
		"%s: мана-рывок, %s: обычный. Сменить клавишу можно в «Управлении»." % [Settings.hint("mana_dash"), Settings.hint("dash")],
		][ReadyTree.way], 22)

func _side_try() -> void:
	_head("Проба")
	_text("Взято ячеек %d, потрачено очков: %d из %d." % [tree.taken.size(), tree.spent(), tree.price()], 23, Look.PALE)
	_text("Щёлкай по ячейкам, как игрок: берутся те, до которых дошла цепь. Ещё один щелчок отдаёт ячейку и всё, что держалось на ней. В бою это ничего не меняет.")
	if not tree.cells.has(_shown): return
	_side.add_child(HSeparator.new())
	var c := tree.cells[_shown]
	_head(tree.title(_shown))
	_text("%s, %s. Очков: %d" % [SkillTree.SCHOOLS[c.school], SkillTree.KINDS[c.kind].to_lower(), c.cost], 22, SkillTree.COLORS[c.school])
	if c.note != "": _text(c.note, 23, Look.PALE)
	if tree.taken.has(_shown): _text("Взята.", 22, Look.HEAL)
	elif tree.opens(_shown, tree.taken): _text("Можно взять.", 22, Look.PALE)
	else: _text("Сначала нужны: " + (" и " if c.all else " или ").join(tree.before(_shown).map(tree.title)))

# ================================================================ правки из панели
func _typed() -> void:
	canvas.queue_redraw()
	_edited()

func _change(ids: Array[int], what: String, to: Variant) -> void:
	tree.remember()
	for id in ids: tree.cells[id][what] = to
	canvas.queue_redraw()
	_edited()
	_fill()

func _remove() -> void:
	if canvas.chosen.is_empty() and canvas.chain == Vector2i.ZERO: return
	tree.remember()
	if canvas.chain != Vector2i.ZERO: tree.unlink(canvas.chain)
	else: tree.remove(canvas.chosen)
	canvas.check()
	_edited()

func _copy() -> void:
	if canvas.chosen.is_empty(): return
	tree.remember()
	var got := tree.twin(canvas.chosen, Vector2(80, 80))
	_edited()
	canvas.choose(got)

# ================================================================ клавиши
func _input(e: InputEvent) -> void:
	if not e is InputEventKey or not e.pressed: return
	var k := e as InputEventKey
	var typing := get_viewport().gui_get_focus_owner() is LineEdit or get_viewport().gui_get_focus_owner() is TextEdit
	if k.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		if k.echo: return
		if typing: canvas.grab_focus()
		elif not canvas.ready_made and not canvas.chosen.is_empty() or canvas.chain != Vector2i.ZERO: canvas.choose([])
		else: done.emit()
		return
	if typing: return
	var other := BookTabs.asked(e)
	if other != "" and other != "tree" and not k.echo and (canvas.ready_made or canvas.chosen.is_empty()):
		get_viewport().set_input_as_handled()
		turned.emit(other)
		return
	# по месту на клавиатуре: с русской раскладкой Ctrl+Z тоже работает
	var code := k.physical_keycode if k.physical_keycode != 0 else k.keycode
	var used := true
	if k.is_command_or_control_pressed():
		if canvas.trying: return
		match code:
			KEY_Z: if k.shift_pressed: _redo() 
			else: _undo()
			KEY_Y: _redo()
			KEY_D: _copy()
			KEY_A:
				var all: Array[int] = []
				all.assign(tree.cells.keys())
				canvas.choose(all)
			_: used = false
	elif canvas.trying: used = false
	elif code in [KEY_DELETE, KEY_BACKSPACE]: _remove()
	elif _name and not k.echo and k.unicode > 32:
		# выбрана ячейка, и начали печатать: это её название
		_name.grab_focus()
		_name.caret_column = _name.text.length()
		_name.insert_text_at_caret(char(k.unicode))
		_name.text_changed.emit(_name.text)
	else: used = false
	if used: get_viewport().set_input_as_handled()
	elif not k.echo and (canvas.ready_made or canvas.chosen.is_empty()) and e.is_action_pressed("tree"):
		get_viewport().set_input_as_handled()
		done.emit()
