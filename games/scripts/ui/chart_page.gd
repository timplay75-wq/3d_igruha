extends Control
## Вкладка «Карта». Самой большой карты ещё нет: мир пока мал, хватает мини-карты.

signal done
signal turned(id: String)

func setup(_d: Duel) -> void: pass

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = Look.theme()
	var back := ColorRect.new()
	back.color = Look.INK
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	var v := Ui.column(0, 0)
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(v)
	v.add_child(BookTabs.new().setup("chart", turned.emit, done.emit))
	var mid := Ui.column(0, 10)
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(mid)
	for l: Label in [Look.label("Карта", 88, Look.TITLE), Look.label("Появится, когда мир станет больше. Пока дорогу показывает мини-карта.", 28, null, Look.DIM)]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mid.add_child(l)

func _input(e: InputEvent) -> void:
	if not e.is_pressed() or e.is_echo(): return
	var to := BookTabs.asked(e)
	if to == "" and not (e is InputEventKey and (e as InputEventKey).keycode == KEY_ESCAPE): return
	get_viewport().set_input_as_handled()
	if to in ["", "chart"]: done.emit()
	else: turned.emit(to)
