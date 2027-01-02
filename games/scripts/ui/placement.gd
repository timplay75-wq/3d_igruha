class_name Placement
extends Control
## Расстановка: карта сверху, врагов добавляют кнопками слева и двигают мышью. Всё записывается в Roster.list.
## На карте стоят куклы: настоящих бойцов и бой, поставленный на паузу, эта страница не трогает.
## Открыть: положить на экран, позвать setup(duel). Закрыть: queue_free(), камера и бойцы вернутся сами.

signal fight                          ## «В бой»
signal leave                          ## «Назад» или Esc

const TILT := 58.0                    ## наклон камеры, градусы
const FOV := 36.0
const SIDE := 520.0                   ## полоса слева, карта занимает остальное
const NEAR := 11.0                    ## ближе камера не подходит
const APART := 0.9                    ## ближе друг к другу враги не встают
const CLEAR := 3.0                    ## и к герою
const REACH := 30.0                   ## на сколько точек экрана можно промахнуться мимо врага
## Строки слева: вид врага и ранг, если это маг.
const ROWS := [["sword", 0], ["shield", 0], ["spear", 0], ["spear_strong", 0], ["heavy", 0], ["hammer", 0], ["archer", 0], ["marksman", 0], ["thief", 0], ["thief_strong", 0], ["goblin", 0], ["goblin_stone", 0], ["goblin_archer", 0], ["goblin_dagger", 0], ["goblin_shaman", 0], ["hobgoblin", 0], ["orc", 0], ["mage", 1], ["mage", 2], ["mage", 3]]

var duel: Duel
var board := Control.new()            ## ловит мышь и рисует метки поверх карты
var cam := Camera3D.new()
var map: Place                        ## карта, для которой расставляем
var posts: Array[Vector3] = []        ## кто где встанет, по порядку Roster.list
var dolls: Array[Fighter] = []        ## по кукле на строку Roster.list
var me: Fighter                       ## кукла героя
var picked := -1                      ## кто выбран
var held := -1                        ## кого тащат
var under := -1                       ## над кем мышь
var bad := false                      ## туда, куда тащат, поставить нельзя

var _looks: Array = []                ## чем кукла отличается от других: сменилось, значит нужна новая
var _panel := PanelContainer.new()
var _grip := Vector3.ZERO             ## за какое место взялись
var _pan := false
var _moved := 0.0
var _mid := Vector3.ZERO              ## куда смотрит камера и откуда
var _far := 40.0
var _to_mid := Vector3.ZERO           ## и куда она плавно едет
var _to_far := 40.0
var _most := 60.0
var _big_by := 1.0
var _hid: Array[Fighter] = []         ## настоящие бойцы, спрятанные на время
var _guest: Place                     ## выбранная карта, если бой стоит на паузе на другой
var _school := 0                      ## стихия для следующего мага: такая же, как у прошлого

# ================================================================ открыть и закрыть
func setup(d: Duel) -> void:
	duel = d
	_school = Settings.school
	# вместе с отступами: страница уже на экране, и одни якоря оставили бы её размером в ноль, а такую мышь не видит
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	board.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	board.gui_input.connect(_mouse)
	board.draw.connect(_draw_marks)
	board.mouse_exited.connect(func() -> void: under = -1)
	add_child(board)
	_panel.position = Vector2(36, 30)
	_panel.custom_minimum_size.x = SIDE - 60.0
	_panel.add_theme_stylebox_override("panel", Look.box(Color(Look.PANEL, 0.90), Look.LINE, 1, 8, 22))
	add_child(_panel)
	for n: CanvasItem in [duel.hud, duel.siege.marks]: n.visible = false
	cam.fov = FOV
	cam.far = 200.0
	cam.process_mode = PROCESS_MODE_ALWAYS
	cam.physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF      # иначе метки отстают от карты на кадр
	duel.add_child(cam)
	cam.current = true
	_new_map()

func _exit_tree() -> void:
	_drop()
	cam.queue_free()
	if not is_instance_valid(duel) or not duel.is_inside_tree(): return
	for m in _hid: if is_instance_valid(m): m.visible = m.is_in_group("fighters")
	duel.hud.visible = true
	duel.siege.marks.visible = duel.siege.on
	duel.camera.current = true
	_send_off()
	map.open_up(false)
	duel.parade.call_deferred()             # сразу нельзя: игру могли закрыть вместе с этой страницей

