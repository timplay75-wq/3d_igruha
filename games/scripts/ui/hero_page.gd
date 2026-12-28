class_name HeroPage
extends Control
## Страница «Персонаж»: герой, места под вещи, характеристики, скиллы на клавишах. Вещи лежат в Wardrobe.

signal done                           ## пора закрывать: «Назад» или Esc

const LEFT: Array[String] = ["head", "shoulders", "body", "right"]
const RIGHT: Array[String] = ["look", "back", "wrists", "left"]
const TURN := 0.011                   ## радиан на точку экрана

var duel: Duel
var hero: Mage                        ## второй экземпляр героя, только для картинки
var _place := ""                      ## какое место открыто
var _slots := {}                      ## место: его кнопка
var _side: VBoxContainer
var _scroll: ScrollContainer          ## список вещей: длинный прокручивается
var _listed := ""                     ## чей он
var _turning := false
var _idle := 0.0                      ## сколько героя не трогали

func setup(d: Duel) -> void:
	duel = d
	if _side: _refresh()                 # числа страница берёт у героя, без него их нет

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = Look.theme()
	var back_ := ColorRect.new()
	back_.color = Look.INK
	back_.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(back_)
	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	for q: Array in [["left", 70], ["right", 70], ["top", 36], ["bottom", 40]]: m.add_theme_constant_override("margin_" + q[0], q[1])
	add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 22)
	m.add_child(v)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	v.add_child(top)
	var name_ := Look.label("Персонаж", 60, Look.TITLE)
	name_.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(name_)
	top.add_child(_button("Назад", done.emit, Vector2(180, 54)))
	var h := HBoxContainer.new()
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	h.add_theme_constant_override("separation", 24)
	v.add_child(h)
	h.add_child(_places(LEFT))
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.add_theme_constant_override("separation", 18)
	h.add_child(mid)
	mid.add_child(_stage())
	mid.add_child(_skills())
	h.add_child(_places(RIGHT))
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Look.box(Color(0.06, 0.08, 0.12), Look.LINE, 1, 8, 26))
	h.add_child(p)
	_side = VBoxContainer.new()
	_side.custom_minimum_size.x = 440
	_side.add_theme_constant_override("separation", 10)
	p.add_child(_side)
	if duel: _refresh()

func _button(text: String, on: Callable, least := Vector2(0, 46)) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = least
	b.add_theme_font_size_override("font_size", 25)
	b.pressed.connect(func() -> void: Sfx.ui("click"); on.call())
	b.mouse_entered.connect(func() -> void: Sfx.ui("hover"))
	return b

func _label(text: String, px := 22, c := Look.DIM, font: Font = null) -> Label:
	var l := Look.label(text, px, font, c)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

# ================================================================ места под вещи
func _places(ids: Array[String]) -> Control:
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 16)
	for id in ids:
		if not Wardrobe.PLACES.has(id): continue
		var b := _button("", _open.bind(id), Vector2(280, 104))
		var in_ := VBoxContainer.new()
		in_.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 14)
		in_.alignment = BoxContainer.ALIGNMENT_CENTER
		in_.add_theme_constant_override("separation", 2)
		in_.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(in_)
		in_.add_child(_label(Wardrobe.PLACES[id], 21))
		in_.add_child(_label("", 25, Look.PALE, Look.BOLD))
		_slots[id] = b
		v.add_child(b)
	return v

func _open(id: String) -> void:
	_place = "" if _place == id else id
	_refresh()

func _wear(id: String) -> void:
	if id == "": Wardrobe.take(_place)
	else: Wardrobe.put(id)
	for m: Mage in [hero, duel.hero]: m.equip()
	_refresh()

func _refresh() -> void:
	for id: String in _slots:
		var b: Button = _slots[id]
		var on := id == _place
		var full := Wardrobe.worn.has(id)
		var name_: Label = b.get_child(0).get_child(1)
		name_.text = Wardrobe.THINGS[Wardrobe.worn[id]].title if full else "пусто"
		name_.add_theme_color_override("font_color", Look.PALE if full else Color(Look.DIM, 0.55))
		b.add_theme_stylebox_override("normal", Look.box(Color(Look.MANA, 0.22) if on else Color(0.10, 0.13, 0.19), Look.MANA if on else Look.LINE, 2 if on else 1, 7))
	var at := _scroll.scroll_vertical if is_instance_valid(_scroll) and _listed == _place else 0
	for c in _side.get_children(): _side.remove_child(c); c.queue_free()
	_listed = _place
	if _place == "": _stats()
	else: _things(at)

