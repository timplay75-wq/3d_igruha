class_name Ui
## Кирпичики, из которых собраны страницы меню: колонки, кнопки, плитки, значки.

static func column(width := 0, gap := 14) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = width
	v.add_theme_constant_override("separation", gap)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return v

static func line(gap := 14) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", gap)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return h

## Пустое место: столько точек в высоту или всё, что осталось в ряду.
static func gap(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = h
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

static func rest() -> Control:
	var c := gap(0)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return c

## Заголовок группы. Воздух у него сверху, чтобы он держался своих строк, а не чужих.
static func head(text: String) -> Label:
	var l := Look.label(text, 25, Look.BOLD, Look.FIRE)
	l.custom_minimum_size.y = 42
	l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	return l

static func note(text := "", size := 20) -> Label:
	var l := Look.label(text, size, null, Look.DIM)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_constant_override("line_spacing", -2)
	return l

static func button(text: String, on: Callable, size := Vector2(300, 54), first := false) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = size
	b.pressed.connect(func() -> void:
		Sfx.ui("click")
		on.call())
	b.mouse_entered.connect(func() -> void: Sfx.ui("hover"))
	if first: b.ready.connect(b.grab_focus)
	return b

## Строка заставки: слева название страницы, справа что там выбрано сейчас.
static func entry(text: String, now: String, on: Callable) -> Button:
	var b := button(text, on, Vector2(620, 60))
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var l := Look.label(now, 23, null, Look.DIM)
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.offset_left = 220
	l.offset_right = -18
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.clip_text = true
	b.add_child(l)
	return b

## Содержимое, которое не поместилось по высоте, прокручивается.
static func scroll(inner: Control) -> ScrollContainer:
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.add_child(inner)
	return s

## Красит один вариант из ряда: выбранный горит, предлагаемый подчёркнут.
static func paint(b: Button, lit: bool, c := Look.MANA, advised := false) -> void:
	var box := Look.box(Color(c, 0.30) if lit else Color(0.10, 0.13, 0.19, 0.85), c if lit else Look.LINE, 2 if lit else 1, 5, 4)
	if advised and not lit:
		box.border_width_bottom = 3
		box.border_color = Color(Look.FIRE, 0.6)
	b.add_theme_stylebox_override("normal", box)
	b.add_theme_stylebox_override("hover", box if lit else Look.box(Color(0.15, 0.22, 0.33, 0.95), Look.PALE, 1, 5, 4))
	b.add_theme_stylebox_override("pressed", box)
	b.add_theme_stylebox_override("disabled", Look.box(Color(0.08, 0.10, 0.14, 0.45), Color(Look.LINE, 0.16), 1, 5, 4))
	b.add_theme_color_override("font_color", Color.WHITE if lit else Look.DIM)

## Кнопка-плитка, внутри неё что угодно. Цвет задаёт tint().
static func tile(size: Vector2, inner: Control, on: Callable, pad := 12) -> Button:
	var b := Button.new()
	b.custom_minimum_size = size
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func() -> void:
		Sfx.ui("click")
		on.call())
	b.mouse_entered.connect(func() -> void: Sfx.ui("hover"))
	inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, pad)
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(inner)
	return b

## fill: насколько плитка залита цветом, lit: обведена ярко.
static func tint(b: Button, c: Color, lit: bool, fill: float) -> void:
	var back := Color(0.09, 0.12, 0.18, 0.92).lerp(Color(c, 0.92), fill)
	b.add_theme_stylebox_override("normal", Look.box(back, c if lit else Color(c, 0.28), 2 if lit else 1, 7))
	for st: String in ["hover", "pressed"]: b.add_theme_stylebox_override(st, Look.box(back.lightened(0.07), c.lightened(0.35), 2, 7))

static func icon(id: String, side: float) -> TextureRect:
	var t := TextureRect.new()
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(side, side)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if id != "": t.texture = art(id)
	return t

static func art(id: String) -> Texture2D: return load("res://assets/icons/%s.svg" % id)

## Клавиша, нарисованная как клавиша.
static func cap(text: String, size := 24, wide := 46) -> Label:
	var k := Look.label(text, size, Look.BOLD, Look.PALE)
	k.add_theme_stylebox_override("normal", Look.box(Color(0.13, 0.17, 0.24), Color(0.45, 0.56, 0.70, 0.8), 1, 5, 6))
	k.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	k.custom_minimum_size.x = wide
	k.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return k