## Карту поменяли: камера смотрит на неё целиком, куклы встают заново.
func _new_map() -> void:
	_drop()
	_bring()
	map.layout = Settings.posts
	map.open_up(true)
	for m in get_tree().get_nodes_in_group("fighters"):
		if (m as Fighter).visible: _hid.append(m as Fighter); (m as Fighter).visible = false
	var box := map.bounds()
	var win := get_viewport_rect().size
	var tall := 2.0 * tan(deg_to_rad(FOV * 0.5))                    # сколько метров в высоту видно с одного метра
	_most = maxf((box.size.y * sin(deg_to_rad(TILT)) + 2.0) / tall, (box.size.x + 1.0) / (tall * (win.x - SIDE) / win.y)) * 1.04
	_to_far = _most; _far = _most
	_to_mid = Vector3(box.get_center().x, 0, box.get_center().y); _mid = _to_mid
	_aim()
	refresh()

## Обычно это карта самой дуэли. Но посреди боя выбранная карта ждёт следующего, и здесь она встаёт на время вместо нынешней.
func _bring() -> void:
	_send_off()
	if map.id != Settings.map:
		map.visible = false
		_guest = Maps.build(Settings.map)
		_guest.hero = duel.hero
		duel.add_child(_guest)
		map = _guest
	# туман рассчитан на камеру боя, с такой высоты в нём ничего не видно
	var env := (duel.get_node("WorldEnvironment") as WorldEnvironment).environment.duplicate() as Environment
	map.light_up(env, duel.get_node("Moon") as DirectionalLight3D)
	env.fog_enabled = false
	env.ambient_light_energy *= 2.0        # и темнее, чем вблизи
	cam.environment = env

func _send_off() -> void:
	map = duel.arena
	if _guest == null: return
	_guest.free()
	_guest = null
	Place.now = duel.arena
	duel.arena.visible = true
	duel.arena.light_up((duel.get_node("WorldEnvironment") as WorldEnvironment).environment, duel.get_node("Moon") as DirectionalLight3D)

func _other_map(step: int) -> void:
	var ids := Maps.camps(Maps.CAMPS[Settings.map].size) if Maps.CAMPS.has(Settings.map) else Maps.LIST.keys()   # из лагеря листаем лагеря того же размера
	await duel.choose_map(ids[posmod(ids.find(Settings.map) + step, ids.size())])
	if is_inside_tree(): _new_map()

func _drop() -> void:
	for d in dolls: d.queue_free()
	dolls.clear(); _looks.clear()
	if me: me.queue_free(); me = null
	picked = -1; held = -1; under = -1

# ================================================================ кто где стоит
static func title(q: Dictionary) -> String: return Roster.RANKS[q.level - 1] if q.kind == Roster.MAGE else Foes.LIST[q.kind].title

static func tint(q: Dictionary) -> Color:
	if q.kind == "mage": return [Look.FIRE, Look.WIND, Color(0.93, 0.80, 0.42), Look.ICE, Color(0.45, 0.78, 0.95)][q.school]
	return {sword = Color(0.78, 0.84, 0.92), shield = Color(0.45, 0.68, 0.98), heavy = Color(0.86, 0.46, 0.42), archer = Color(0.62, 0.86, 0.42),
		spear = Color(0.42, 0.78, 0.76), spear_strong = Color(0.24, 0.62, 0.62), hammer = Color(0.90, 0.56, 0.28), marksman = Color(0.92, 0.76, 0.34), thief = Color(0.70, 0.60, 0.88), thief_strong = Color(0.52, 0.80, 0.34), goblin = Color(0.36, 0.66, 0.24), goblin_shaman = Color(0.93, 0.47, 0.20), goblin_stone = Color(0.62, 0.74, 0.40), goblin_archer = Color(0.70, 0.78, 0.26), goblin_dagger = Color(0.30, 0.56, 0.36), hobgoblin = Color(0.24, 0.42, 0.20), orc = Color(0.62, 0.22, 0.20)}[q.kind]

## Можно ли поставить сюда врага i.
func ok(p: Vector3, i: int) -> bool:
	if not map.fits(p) or p.distance_to(map.hero_at) < CLEAR: return false
	for k in posts.size(): if k != i and posts[k].distance_to(p) < APART: return false
	return true