## Что можно надеть на открытое место.
## at: докуда список был прокручен, чтобы после щелчка он не прыгал в начало.
func _things(at: int) -> void:
	_side.add_child(_label(Wardrobe.PLACES[_place], 34, Look.PALE, Look.BOLD))
	var all := Wardrobe.of(_place)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 10)
	if all.is_empty():
		_side.add_child(_label("Вещей для этого места пока нет.", 24))
	else:
		if all.all(func(id: String) -> bool: return Wardrobe.perk(id) == ""): _side.add_child(_label("Только для вида, на бой не влияет.", 22))
		for id: String in all + ([""] if _place != "look" else []):         # облик не снять, только сменить
			var on: bool = Wardrobe.worn.get(_place, "") == id
			var tells := "" if id == "" else Wardrobe.perk(id) if Wardrobe.perk(id) != "" else str(Wardrobe.THINGS[id].note)
			var b := _button("", _wear.bind(id), Vector2(0, 58 if id == "" else 52 + 27 * _lines(tells)))
			b.add_theme_stylebox_override("normal", Look.box(Color(Look.MANA, 0.22) if on else Color(0.10, 0.13, 0.19), Look.MANA if on else Look.LINE, 2 if on else 1, 7))
			var in_ := VBoxContainer.new()
			in_.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 12)
			in_.alignment = BoxContainer.ALIGNMENT_CENTER
			in_.add_theme_constant_override("separation", 0)
			in_.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(in_)
			in_.add_child(_label(Wardrobe.THINGS[id].title if id != "" else "Ничего", 26, Look.PALE, Look.BOLD))
			if id != "": in_.add_child(_label(tells, 21))
			list.add_child(b)
	_scroll = Ui.scroll(list)
	_side.add_child(_scroll)
	_side.add_child(_button("К характеристикам", _open.bind(_place)))
	_scroll.set_deferred("scroll_vertical", at)

static func _lines(t: String) -> int: return maxi(1, roundi(Look.TEXT.get_multiline_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, 400.0, 21).y / Look.TEXT.get_height(21)))

## Числа вместе с вещами. Что вещи изменили, горит зелёным.
func _stats() -> void:
	_side.add_child(_label("Характеристики", 34, Look.PALE, Look.BOLD))
	var g := duel.hero.gear
	var w := g.weapon
	var hot := func(on: bool, c: Color) -> Color: return Look.HEAL if on else c
	var rows := [
		["Здоровье", _num(duel.hero.hp_max), hot.call(g.hp > 0.0, Look.HP)],
		["Мана", _num(duel.hero.mana_max()), hot.call(g.mana > 0.0, Look.MANA)],
		["Возврат маны", "%s в секунду" % _num(Balance.MANA_REGEN * (1.0 + g.regen)), hot.call(g.regen > 0.0, Look.MANA)],
		["Скорость", "%s м/с" % _num(Balance.SPEED * (1.0 + g.speed)), Look.HP if g.speed < 0.0 else hot.call(g.speed > 0.0, Look.PALE)],
		["Рывок", "%d по %s м" % [duel.hero.dash_max(), _num(duel.hero.dash_far())], hot.call(g.dashes + g.dash_far > 0.0, Look.PALE)],
		["Возврат рывка", "%s с" % _num(Balance.DASH_RECHARGE / (1.0 + g.dash_back)), hot.call(g.dash_back > 0.0, Look.PALE)],
		["Удары", ", ".join([0, 1, 2].map(func(i: int) -> String: return _num(w.bite(i) * (1.0 + g.hits)))), hot.call(not w.fists() or g.hits > 0.0, Look.PALE)],
		["Зелья", "%d, лечат по %s" % [duel.hero.potions_max, _num(Balance.POTION_HEAL * (1.0 + g.potion))], Look.HEAL],
	]
	# остальное, чего у голого героя нет
	var more := {}
	for place: String in Wardrobe.worn:
		var gives: Dictionary = Wardrobe.THINGS[Wardrobe.worn[place]].get("gives", {})
		for k: String in gives: if not k in ["hp", "mana", "regen", "speed", "dashes", "dash_far", "dash_back", "hits", "potion", "potions"]: more[k] = g.get(k)
	for r: Array in rows:
		var h := HBoxContainer.new()
		var l := Look.label(r[0], 25, null, Look.DIM)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(l)
		h.add_child(Look.label(r[1], 26, Look.BOLD, r[2]))
		_side.add_child(h)
	if Balance.GEAR: for k: String in more: _side.add_child(_label(Gear.words({k: more[k]}), 23, Look.HEAL))
	else: _side.add_child(_label("Вещи сейчас только для вида: так выбрано в правилах, раздел «Стиль».", 22))
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_side.add_child(gap)
	_side.add_child(_label("Щёлкни по месту рядом с героем, чтобы сменить вещь. Героя можно крутить мышью."))

