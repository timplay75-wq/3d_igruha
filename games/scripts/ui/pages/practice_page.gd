extends Page
## Тренировка: что делает враг, какой скилл повторяет маг и с какой стихией. Всё действует сразу.

const GAPS: Array[float] = [0.0, 1.0, 2.0, 4.0]

func build() -> void:
	var both := Ui.line(50)
	both.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(both)
	var left := Ui.column(690, 8)
	both.add_child(left)
	_rows(left)
	var right := Ui.column(0, 10)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	both.add_child(right)
	_skills(right)

func _rows(v: Control) -> void:
	v.add_child(Ui.head("Враги"))
	v.add_child(choice("Что делают", ["стоят", "под щитом", "уклоняются", "дерутся"], func() -> int: return duel.drill, func(i: int) -> void: duel.drill = i as AIBrain.Drill, -1, 150))
	v.add_child(choice("Здоровье", ["кончается", "не кончается"], func() -> int: return int(duel.endless_hp), func(i: int) -> void: duel.endless_hp = i == 1, -1, 150))
	v.add_child(choice("Мана", ["кончается", "не кончается"], func() -> int: return int(duel.endless_mana), func(i: int) -> void: duel.endless_mana = i == 1, -1, 150))
	v.add_child(Ui.note("Здоровье и мана так же действуют и на тебя."))
	v.add_child(Ui.head("Атаки мага"))
	v.add_child(choice("Стихия", ["обычные", "огненные", "ледяные"], func() -> int: return duel.foe_mode, func(i: int) -> void:
		duel.foe_mode = i as Mage.Mode
		_need_mage(), -1, 150))
	v.add_child(Ui.note("Огненные: его ветер горит, огонь сильнее, лёд слабее. Ледяные наоборот."))
	v.add_child(choice("Пауза", ["нет", "1 с", "2 с", "4 с"], func() -> int: return GAPS.find(duel.foe_gap), func(i: int) -> void: duel.foe_gap = GAPS[i], -1, 150))
	var about := Ui.note()
	v.add_child(about)
	watch(func() -> void:
		about.text = "Пауза между повторами скилла, выбранного справа." if duel.foe_skill == "" else "Повторяет «%s». Мана у него при этом не кончается, а если его отнесло, он вернётся на место." % Kit.SKILLS[duel.foe_skill][Kit.TITLE])

func _skills(v: Control) -> void:
	v.add_child(Ui.head("Какой скилл повторяет маг"))
	var free := Ui.tile(Vector2(0, 54), _inside("", "Никакой, решает сам", 36), _pick.bind(""), 8)
	v.add_child(free)
	watch(func() -> void: Ui.tint(free, Look.MANA, duel.foe_skill == "", 0.22 if duel.foe_skill == "" else 0.0))
	var cols := Ui.line(12)
	var by := {}                                    # стихия: столбец её скиллов
	for id: String in Lesson.skills():
		var school: String = Kit.SKILLS[id][Kit.SCHOOL]
		if not by.has(school):
			var c := Ui.column(0, 6)
			c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			c.add_child(Look.label(school.capitalize(), 25, Look.BOLD, Kit.color(id)))
			cols.add_child(c)
			by[school] = c
		(by[school] as Control).add_child(_card(id))
	v.add_child(Ui.scroll(cols))

func _card(id: String) -> Control:
	var b := Ui.tile(Vector2(0, 54), _inside(id, Kit.SKILLS[id][Kit.TITLE], 38), _pick.bind(id), 8)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	watch(func() -> void: Ui.tint(b, Kit.color(id), duel.foe_skill == id, 0.34 if duel.foe_skill == id else 0.0))
	return b

func _inside(id: String, title: String, side: float) -> Control:
	var h := Ui.line(12)
	if id != "": h.add_child(Ui.icon(id, side))
	var l := Look.label(title, 23, Look.BOLD, Color.WHITE)
	l.clip_text = true
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(l)
	return h

func _pick(id: String) -> void:
	duel.foe_skill = id
	_need_mage()
	touch()

## Выбрали, чем магу бить, а мага в отряде нет: зовём.
func _need_mage() -> void:
	if duel.foe_skill == "" and duel.foe_mode == Mage.Mode.NONE or Roster.count(Roster.MAGE) > 0: return
	if Roster.room(Roster.MAGE) <= 0: Roster.list.pop_back()
	Roster.add(Roster.MAGE, 1, Roster.school())
	duel.parade()
