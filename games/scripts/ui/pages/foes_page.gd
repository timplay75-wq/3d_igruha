extends Page
## Противники: кто выйдет, сколько их, как они себя ведут. Всё меняется сразу, на заставке враги тут же перестраиваются.

const COLORS: Array[Color] = [Look.FIRE, Look.WIND, Look.MANA_FOE, Look.ICE, Color(0.45, 0.78, 0.95)]      ## цвет мага по его стихии
const QUICK := [0, 1, 2, 3, 5, 10, 20]        ## сколько позвать одним нажатием
static var _at := 0                   ## какого из магов сейчас настраиваем

func build() -> void:
	var top := Ui.line(16)
	add_child(top)
	var who := Look.label("", 32, Look.BOLD, Color.WHITE)
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	who.clip_text = true
	who.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	top.add_child(who)
	var many := Look.label("", 23, null, Look.DIM)
	many.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(many)
	if Menu.has_screen("place"): top.add_child(Ui.button("Расставить на карте", menu.open.bind("place"), Vector2(290, 44)))
	top.add_child(Ui.button("Убрать всех", func() -> void:
		Roster.list.clear()
		_changed(), Vector2(190, 44)))
	watch(func() -> void:
		who.text = "Против тебя: " + Roster.words().to_lower() if not Roster.list.is_empty() else "Пока никого. Начнёшь бой так, и выйдет один рыцарь"
		many.text = "%d из %d" % [Roster.list.size(), Roster.MOST])
	var cols := Ui.line(60)
	var left := Ui.column(870, 6)
	var right := Ui.column(800, 6)
	cols.add_child(left)
	cols.add_child(right)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(Ui.scroll(cols))
	_mages(left)
	_men(left)
	right.add_child(Ui.head("Как дерутся маги"))
	for r in Rules.TABLE: if r[Rules.GROUP] == Rules.FOES: right.add_child(rule(r, 270, duel.parade))
	right.add_child(Ui.head("Как дерутся остальные"))
	for r in Rules.TABLE: if r[Rules.GROUP] == Rules.KNIGHTS: right.add_child(rule(r, 270))
	var wait := Ui.note("Состав сменится со следующего боя, поведение уже действует.", 22)
	right.add_child(wait)
	watch(func() -> void: wait.visible = waits())

func _changed() -> void:
	_at = clampi(_at, 0, maxi(0, Roster.count(Roster.MAGE) - 1))
	duel.parade()
	touch()

# ------------------------------------------------------------ маги
func _mages(v: Control) -> void:
	v.add_child(Ui.head("Маги"))
	var h := GridContainer.new()
	h.columns = 6
	for d: String in ["h", "v"]: h.add_theme_constant_override(d + "_separation", 8)
	v.add_child(h)
	for i in Roster.MAGES: h.add_child(_mage(i))
	v.add_child(Ui.gap(2))
	var names := func(from: Array) -> Array: return from.map(func(s: String) -> String: return s.to_lower())
	var set_ := Ui.column(0, 6)
	v.add_child(set_)
	set_.add_child(choice("Стихия", names.call(AILevel.SCHOOLS), _of.bind("school"), _tune.bind("school"), -1, 130))
	set_.add_child(choice("Сила", names.call(Roster.RANKS), func() -> int: return _of("level") - 1, func(i: int) -> void: _tune(i + 1, "level"), -1, 130))
	set_.add_child(choice("Характер", names.call(AILevel.TEMPERS), _of.bind("temper"), _tune.bind("temper"), -1, 130))
	var about := Ui.note("", 21)
	set_.add_child(about)
	watch(func() -> void:
		var n := Roster.count(Roster.MAGE)
		if n == 0: about.text = "Магов нет. Нажми «+» или сразу выбери, какой нужен."
		else: about.text = "%s: %s." % ["Этот маг" if n > 1 else "Маг", AILevel.TEMPER_NOTES[_of("temper")]])

## Свойство мага, которого настраиваем. Пока магов нет, ничего не выбрано.
func _of(what: String) -> int: return Roster.mages()[_at][what] if _at < Roster.count(Roster.MAGE) else -1

func _tune(v: int, what: String) -> void:
	if Roster.count(Roster.MAGE) == 0 and not Roster.add(Roster.MAGE, 1, Roster.school()): return
	_at = mini(_at, Roster.count(Roster.MAGE) - 1)
	Roster.mages()[_at][what] = v
	_changed()

