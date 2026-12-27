class_name Page
extends VBoxContainer
## Страница подготовки к бою. Собирается один раз в build(). После каждой правки touch() перекрашивает ряды и подписи,
## сама страница остаётся на месте, поэтому ничего не мигает и прокрутка не сбивается.

var duel: Duel
var menu: Menu
var _paints: Array[Callable] = []

func setup(d: Duel, m: Menu) -> void:
	duel = d
	menu = m
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 10)
	build()

func build() -> void: pass

## p красит что-нибудь по тому, что выбрано сейчас: один раз сразу и потом после каждой правки.
func watch(p: Callable) -> void:
	_paints.append(p)
	p.call()

func touch() -> void: for p in _paints: p.call()

## Ряд вариантов, все видны сразу. now() говорит, какой выбран, on(i) выбирает другой. mark: какой предлагаю я, он подчёркнут.
## most() говорит, какой вариант последний из доступных.
func choice(title: String, names: Array, now: Callable, on: Callable, mark := -1, wide := 286, most := Callable()) -> Control:
	var h := Ui.line(6)
	if wide > 0:
		var l := Look.label(title, 23)
		l.custom_minimum_size.x = wide
		h.add_child(l)
	var all: Array[Button] = []
	for i in names.size():
		var b := Button.new()
		b.text = names[i]
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(40, 40)
		b.clip_text = true
		b.add_theme_font_size_override("font_size", 21)
		b.pressed.connect(func() -> void:
			Sfx.ui("click")
			on.call(i)
			touch())
		h.add_child(b)
		all.append(b)
	watch(func() -> void:
		var at: int = now.call()
		for i in all.size():
			Ui.paint(all[i], i == at, Look.MANA if i == 0 or mark < 0 else Look.FIRE, i == mark)
			all[i].disabled = most.is_valid() and i > int(most.call()))
	return h

## Одна строка из Rules.TABLE. then зовут после каждой перемены.
func rule(r: Array, wide := 286, then := Callable()) -> Control:
	var id: String = r[Rules.ID]
	return choice(r[Rules.TITLE], (r[Rules.VARIANTS] as Array).map(func(q: Array) -> String: return q[0]),
		func() -> int: return Rules.chosen[id],
		func(i: int) -> void:
			Rules.pick(id, i)
			Settings.save_rules()
			if then.is_valid(): then.call(),
		r[Rules.ADVICE], wide)

## Бой уже идёт, и то, что здесь поменяли, начнётся только со следующего.
func waits() -> bool: return duel.state != Duel.State.TITLE and not duel.training
