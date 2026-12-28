extends Page
## Правила магии: что как работает. Нажал, и вариант уже действует, и на тебя, и на магов.

## Какие группы правил вместе на одной вкладке. Группа, которой здесь нет, получает свою вкладку сама.
const BOOKS := {"Физика": [Rules.PHYSICS], "Огонь и мана": ["Фаербол", "Столб огня", "Мана-снаряд", "Огнемёт", "Кулаки", "Движение"], "Ветер": [Rules.WIND]}
const ALIEN: Array[String] = [Rules.FOES, Rules.KNIGHTS]          ## эти на странице «Противники»
static var _book := 0

func build() -> void:
	var books := _books()
	_book = mini(_book, books.size() - 1)
	var top := Ui.line(40)
	add_child(top)
	var kinds := ["old", "new", "mine"]
	var sets := choice("Набор", ["Как было", "Новые", "Мои"], func() -> int: return kinds.find(Rules.current()), func(i: int) -> void:
		Rules.use(kinds[i])
		Settings.save_rules(), -1, 80)
	sets.custom_minimum_size.x = 430
	top.add_child(sets)
	var tabs := choice("", books.keys(), func() -> int: return _book, func(i: int) -> void:
		_book = i
		_turn(), -1, 0)
	tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(tabs)
	top.add_child(Ui.button("К скиллам", menu.open.bind("magic"), Vector2(180, 40)))
	add_child(Ui.note("Действуют сразу и на тебя, и на магов. Подчёркнут вариант, который предлагаю я. Прежний подписан «как было» или стоит первым. Твоя смесь сохраняется в «Мои».", 21))
	for name_: String in books:
		if books[name_] == [Rules.PHYSICS]: _physics(); continue
		var cols := Ui.line(60)
		cols.name = "Book%d" % get_child_count()
		_fill(cols, books[name_])
		var s := Ui.scroll(cols)
		s.add_to_group("books")
		add_child(s)
	_turn()

func _turn() -> void:
	var i := 0
	for c in get_children():
		if not c.is_in_group("books"): continue
		(c as Control).visible = i == _book
		i += 1

## Вкладка: какие группы на ней.
static func _books() -> Dictionary:
	var out := BOOKS.duplicate(true)
	for g in Rules.groups():
		if g in ALIEN or out.values().any(func(of: Array) -> bool: return g in of): continue
		out[g] = [g]
	return out

## Физика: одна колонка, под каждым правилом словами, что оно значит.
func _physics() -> void:
	var col := Ui.column(0, 2)
	col.name = "Book%d" % get_child_count()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for r: Array in Rules.TABLE:
		if r[Rules.GROUP] != Rules.PHYSICS: continue
		col.add_child(rule(r, 330))
		var hint := Ui.note(r[Rules.HINT], 19)
		var pad := MarginContainer.new()
		pad.add_theme_constant_override("margin_left", 336)
		pad.add_theme_constant_override("margin_bottom", 8)
		pad.add_child(hint)
		col.add_child(pad)
	var s := Ui.scroll(col)
	s.add_to_group("books")
	add_child(s)

## Раскладывает группы на две колонки поровну, не разрывая группу. Одну группу делит пополам.
func _fill(cols: Control, groups: Array) -> void:
	var sides: Array[VBoxContainer] = [Ui.column(820, 6), Ui.column(820, 6)]
	for c in sides:
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cols.add_child(c)
	var rows := Rules.TABLE.filter(func(r: Array) -> bool: return r[Rules.GROUP] in groups)
	var half := (rows.size() + groups.size()) * 0.5
	var done := 0.0
	for g: String in groups:
		var own := rows.filter(func(r: Array) -> bool: return r[Rules.GROUP] == g)
		if groups.size() == 1:
			for i in own.size(): sides[0 if i < ceili(own.size() * 0.5) else 1].add_child(rule(own[i]))
			return
		var side := sides[0 if done + (own.size() + 1) * 0.5 <= half else 1]
		done += own.size() + 1
		side.add_child(Ui.head(g))
		for r: Array in own: side.add_child(rule(r))