static func _num(x: float) -> String: return Wardrobe.num(x)

# ================================================================ герой
func _stage() -> Control:
	var box := SubViewportContainer.new()
	box.stretch = true
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.mouse_default_cursor_shape = Control.CURSOR_DRAG
	box.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT: _turning = e.pressed
		elif e is InputEventMouseMotion and _turning: hero.yaw += e.relative.x * TURN; _idle = 0.0)
	var view := SubViewport.new()
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_4X
	view.handle_input_locally = false
	box.add_child(view)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.045, 0.06, 0.09)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.63, 0.80)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_hdr_threshold = 1.1
	var world := WorldEnvironment.new()
	world.environment = env
	view.add_child(world)
	for q: Array in [[Vector3(-32, 34, 0), Color(1.0, 0.94, 0.86), 1.15, true], [Vector3(-18, -140, 0), Color(0.45, 0.65, 1.0), 1.1, false]]:
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = q[0]
		sun.light_color = q[1]
		sun.light_energy = q[2]
		sun.shadow_enabled = q[3]
		view.add_child(sun)
	var floor_ := MeshInstance3D.new()
	var disk := CylinderMesh.new()
	disk.top_radius = 0.78
	disk.bottom_radius = 0.83
	disk.height = 0.10
	disk.radial_segments = 48
	floor_.mesh = disk
	floor_.position.y = -0.05
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.20, 0.24, 0.31)
	stone.roughness = 0.95
	floor_.material_override = stone
	view.add_child(floor_)
	hero = (load("res://scenes/mage_hero.tscn") as PackedScene).instantiate()
	hero.get_node("Sound").free()
	hero.yaw = 0.35
	hero.ready.connect(func() -> void:                                # на поле боя его нет, и ходить ему незачем
		hero.remove_from_group("fighters")
		hero.set_physics_process(false))
	view.add_child(hero)
	var cam := Camera3D.new()
	cam.fov = 30.0
	view.add_child(cam)
	cam.look_at_from_position(Vector3(0, 1.35, 4.35), Vector3(0, 0.96, 0))
	return box

func _process(dt: float) -> void:
	# постоял, и медленно поворачивается обратно лицом
	_idle += dt
	if not _turning and _idle > 4.0: hero.yaw = lerp_angle(hero.yaw, 0.35, 1.0 - exp(-1.5 * dt))

# ================================================================ скиллы
func _skills() -> Control:
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 10)
	for i in Kit.slots.size():
		var id := Kit.slots[i]
		var c := Kit.color(id)
		var p := PanelContainer.new()
		p.custom_minimum_size = Vector2(118, 132)
		p.add_theme_stylebox_override("panel", Look.box(Color(0.09, 0.12, 0.18).lerp(c, 0.12), Color(c, 0.6), 1, 7, 8))
		var v := VBoxContainer.new()
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_theme_constant_override("separation", 2)
		p.add_child(v)
		var t := TextureRect.new()
		t.texture = load("res://assets/icons/%s.svg" % id)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		t.custom_minimum_size = Vector2(48, 48)
		v.add_child(t)
		for q: Array in [[Kit.SKILLS[id][Kit.TITLE], 19, Look.PALE], [Settings.hint(Kit.KEYS[i]), 20, Look.DIM]]:
			var l := Look.label(q[0], q[1], Look.BOLD, q[2])
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			v.add_child(l)
		h.add_child(p)
	return h

func _input(e: InputEvent) -> void:
	if not e is InputEventKey or not e.pressed or e.is_echo(): return
	var esc := (e as InputEventKey).keycode == KEY_ESCAPE
	if not esc and not e.is_action_pressed("hero"): return
	get_viewport().set_input_as_handled()
	if esc and _place != "": _open(_place)
	else: done.emit()
