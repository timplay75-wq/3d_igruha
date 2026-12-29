class_name BookTabs
extends PanelContainer
## Верхний ряд меню персонажа: вкладки «Персонаж», «Карта», «Древо навыков» и «Закрыть». Один и тот же на всех трёх страницах.

const ALL: Array[String] = ["hero", "chart", "tree"]                        ## и страница в Menu.SCREENS, и действие в Settings

## Клавишу какой вкладки нажали. Пусто: никакой.
static func asked(e: InputEvent) -> String:
	for id in ALL: if e.is_action_pressed(id): return id
	return ""

func setup(here: String, turn: Callable, done: Callable) -> BookTabs:
	var box := Look.box(Color(0.06, 0.08, 0.12), Color.TRANSPARENT, 0, 0, 10)
	box.border_width_bottom = 1
	box.border_color = Look.LINE
	box.content_margin_left = 70
	box.content_margin_right = 70
	add_theme_stylebox_override("panel", box)
	var h := Ui.line(56)
	add_child(h)
	for id in ALL: h.add_child(_tab(id, id == here, turn))
	h.add_child(Ui.rest())
	var x := Ui.button("Закрыть", done, Vector2(180, 54))
	x.focus_mode = Control.FOCUS_NONE
	h.add_child(x)
	return self

func _tab(id: String, here: bool, turn: Callable) -> Control:
	var row := Ui.line(12)
	row.add_child(Ui.cap(Settings.hint(id), 22, 38))
	var b := Ui.button(Menu.SCREENS[id][0], func() -> void: if not here: turn.call(id), Vector2(0, 58))
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", Look.TITLE)
	b.add_theme_font_size_override("font_size", 42)
	b.add_theme_color_override("font_color", Color.WHITE if here else Color(Look.DIM, 0.85))
	var line := Look.box(Color.TRANSPARENT, Look.FIRE if here else Color.TRANSPARENT, 0, 0, 2)
	line.border_width_bottom = 3
	var over := line.duplicate() as StyleBoxFlat
	if not here: over.border_color = Color(Look.PALE, 0.5)
	b.add_theme_stylebox_override("normal", line)
	for st: String in ["hover", "pressed"]: b.add_theme_stylebox_override(st, over)
	row.add_child(b)
	return row