## Ближайшее к p место, куда врага i можно поставить, с точностью до сантиметра. INF: рядом такого нет.
func nearest(p: Vector3, i: int) -> Vector3:
	var cm := Vector3(0.01, 1.0, 0.01)
	p = p.snapped(cm)
	if ok(p, i): return p
	for r in range(1, 20):
		for k in 8 + r * 4:
			var a := TAU * k / (8 + r * 4)
			var q := (p + Vector3(sin(a), 0, cos(a)) * r * 0.35).snapped(cm)
			if ok(q, i): return q
	return Vector3.INF

## Привести кукол и полосу слева к тому, что лежит в Roster.list.
func refresh() -> void:
	if me == null: me = _doll("res://scenes/mage_hero.tscn")
	me.reset(map.hero_at, map.foe_at)
	posts = map.posts(Roster.list)
	for i in Roster.list.size():
		var q: Dictionary = Roster.list[i]
		var look := [q.kind, q.level, q.school, q.temper]
		if i >= dolls.size() or _looks[i] != look:
			if i < dolls.size(): dolls[i].queue_free()
			else: dolls.append(null); _looks.append(null)
			_looks[i] = look
			dolls[i] = _doll("res://scenes/mage_enemy.tscn" if q.kind == "mage" else Foes.LIST[q.kind].scene)
			if q.kind == "mage": dolls[i].visual().dress(AILevel.get_level(q.level, q.school, q.temper))
		_stand(i, posts[i])
	while dolls.size() > Roster.list.size(): dolls.pop_back().queue_free(); _looks.pop_back()
	picked = mini(picked, dolls.size() - 1)
	_fill()

func _doll(scene: String) -> Fighter:
	var f := (load(scene) as PackedScene).instantiate() as Fighter
	duel.add_child(f)
	f.set_brain(Brain.new())
	f.appear(false)                    # для боя её нет
	f.visible = true
	f.visual().process_mode = PROCESS_MODE_ALWAYS
	return f

func _stand(i: int, p: Vector3) -> void:
	dolls[i].reset(p, map.hero_at)
	dolls[i]._solid(false)
	dolls[i].visual().reset()

func add(kind: String, rank: int) -> void:
	var own := _own()
	if own: _freeze()
	if Roster.add(kind, rank, _school):
		picked = Roster.list.size() - 1
		if own:
			# место этого врага карта дала бы и так, но рядом мог встать кто-то, кого поставили руками
			posts = map.posts(Roster.list)
			var p := nearest(posts[picked], picked)
			Roster.list[picked].at = p if p != Vector3.INF else null
	_changed()

## Убрать последнего такого.
func less(kind: String, rank: int) -> void:
	for i in range(Roster.list.size() - 1, -1, -1):
		if Roster.list[i].kind == kind and (kind != "mage" or Roster.list[i].level == rank): remove(i); return

func remove(i: int) -> void:
	if _own(): _freeze()
	Roster.list.remove_at(i)
	dolls[i].queue_free(); dolls.remove_at(i); _looks.remove_at(i)
	picked = -1; under = -1
	_changed()

## Кого-то уже поставили руками.
func _own() -> bool: return Roster.list.any(func(q: Dictionary) -> bool: return q.at != null)

## Места по умолчанию зависят от числа врагов. Чтобы остальные не разбежались, записываем, кто где стоит сейчас.
func _freeze() -> void: for i in Roster.list.size(): Roster.list[i].at = posts[i]

func _defaults() -> void: for q: Dictionary in Roster.list: q.at = null

func _clear() -> void:
	Roster.list.clear()
	_drop()

func _changed() -> void:
	Settings.save_roster()
	refresh()

# ================================================================ камера
func _aim() -> void:
	var a := deg_to_rad(TILT)
	cam.look_at_from_position(_mid + Vector3(0, sin(a), cos(a)) * _far, _mid)
	# полоса слева закрывает часть экрана: середину карты сдвигаем вправо
	var win := get_viewport_rect().size
	cam.h_offset = -SIDE / win.y * _far * tan(deg_to_rad(FOV * 0.5))

func _process(dt: float) -> void:
	var k := 1.0 - exp(-12.0 * dt)
	_mid = _mid.lerp(_to_mid, k)
	_far = lerpf(_far, _to_far, k)
	_aim()
	# издалека фигурки мелкие, поэтому они чуть больше настоящих
	_big_by = clampf(_far / 28.0, 1.0, 1.5)
	for f: Fighter in dolls + [me]: if f: f.visual().scale = Vector3.ONE * _big_by
	board.queue_redraw()

