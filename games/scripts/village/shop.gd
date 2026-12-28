class_name Shop
extends Control
## Лавка: слева полки, посередине вещи с ценой, справа герой, на котором выбранную вещь сразу видно, и кнопки купить, надеть, продать.
## Список вещей общий с гардеробом (Wardrobe.THINGS), деньги и купленное хранит Purse.

signal left

const FLASK := "flask"                ## единственный товар не из гардероба
const GOLD := Color(1.0, 0.82, 0.42)

var duel: Duel
var _shelf := "potions"
var _pick := ""                       ## выбранный товар
var _stage: HeroStage
var _tabs := Ui.column(250, 8)
var _list := Ui.column(0, 8)
var _info := Ui.column(0, 6)
var _coins := Look.label("", 40, Look.BOLD, GOLD)
var _title := Look.label("", 60, Look.TITLE)

func setup(d: Duel) -> void:
	duel = d
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = Look.theme()
	visible = false
	var back := ColorRect.new()
	back.color = Color(Look.INK, 0.97)
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	for q: Array in [["left", 70], ["right", 70], ["top", 36], ["bottom", 40]]: m.add_theme_constant_override("margin_" + q[0], q[1])
	add_child(m)
	var v := Ui.column(0, 24)
	m.add_child(v)
	var top := Ui.line(14)
	v.add_child(top)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_title)
	top.add_child(Ui.icon("coin", 42))
	_coins.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(_coins)
	top.add_child(Ui.button("Закрыть", func() -> void: left_now(), Vector2(200, 54)))
	(top.get_child(-1) as Button).focus_mode = Control.FOCUS_NONE
	var h := Ui.line(28)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(h)
	h.add_child(_tabs)
	var mid := Ui.scroll(_list)
	h.add_child(mid)
	var side := Ui.column(620, 18)
	side.name = "Side"
	h.add_child(side)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Look.box(Color(0.06, 0.08, 0.12), Look.LINE, 1, 8, 24))
	p.custom_minimum_size.y = 270
	p.add_child(_info)
	side.add_child(p)

func open() -> void:
	visible = true
	_title.text = "Лавка"
	# герой на подставке живёт, только пока лавка открыта
	_stage = HeroStage.new()
	var side := find_child("Side", true, false)
	side.add_child(_stage)
	side.move_child(_stage, 0)
	_choose(_shelf, FLASK if _shelf == "potions" else "")

func close() -> void:
	visible = false
	if _stage: _stage.queue_free()
	_stage = null

func left_now() -> void:
	close()
	left.emit()

func _input(e: InputEvent) -> void:
	if not visible or not e is InputEventKey or not e.pressed or e.is_echo(): return
	if (e as InputEventKey).keycode == KEY_ESCAPE: get_viewport().set_input_as_handled(); left_now()

# ------------------------------------------------------------ полки
func _choose(shelf: String, pick := "") -> void:
	_shelf = shelf
	_pick = pick
	refresh()

func _wares() -> Array:
	if _shelf == "potions": return [FLASK]
	return Wardrobe.of(_shelf)

func refresh() -> void:
	_coins.text = str(Purse.coins)
	for box: Control in [_tabs, _list, _info]: for c in box.get_children(): box.remove_child(c); c.queue_free()
	var shelves := {potions = "Зелья"}
	shelves.merge(Wardrobe.PLACES)
	shelves.erase("look")
	for id: String in shelves:
		var b := Ui.button(shelves[id], _choose.bind(id, FLASK if id == "potions" else ""), Vector2(250, 62))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.focus_mode = Control.FOCUS_NONE
		Ui.paint(b, id == _shelf)
		for st: String in ["normal", "hover", "pressed"]: (b.get_theme_stylebox(st) as StyleBoxFlat).content_margin_left = 18
		_tabs.add_child(b)
	for id: String in _wares(): _list.add_child(_ware(id))
	_details()
	_try_on()

## Свойство вещи словами. Пока вещь только для вида, вместо него её описание.
static func perk(id: String) -> String:
	var all: Script = Wardrobe as Script
	var s := str(all.call("perk", id)) if all.has_method("perk") else ""
	return s if s != "" else Wardrobe.THINGS[id].note