## Плитка мага. Первая свободная зовёт ещё одного такого же, как последний.
func _mage(i: int) -> Control:
	var v := Ui.column(0, 0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var pics := Ui.line(4)
	pics.alignment = BoxContainer.ALIGNMENT_CENTER
	var a := Ui.icon("", 40)
	var b := Ui.icon("", 40)
	pics.add_child(a)
	pics.add_child(b)
	v.add_child(pics)
	var rank := Look.label("", 21, Look.BOLD, Color.WHITE)
	var temper := Look.label("", 18, null, Look.PALE)
	for l: Label in [rank, temper]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
	var plate := Ui.tile(Vector2(138, 112), v, func() -> void:
		var n := Roster.count(Roster.MAGE)
		if i < n: _at = i; touch(); return
		var like: Dictionary = Roster.mages()[-1] if n > 0 else Roster.one(Roster.MAGE, 1, Roster.school())
		if Roster.add(Roster.MAGE, like.level, like.school, like.temper): _at = n
		_changed(), 6)
	var off := Button.new()
	off.text = "×"
	off.focus_mode = Control.FOCUS_NONE
	off.tooltip_text = "Убрать этого мага"
	off.add_theme_font_size_override("font_size", 24)
	off.add_theme_color_override("font_color", Look.DIM)
	for st: String in ["normal", "hover", "pressed"]: off.add_theme_stylebox_override(st, Look.box(Color(1, 0.4, 0.3, 0.0 if st == "normal" else 0.35), Color.TRANSPARENT, 0, 5, 0))
	off.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	off.offset_left = -30
	off.offset_bottom = 30
	off.pressed.connect(func() -> void:
		Sfx.ui("click")
		Roster.list.erase(Roster.mages()[i])
		if _at > i: _at -= 1
		_changed())
	plate.add_child(off)
	watch(func() -> void:
		var all := Roster.mages()
		var here := i < all.size()
		plate.visible = here or i == all.size() and Roster.room(Roster.MAGE) > 0
		off.visible = here
		pics.visible = here
		temper.visible = not here or all[i].temper > 0
		if not here:
			rank.text = "+"
			temper.text = "ещё маг" if i > 0 else "позвать мага"
			rank.add_theme_font_size_override("font_size", 40)
			Ui.tint(plate, Look.DIM, false, 0.0)
			return
		var q := all[i]
		rank.add_theme_font_size_override("font_size", 21)
		rank.text = Roster.RANKS[q.level - 1]
		temper.text = AILevel.TEMPERS[q.temper].to_lower()
		var art: Array = AILevel.ICONS[q.school]
		a.texture = Ui.art(art[0])
		b.visible = art.size() > 1
		if b.visible: b.texture = Ui.art(art[1])
		Ui.tint(plate, COLORS[q.school % COLORS.size()], i == _at, 0.30 if i == _at else 0.10))
	return plate

## Точное число: меньше, сколько сейчас, больше.
func _exact(id: String, set_: Callable) -> Control:
	var h := Ui.line(4)
	var less := _one("−", func() -> void: set_.call(Roster.count(id) - 1))
	var n := Look.label("", 23, Look.BOLD, Color.WHITE)
	n.custom_minimum_size.x = 40
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	n.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var more := _one("+", func() -> void: set_.call(Roster.count(id) + 1))
	for c: Control in [Ui.gap(0), less, n, more]: h.add_child(c)
	watch(func() -> void:
		n.text = str(Roster.count(id))
		less.disabled = Roster.count(id) == 0
		more.disabled = Roster.room(id) <= 0)
	return h

func _one(text: String, on: Callable) -> Button:
	var b := Ui.button(text, on, Vector2(44, 40))
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 21)
	Ui.paint(b, false)
	return b

# ------------------------------------------------------------ рыцари, лучники и все, у кого нет магии
func _men(v: Control) -> void:
	v.add_child(Ui.head("Рыцари, лучники, воры и гоблины"))
	for id: String in Foes.LIST:
		var set_ := func(n: int) -> void: Roster.set_count(id, n); _changed()
		var row := choice(Foes.LIST[id].title, QUICK.map(func(n: int) -> String: return str(n)), func() -> int: return QUICK.find(Roster.count(id)),
			func(i: int) -> void: set_.call(QUICK[i]), -1, 230, func() -> int: return QUICK.filter(func(n: int) -> bool: return n <= Roster.count(id) + Roster.room(id)).size() - 1)
		row.add_child(_exact(id, set_))
		row.tooltip_text = Foes.LIST[id].note
		row.mouse_filter = Control.MOUSE_FILTER_PASS
		v.add_child(row)
	v.add_child(choice("После победы", ["враги сильнее", "те же"], func() -> int: return 0 if Settings.grow else 1, func(i: int) -> void:
		Settings.grow = i == 0
		Settings.save_roster(), -1, 230))