## Точка земли под этой точкой экрана.
func ground(at: Vector2) -> Vector3:
	var from := cam.project_ray_origin(at)
	var dir := cam.project_ray_normal(at)
	return from - dir * from.y / dir.y

func screen(p: Vector3) -> Vector2: return cam.unproject_position(p)

## Чья кукла под мышью.
func whose(at: Vector2) -> int:
	var best := -1
	var far := REACH
	for i in dolls.size():
		var foot := dolls[i].global_position
		var d := Geometry2D.get_closest_point_to_segment(at, screen(foot), screen(foot + Vector3.UP * 1.7 * _big_by)).distance_to(at)
		if d < far: far = d; best = i
	return best

# ================================================================ мышь
func _mouse(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		var b := e as InputEventMouseButton
		match b.button_index:
			MOUSE_BUTTON_LEFT when b.pressed: _take(b.position)
			MOUSE_BUTTON_LEFT: _put(b.position)
			MOUSE_BUTTON_MIDDLE: _pan = b.pressed; _grip = ground(b.position)
			MOUSE_BUTTON_RIGHT when b.pressed:
				var i := whose(b.position)
				if i >= 0 and held < 0: Sfx.ui("click"); remove(i)
			MOUSE_BUTTON_WHEEL_UP when b.pressed: _zoom(0.86, b.position)
			MOUSE_BUTTON_WHEEL_DOWN when b.pressed: _zoom(1.16, b.position)
	elif e is InputEventMouseMotion:
		var at := (e as InputEventMouseMotion).position
		_moved += (e as InputEventMouseMotion).relative.length()
		if held >= 0:
			var p := ground(at) + _grip
			p.y = 0.0
			bad = not ok(p, held)
			_stand(held, p)
		elif _pan: _look_at(_to_mid + _grip - ground(at), true)
		else: under = whose(at)
	board.mouse_default_cursor_shape = CURSOR_DRAG if held >= 0 or _pan else CURSOR_POINTING_HAND if under >= 0 else CURSOR_ARROW

func _take(at: Vector2) -> void:
	var i := whose(at)
	_moved = 0.0
	if i < 0: _pan = true; _grip = ground(at); return
	held = i
	picked = i
	bad = false
	_grip = dolls[i].global_position - ground(at)
	Sfx.ui("hover")
	_fill()

func _put(_at: Vector2) -> void:
	if held < 0:
		_pan = false
		if _moved < 6.0 and picked >= 0: picked = -1; _fill()
		return
	var i := held
	held = -1
	if _moved < 6.0: _stand(i, posts[i]); return
	var p := nearest(dolls[i].global_position, i)
	if p == Vector3.INF: _stand(i, posts[i]); return
	_freeze()
	Roster.list[i].at = p
	Sfx.ui("click")
	_changed()

func _zoom(k: float, at: Vector2) -> void:
	_to_far = clampf(_to_far * k, NEAR, _most)
	# точка под мышью остаётся под мышью, а отодвинулись до конца, и видна снова вся карта
	var here := ground(at)
	var box := map.bounds()
	_look_at(here + (_mid - here) * (_to_far / _far) if _to_far < _most else Vector3(box.get_center().x, 0, box.get_center().y))

func _look_at(p: Vector3, now := false) -> void:
	var box := map.bounds()
	_to_mid = Vector3(clampf(p.x, box.position.x, box.end.x), 0, clampf(p.z, box.position.y, box.end.y))
	if now: _mid = _to_mid; _aim()

# ================================================================ метки на карте
func _draw_marks() -> void:
	if me == null: return
	_ring(me.global_position, 0.62 * _big_by, Look.MANA, 0.10)
	_name(me.global_position, "Ты", Look.MANA)
	for i in mini(dolls.size(), Roster.list.size()):               # карту меняют: кадр куклы ещё от прежней
		var p := dolls[i].global_position
		var c := Look.HP if held == i and bad else tint(Roster.list[i])
		var on := i == picked or i == under
		_ring(p, (0.75 if Roster.list[i].kind in ["heavy", "hammer"] else 0.62) * _big_by, c, 0.30 if on else 0.12, 4.0 if on else 2.5)
		if held == i:
			if bad: for s: float in [-1.0, 1.0]: board.draw_line(screen(p + Vector3(-0.4, 0, -0.4 * s)), screen(p + Vector3(0.4, 0, 0.4 * s)), c, 5.0, true)
			_ring(p, APART * _big_by, Color(c, 0.4), 0.0, 1.5)
		if on: _name(p, title(Roster.list[i]), c)

func _ring(p: Vector3, r: float, c: Color, fill: float, wide := 2.5) -> void:
	var line := PackedVector2Array()
	for k in 29: line.append(screen(p + Vector3(sin(TAU * k / 28), 0.03 / r, cos(TAU * k / 28)) * r))
	if fill > 0.0: board.draw_colored_polygon(line.slice(0, 28), Color(c, fill))
	board.draw_polyline(line, c, wide, true)

func _name(p: Vector3, text: String, c: Color) -> void:
	var at := screen(p + Vector3(0, 0, 0.75 * _big_by)) + Vector2(0, 20)
	var wide := Look.BOLD.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x
	at.x -= wide * 0.5
	board.draw_string_outline(Look.BOLD, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, 7, Color(Look.INK, 0.85))
	board.draw_string(Look.BOLD, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, c.lerp(Color.WHITE, 0.35))

# ================================================================ полоса слева
func _fill() -> void:
	for n in _panel.get_children(): _panel.remove_child(n); n.queue_free()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	_panel.add_child(v)
	v.add_child(Look.label("Расстановка", 50, Look.TITLE))
	v.add_child(_map_row())
	v.add_child(_gap(4))
	var left := Roster.MOST - Roster.list.size()
	var list := VBoxContainer.new()                                 # видов много, строки стоят плотно
	list.add_theme_constant_override("separation", 1)
	for r: Array in ROWS: list.add_child(_count_row(r[0], r[1], left))
	v.add_child(list)
	v.add_child(Look.label("Всего %d из %d" % [Roster.list.size(), Roster.MOST], 21, null, Look.FIRE if left <= 0 else Look.DIM))
	v.add_child(_gap(2))
	if picked >= 0: _picked_box(v)
	else:
		var note := Look.label("Тащи врагов мышью. Правая кнопка убирает врага. Колесо приближает, а если тащить пустое место, двигается карта.", 21, null, Look.DIM)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD
		note.custom_minimum_size.y = 178
		v.add_child(note)
	var h := _row()
	h.add_child(_small("Места по умолчанию", _defaults, _changed, _own()))
	h.add_child(_small("Убрать всех", _clear, _changed, not Roster.list.is_empty()))
	v.add_child(h)
	v.add_child(_gap(2))
	var go := _row()
	go.add_child(_big("В бой", fight, not Roster.list.is_empty()))
	go.add_child(_big("Назад", leave))
	v.add_child(go)
	_panel.reset_size.call_deferred()

func _map_row() -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	var h := _row()
	var name_ := Look.label(Maps.about(Settings.map).title, 28, Look.BOLD, Look.FIRE)
	name_.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_.size_flags_horizontal = SIZE_EXPAND_FILL
	for s: int in [-1, 1]:
		h.add_child(_step("‹" if s < 0 else "›", _other_map.bind(s)))
		if s < 0: h.add_child(name_)
	v.add_child(h)
	var note := Look.label(Maps.about(Settings.map).note, 20, null, Look.DIM)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.autowrap_mode = TextServer.AUTOWRAP_WORD
	v.add_child(note)
	return v

## Кто, сколько их, меньше и больше.
func _count_row(kind: String, rank: int, left: int) -> Control:
	var h := _row()
	var same := Roster.list.filter(func(q: Dictionary) -> bool: return q.kind == kind and (kind != "mage" or q.level == rank))
	var many := same.size()
	var q: Dictionary = same[-1] if many > 0 else {kind = kind, level = rank, school = _school}
	var dot := Panel.new()
	dot.custom_minimum_size = Vector2(12, 12)
	dot.size_flags_vertical = SIZE_SHRINK_CENTER
	dot.add_theme_stylebox_override("panel", Look.box(tint(q) if many > 0 else Color(tint(q), 0.35), Color.TRANSPARENT, 0, 6))
	h.add_child(dot)
	var l := Look.label(title(q), 23, Look.BOLD if many > 0 else null, Look.PALE if many > 0 else Look.DIM)
	l.size_flags_horizontal = SIZE_EXPAND_FILL
	h.add_child(l)
	h.add_child(_step("−", less.bind(kind, rank), many > 0, 26))
	var n := Look.label(str(many), 23, Look.BOLD, Color.WHITE if many > 0 else Look.DIM)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	n.custom_minimum_size.x = 40
	h.add_child(n)
	h.add_child(_step("+", add.bind(kind, rank), left > 0 and Roster.room(kind) > 0, 26))
	return h

## Что можно поменять у выбранного врага.
func _picked_box(v: VBoxContainer) -> void:
	var q: Dictionary = Roster.list[picked]
	var p := PanelContainer.new()
	p.custom_minimum_size.y = 178
	p.add_theme_stylebox_override("panel", Look.box(Color(tint(q), 0.10), Color(tint(q), 0.55), 1, 6, 12))
	var c := VBoxContainer.new()
	c.add_theme_constant_override("separation", 7)
	p.add_child(c)
	v.add_child(p)
	var top := _row()
	var l := Look.label(title(q), 26, Look.BOLD, tint(q).lerp(Color.WHITE, 0.35))
	l.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(l)
	top.add_child(_small("Убрать", remove.bind(picked), Callable()))
	c.add_child(top)
	if q.kind != "mage":
		var note := Look.label(Foes.LIST[q.kind].note, 20, null, Look.DIM)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD
		c.add_child(note)
		return
	c.add_child(_pick(AILevel.SCHOOLS, q.school, func(i: int) -> void: q.school = i; _school = i))
	c.add_child(_pick(AILevel.TEMPERS, q.temper, func(i: int) -> void: q.temper = i))
	c.add_child(Look.label(AILevel.TEMPER_NOTES[q.temper], 18, null, Look.DIM))

# ================================================================ кирпичики
func _gap(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = h
	return c

func _row() -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 9)
	return h

## Кнопка с обычным видом меню, только поменьше. after зовётся после on: перерисовать.
func _small(text: String, on: Callable, after: Callable, enabled := true) -> Button:
	var b := Button.new()
	b.text = text
	b.disabled = not enabled
	b.focus_mode = FOCUS_NONE
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", 21)
	for st: String in ["normal", "hover", "pressed", "disabled"]:
		var s := get_theme_stylebox(st, "Button").duplicate() as StyleBoxFlat
		s.set_content_margin_all(6)
		b.add_theme_stylebox_override(st, s)
	b.mouse_entered.connect(func() -> void: Sfx.ui("hover"))
	b.pressed.connect(func() -> void:
		Sfx.ui("click")
		on.call()
		if after.is_valid(): after.call())
	return b

func _step(text: String, on: Callable, enabled := true, high := 38) -> Button:
	var b := _small(text, on, Callable(), enabled)
	b.size_flags_horizontal = SIZE_FILL
	b.custom_minimum_size = Vector2(44, high)
	b.add_theme_font_size_override("font_size", 26 if high >= 38 else 22)
	if high < 38:
		for st: String in ["normal", "hover", "pressed", "disabled"]: (b.get_theme_stylebox(st) as StyleBoxFlat).set_content_margin_all(1)
	return b

func _big(text: String, on: Signal, enabled := true) -> Button:
	var b := _small(text, on.emit, Callable(), enabled)
	b.custom_minimum_size.y = 48
	b.add_theme_font_size_override("font_size", 28)
	return b

func _pick(names: Array, now: int, on: Callable) -> Control:
	var h := _row()
	h.add_theme_constant_override("separation", 5)
	for i in names.size():
		var b := _small(names[i], on.bind(i), _changed)
		if i == now:
			b.add_theme_stylebox_override("normal", Look.box(Color(Look.MANA, 0.30), Look.MANA, 2, 5, 6))
			b.add_theme_color_override("font_color", Color.WHITE)
		else: b.add_theme_color_override("font_color", Look.DIM)
		b.add_theme_font_size_override("font_size", 19)
		h.add_child(b)
	return h

func _unhandled_key_input(e: InputEvent) -> void:
	if not e.is_pressed() or e.is_echo(): return
	match (e as InputEventKey).keycode:
		KEY_ESCAPE:
			# тащили врага: сначала он возвращается на место
			if held >= 0: _stand(held, posts[held]); held = -1
			else: leave.emit()
		KEY_DELETE, KEY_BACKSPACE when picked >= 0 and held < 0: remove(picked)
		_: return
	get_viewport().set_input_as_handled()
