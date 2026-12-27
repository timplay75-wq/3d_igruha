extends Page
## Магия: пять клавиш вверху, под ними все скиллы по стихиям, сбоку готовые наборы и вход в правила магии.

static var _slot := 0                 ## на какую клавишу сейчас ставим скилл
var _cards := {}                      ## id скилла: его карточка
var _over := ""                       ## на какой скилл наведена мышь

func build() -> void:
	add_child(Ui.note("Нажми на клавишу, потом на скилл. Или наведи мышь на скилл и нажми саму клавишу. Если он уже стоял на другой, они поменяются.", 21))
	var both := Ui.line(40)
	both.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(both)
	var left := Ui.column(1330, 12)
	both.add_child(left)
	var keys := Ui.line(12)
	left.add_child(keys)
	for i in Kit.KEYS.size(): keys.add_child(_place(i))
	left.add_child(_about())
	var by := {}                                    # стихия: её скиллы
	for id: String in Kit.SKILLS: (by.get_or_add(Kit.SKILLS[id][Kit.SCHOOL], []) as Array).append(id)
	var most := 0
	for s: String in by: most = maxi(most, (by[s] as Array).size())
	var cols := Ui.line(12)
	for s: String in by:
		var c := Ui.column(0, 6)
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var h := Look.label(s.capitalize(), 25, Look.BOLD, Kit.color(by[s][0]))
		c.add_child(h)
		for id: String in by[s]: c.add_child(_card(id, 66 if most <= 8 else 54))
		cols.add_child(c)
	left.add_child(Ui.scroll(cols))
	both.add_child(_side())

func _side() -> Control:
	var v := Ui.column(370, 8)
	v.add_child(Ui.head("Готовые наборы"))
	for i in Kit.READY.size():
		var in_ := Ui.column(0, 4)
		in_.add_child(Look.label(Kit.READY[i][0], 24, Look.BOLD, Color.WHITE))
		var pics := Ui.line(8)
		for id: String in Kit.READY[i][1]: pics.add_child(Ui.icon(id, 38))
		in_.add_child(pics)
		var b := Ui.tile(Vector2(370, 96), in_, func() -> void:
			Kit.slots.assign(Kit.READY[i][1])
			_save())
		v.add_child(b)
		watch(func() -> void: Ui.tint(b, Look.MANA, Kit.ready_one() == i, 0.22 if Kit.ready_one() == i else 0.0))
	v.add_child(Ui.gap(16))
	v.add_child(Ui.head("Как всё работает"))
	v.add_child(Ui.note("Заряд, скорость, урон, что с чем встречается в воздухе."))
	v.add_child(Ui.button("Правила магии", menu.open.bind("rules"), Vector2(370, 60)))
	return v

## Место под скилл: клавиша, значок и название. Выбранное обведено.
func _place(i: int) -> Control:
	var h := Ui.line(12)
	h.add_child(Ui.cap(Settings.hint(Kit.KEYS[i])))
	var pic := Ui.icon("", 54)
	h.add_child(pic)
	var l := Look.label("", 25, Look.BOLD, Color.WHITE)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(l)
	var b := Ui.tile(Vector2(256, 98), h, func() -> void:
		_slot = i
		touch())
	watch(func() -> void:
		var id := Kit.slots[i]
		pic.texture = Ui.art(id)
		l.text = Kit.SKILLS[id][Kit.TITLE]
		Ui.tint(b, Kit.color(id), i == _slot, 0.34 if i == _slot else 0.16))
	return b

## Строка о скилле под мышью, а без мыши о том, что стоит на выбранной клавише.
func _about() -> Control:
	var h := Ui.line(16)
	h.custom_minimum_size.y = 44
	var name_ := Look.label("", 27, Look.BOLD, Color.WHITE)
	var price := Look.label("", 23)
	var text := Look.label("", 23, null, Look.PALE)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.clip_text = true
	for l: Label in [name_, price, text]:
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(l)
	watch(func() -> void:
		var id := _over if _over != "" else Kit.slots[_slot]
		name_.text = Kit.SKILLS[id][Kit.TITLE]
		price.text = Kit.cost(id)
		price.add_theme_color_override("font_color", Kit.color(id))
		text.text = Kit.SKILLS[id][Kit.NOTE])
	return h

## Карточка скилла. Нажал, и он встал на выбранную клавишу.
func _card(id: String, tall: float) -> Control:
	var h := Ui.line(12)
	h.add_child(Ui.icon(id, tall - 16))
	var v := Ui.column(0, -4)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var name_ := Look.label(Kit.SKILLS[id][Kit.TITLE], 23, Look.BOLD, Color.WHITE)
	name_.clip_text = true
	v.add_child(name_)
	var price := Look.label(Kit.cost(id), 18, null, Kit.color(id))
	price.clip_text = true
	v.add_child(price)
	h.add_child(v)
	var k := Ui.cap("", 21, 38)
	h.add_child(k)
	var b := Ui.tile(Vector2(0, tall), h, func() -> void: _put(_slot, id), 8)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.mouse_entered.connect(func() -> void:
		_over = id
		touch())
	b.mouse_exited.connect(func() -> void:
		if _over == id: _over = ""
		touch())
	_cards[id] = b
	watch(func() -> void:
		var at := Kit.slots.find(id)
		k.visible = at >= 0
		if at >= 0: k.text = Settings.hint(Kit.KEYS[at])
		Ui.tint(b, Kit.color(id), at >= 0, 0.16 if at >= 0 else 0.0))
	return b

func _put(place: int, id: String) -> void:
	Kit.put(place, id)
	_save()

func _save() -> void:
	Settings.save_kit()
	touch()

## Мышь над скиллом, нажата клавиша места: ставим его прямо туда.
func _input(e: InputEvent) -> void:
	if e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT: return
	for i in Kit.KEYS.size():
		if not e.is_action_pressed(Kit.KEYS[i]): continue
		for id: String in _cards:
			var card := _cards[id] as Control
			if not card.get_global_rect().has_point(card.get_global_mouse_position()): continue
			get_viewport().set_input_as_handled()
			Sfx.ui("click")
			_put(i, id)
			return
