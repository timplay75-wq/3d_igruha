class_name Look
## Общий вид интерфейса: шрифты, цвета, заготовки панелей.

const TITLE := preload("res://assets/fonts/Forum-Regular.ttf")
static var BOLD: Font = _even(preload("res://assets/fonts/AlegreyaSans-Bold.ttf"))
static var TEXT: Font = _even(preload("res://assets/fonts/AlegreyaSans-Medium.ttf"))

const INK := Color(0.055, 0.07, 0.10)
const PANEL := Color(0.06, 0.08, 0.12, 0.80)
const LINE := Color(0.33, 0.43, 0.56, 0.55)
const PALE := Color(0.90, 0.94, 0.98)
const DIM := Color(0.62, 0.69, 0.78)
const HP := Color(0.86, 0.22, 0.20)
const POISON := Color(0.45, 0.72, 0.20)      ## здоровье, пока отравлен
const HP_OLD := Color(0.98, 0.78, 0.62)
const MANA := Color(0.25, 0.66, 1.0)
const XP := Color(0.74, 0.56, 1.0)
const MANA_FOE := Color(0.70, 0.42, 1.0)
const FIRE := Color(1.0, 0.55, 0.20)
const WIND := Color(0.50, 0.92, 0.76)
const ICE := Color(0.62, 0.86, 1.0)
const HEAL := Color(0.55, 0.90, 0.42)

## Цифры одного роста: по умолчанию в этом шрифте они старинные, и 1 похожа на букву.
static func _even(f: Font) -> Font:
	var v := FontVariation.new()
	v.base_font = f
	v.opentype_features = {TextServerManager.get_primary_interface().name_to_tag("lnum"): 1, TextServerManager.get_primary_interface().name_to_tag("tnum"): 1}
	v.spacing_space = 3                                                # пробел в нём слишком узкий
	return v

static func box(bg: Color, border := Color.TRANSPARENT, width := 0, radius := 6, pad := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(pad)
	return s

static func theme() -> Theme:
	var t := Theme.new()
	t.default_font = TEXT
	t.default_font_size = 26
	t.set_color("font_color", "Label", PALE)
	for k: String in ["Button", "OptionButton"]:
		t.set_font("font", k, BOLD)
		t.set_font_size("font_size", k, 28)
		t.set_color("font_color", k, PALE)
		t.set_color("font_hover_color", k, Color.WHITE)
		t.set_color("font_focus_color", k, Color.WHITE)
		t.set_color("font_pressed_color", k, FIRE)
		t.set_color("font_disabled_color", k, Color(DIM, 0.45))
		t.set_stylebox("normal", k, box(Color(0.10, 0.13, 0.19, 0.85), LINE, 1, 5, 12))
		t.set_stylebox("hover", k, box(Color(0.15, 0.22, 0.33, 0.95), MANA, 2, 5, 12))
		t.set_stylebox("focus", k, box(Color(0, 0, 0, 0), MANA, 2, 5, 12))
		t.set_stylebox("pressed", k, box(Color(0.20, 0.13, 0.09, 0.95), FIRE, 2, 5, 12))
		t.set_stylebox("disabled", k, box(Color(0.08, 0.10, 0.14, 0.6), Color(LINE, 0.2), 1, 5, 12))
	t.set_stylebox("slider", "HSlider", box(Color(0.18, 0.23, 0.31), Color.TRANSPARENT, 0, 4, 4))
	t.set_stylebox("grabber_area", "HSlider", box(Color(MANA, 0.8), Color.TRANSPARENT, 0, 4, 4))
	t.set_stylebox("grabber_area_highlight", "HSlider", box(MANA, Color.TRANSPARENT, 0, 4, 4))
	return t

static func label(text: String, size := 26, font: Font = null, color := PALE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	if font: l.add_theme_font_override("font", font)
	l.add_theme_color_override("font_color", color)
	return l
