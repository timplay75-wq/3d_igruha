extends Page
## Противники: кто выйдет, сколько их, как они себя ведут. Всё меняется сразу, на заставке враги тут же перестраиваются.

const COLORS: Array[Color] = [Look.FIRE, Look.WIND, Look.MANA_FOE]      ## цвет мага по его стихии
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
	_practice(left)
	right.add_child(Ui.head("Как дерутся маги"))
	for r in Rules.TABLE: if r[Rules.GROUP] == Rules.FOES: right.add_child(rule(r, 270, duel.parade))
	right.add_child(Ui.head("Как дерутся рыцари и лучники"))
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
	var h := Ui.line(8)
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

# ------------------------------------------------------------ рыцари, лучники и все, у кого нет магии
func _men(v: Control) -> void:
	v.add_child(Ui.head("Рыцари и лучники"))
	var cells: Array = range(Roster.EACH + 1).map(func(n: int) -> String: return str(n))
	for id: String in Foes.LIST:
		var row := choice(Foes.LIST[id].title, cells, func() -> int: return Roster.count(id), func(n: int) -> void:
			Roster.set_count(id, n)
			_changed(), -1, 230, func() -> int: return Roster.count(id) + Roster.room(id))
		row.tooltip_text = Foes.LIST[id].note
		row.mouse_filter = Control.MOUSE_FILTER_PASS
		v.add_child(row)
	v.add_child(choice("После победы", ["враги сильнее", "те же"], func() -> int: return 0 if Settings.grow else 1, func(i: int) -> void:
		Settings.grow = i == 0
		Settings.save_roster(), -1, 230))

# ------------------------------------------------------------ тренировка
func _practice(v: Control) -> void:
	v.add_child(Ui.head("На тренировке"))
	v.add_child(choice("Враг", ["стоит", "под щитом", "уворачивается", "дерётся"], func() -> int: return duel.drill, func(i: int) -> void: duel.drill = i as AIBrain.Drill, -1, 130))
	v.add_child(choice("Здоровье", ["кончается", "не кончается"], func() -> int: return int(duel.endless_hp), func(i: int) -> void: duel.endless_hp = i == 1, -1, 130))
	v.add_child(choice("Мана", ["кончается", "не кончается"], func() -> int: return int(duel.endless_mana), func(i: int) -> void: duel.endless_mana = i == 1, -1, 130))