func _name(id: String) -> String: return "Лишняя склянка" if id == FLASK else Wardrobe.THINGS[id].title
func _price(id: String) -> int: return Purse.flask_price() if id == FLASK else Purse.price(id)
func _worn(id: String) -> bool: return id != FLASK and Wardrobe.worn.get(_shelf, "") == id
func _full(id: String) -> bool: return Purse.flasks >= Purse.FLASKS if id == FLASK else Purse.has(id)

func _ware(id: String) -> Button:
	var h := Ui.line(16)
	if id == FLASK: h.add_child(Ui.icon("potion", 54))
	var v := Ui.column(0, 0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	v.add_child(Look.label(_name(id), 27, Look.BOLD))
	var note := Ui.note("Ещё одно зелье на каждый бой" if id == FLASK else perk(id), 21)
	v.add_child(note)
	if _full(id): h.add_child(Look.label("Больше нет" if id == FLASK else "Надето" if _worn(id) else "Куплено", 24, Look.BOLD, Look.HEAL if _worn(id) else Look.DIM))
	else:
		h.add_child(Look.label(str(_price(id)), 30, Look.BOLD, GOLD if _price(id) <= Purse.coins else Color(1.0, 0.5, 0.45)))
		h.add_child(Ui.icon("coin", 30))
	for c: Control in h.get_children(): c.mouse_filter = Control.MOUSE_FILTER_IGNORE; if c is Label: c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for c: Control in v.get_children(): c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var b := Ui.tile(Vector2(0, 92), h, _choose.bind(_shelf, id), 14)
	b.name = id
	Ui.tint(b, Look.MANA, id == _pick, 0.22 if id == _pick else 0.0)
	return b

# ------------------------------------------------------------ выбранное
func _details() -> void:
	if _pick == "":
		_info.add_child(Look.label("Выбери вещь", 32, Look.BOLD))
		_info.add_child(Ui.note("Она сразу появится на герое, купить можно после примерки. Героя можно крутить мышью.", 24))
		return
	_info.add_child(Look.label(_name(_pick), 34, Look.BOLD))
	if _pick == FLASK: _info.add_child(Ui.note("Навсегда добавляет одно зелье на бой. Сейчас их %d, у торговца осталось %d." % [Balance.POTIONS + Purse.flasks, Purse.FLASKS - Purse.flasks], 24))
	else: _info.add_child(Ui.note(perk(_pick), 24))
	_info.add_child(Ui.rest())
	var row := Ui.line(12)
	_info.add_child(row)
	if not _full(_pick):
		var lack := _price(_pick) - Purse.coins
		var b := Ui.button("Купить за %d" % _price(_pick) if lack <= 0 else "Не хватает: " + Purse.words(lack), _buy, Vector2(340, 58))
		b.disabled = lack > 0
		row.add_child(b)
	elif _pick != FLASK:
		row.add_child(Ui.button("Снять" if _worn(_pick) else "Надеть", _put_on.bind(not _worn(_pick)), Vector2(220, 58)))
		row.add_child(Ui.button("Продать за %d" % Purse.back(_pick), _sell, Vector2(260, 58)))
	for b in row.get_children(): (b as Button).focus_mode = Control.FOCUS_NONE

func _buy() -> void:
	if _pick == FLASK:
		if not Purse.buy_flask(): return
		duel.hero.potions_max = Balance.POTIONS + Purse.flasks
		duel.hero.potions = duel.hero.potions_max
		Sfx.flat("coins")
		refresh()
	elif Purse.buy(_pick):
		Sfx.flat("coins")
		_put_on(true)

func _sell() -> void:
	var was := _worn(_pick)
	if not Purse.sell(_pick): return
	Sfx.flat("coins")
	if was: _put_on(false)
	else: refresh()

func _put_on(yes: bool) -> void:
	if yes: Wardrobe.put(_pick)
	else: Wardrobe.take(_shelf)
	# со снаряжением, которое что-то даёт, герой пересчитывает и силы, не только вид
	if duel.hero.has_method("equip"): duel.hero.call("equip")
	elif duel.hero.visual(): duel.hero.visual().wear()
	refresh()

## На подставке герой уже в выбранной вещи, хотя она ещё не куплена.
func _try_on() -> void:
	if _stage == null or _stage.hero.visual() == null: return
	var was := Wardrobe.worn
	Wardrobe.worn = was.duplicate()
	if _pick != "" and _pick != FLASK: Wardrobe.worn[_shelf] = _pick
	_stage.hero.visual().wear()
	Wardrobe.worn = was
