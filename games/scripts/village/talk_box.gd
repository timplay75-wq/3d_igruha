class_name TalkBox
extends Control
## Окно разговора внизу экрана: кто говорит, что говорит, и ответы. Ответ выбирают мышью или цифрой, Esc уходит.

signal chose(i: int)
signal left

const SPEED := 70.0                   ## букв в секунду
const WIDE := 1080.0

var _name := Look.label("", 44, Look.TITLE, Color(1.0, 0.86, 0.62))
var _text := Look.label("", 28)
var _says := Ui.column(0, 6)
var _panel := PanelContainer.new()
var _shown := 0.0

func setup() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = Look.theme()
	visible = false
	_panel.add_theme_stylebox_override("panel", Look.box(Color(0.045, 0.06, 0.09, 0.94), Look.LINE, 1, 10, 26))
	_panel.anchor_left = 0.5; _panel.anchor_right = 0.5; _panel.anchor_top = 1.0; _panel.anchor_bottom = 1.0
	_panel.offset_left = -WIDE * 0.5; _panel.offset_right = WIDE * 0.5; _panel.offset_top = -48; _panel.offset_bottom = -48
	# высота ноль: рамка всегда ровно по тексту и растёт вверх. reset_size тут нельзя, он сдвигает низ, и окно с каждой репликой ползёт к небу
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(_panel)
	var v := Ui.column(0, 8)
	_panel.add_child(v)
	v.add_child(_name)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size = Vector2(WIDE - 52, 78)
	_text.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	v.add_child(_text)
	v.add_child(Ui.gap(2))
	v.add_child(_says)

func show_line(who: String, text: String, says: Array) -> void:
	_name.text = who
	_text.text = text
	_text.visible_characters = 0
	_shown = 0.0
	for c in _says.get_children(): _says.remove_child(c); c.queue_free()
	for i in says.size():
		var h := Ui.line(16)
		h.add_child(Ui.cap(str(i + 1), 22, 38))
		var l := Look.label(says[i], 26, Look.BOLD)
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(l)
		var b := Ui.tile(Vector2(0, 52), h, func() -> void: chose.emit(i), 8)
		Ui.tint(b, Look.MANA, false, 0.0)
		_says.add_child(b)
	visible = true

func close() -> void: visible = false

func _process(dt: float) -> void:
	if not visible or _text.visible_characters < 0: return
	_shown += dt * SPEED
	_text.visible_characters = int(_shown) if _shown < _text.text.length() else -1

func _input(e: InputEvent) -> void:
	if not visible or not e is InputEventKey or not e.pressed or e.is_echo(): return
	var k := (e as InputEventKey).physical_keycode
	var i := k - KEY_1 if k >= KEY_1 and k <= KEY_9 else k - KEY_KP_1 if k >= KEY_KP_1 and k <= KEY_KP_9 else -1
	if k == KEY_ESCAPE: get_viewport().set_input_as_handled(); left.emit()
	elif i >= 0 and i < _says.get_child_count(): get_viewport().set_input_as_handled(); Sfx.ui("click"); chose.emit(i)
	elif e.is_action("use") or k == KEY_SPACE or k == KEY_ENTER: get_viewport().set_input_as_handled(); _shown = INF; _text.visible_characters = -1
