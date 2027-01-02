class_name Hud
extends Control
## Экран боя: здоровье, мана, пять скиллов, зелья, рывки; полоски над врагом; прицел; надписи; счёт попаданий.
## Всё рисуется кодом в _draw, картинки только у значков.

const ACTS := {Mage.Act.BOLT: "bolt", Mage.Act.CHARGE: "fireball", Mage.Act.FLAME: "flame", Mage.Act.PILLAR: "pillar", Mage.Act.BLADE: "blade", Mage.Act.VORTEX: "vortex", Mage.Act.GUST: "gust", Mage.Act.DRILL: "drill", Mage.Act.SWEEP: "sweep", Mage.Act.RIFT: "rift", Mage.Act.WAVE: "wave"}
const SLOT := 72.0
const GAP := 10.0
const BAR_W := 5 * SLOT + 4 * GAP

var duel: Duel
var hero: Mage
var icons := {}
var vignette := ColorRect.new()
var console := Control.new()          ## панель внизу отдельно: бледнеет, когда за ней стоит враг
var layer: CanvasItem = self          ## на чём сейчас рисуем

var _hp_old := {}                     ## медленный хвост полоски: видно, сколько только что сняли
var _hp_wait := {}
var _hurt := 0.0
var _no_mana := 0.0
var _no_mana_skill := -2               ## какому скиллу не хватило, -1: мана-рывку
var _press := {}                      ## id скилла: вспышка на нём в момент применения
var _dash_flash := 0.0
var _heal := 0.0
var _shaken := {}                     ## враг: насколько дёргается его полоска
var _hit_mark := 0.0
var _big := ""
var _small := ""
var _say_t := 0.0
var _say_len := 0.0
var _t := 0.0
var _score_box: StyleBoxFlat
var _coins := Purse.coins             ## сколько монет было в прошлом кадре
var _coin_more := 0
var _coin_pop := 0.0
var _coin_t := 9.0

var _xp := [0, 0]                     ## уровень и опыт в прошлом кадре
var _xp_pop := 0.0
var _note := ""                        ## короткая строка в углу: «Игра сохранена»
var _note_t := 9.0

func setup(d: Duel) -> void:
	duel = d
	hero = d.hero
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for n: String in Kit.SKILLS.keys() + ["potion", "dash", "mana_dash", "coin"]: icons[n] = load("res://assets/icons/%s.svg" % n)
	vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vignette.show_behind_parent = true
	var m := ShaderMaterial.new()
	m.shader = preload("res://assets/shaders/screen.gdshader")
	vignette.material = m
	add_child(vignette)
	console.set_anchors_preset(Control.PRESET_FULL_RECT)
	console.mouse_filter = Control.MOUSE_FILTER_IGNORE
	console.show_behind_parent = true
	console.draw.connect(func() -> void:
		if duel.state == Duel.State.TITLE: return
		layer = console
		_draw_console()
		layer = self)
	add_child(console)
	_meet(hero)
	d.joined.connect(_meet)
	hero.hurt.connect(func(h: Hit, dealt: float) -> void:
		if h.kind == Hit.Kind.BURN or h.kind == Hit.Kind.POISON: return
		_hurt = clampf(_hurt + 0.25 + dealt / 45.0, 0.0, 1.0)
		_hp_wait[hero] = 0.45)
	hero.no_mana.connect(func(s: int) -> void: _no_mana = 1.0; _no_mana_skill = s)
	hero.act_started.connect(func(a: Mage.Act) -> void:
		if ACTS.has(a): _press[ACTS[a]] = 1.0)
	hero.spell_cast.connect(func(id: String) -> void: _press[id] = 1.0)
	hero.shield_raised.connect(func() -> void: _press.shield = 1.0)
	hero.dashed.connect(func(_d: Vector3) -> void: _dash_flash = 1.0)
	hero.healed.connect(func(_x: float) -> void: _heal = 1.0)
	duel.said.connect(say)

## Этого бойца ещё не видели: заводим ему полоску.
func _meet(q: Fighter) -> void:
	_hp_old[q] = q.hp
	_hp_wait[q] = 0.0
	_shaken[q] = 0.0
	if q != hero: q.hurt.connect(func(h: Hit, dealt: float) -> void:
		if h.kind == Hit.Kind.BURN or h.kind == Hit.Kind.POISON: return
		_hp_wait[q] = 0.45
		if h.source == hero: _hit_mark = 1.0; _shaken[q] = minf(1.0, dealt / 25.0))

func say(big: String, small: String, time: float) -> void:
	_big = big; _small = small; _say_t = 0.0; _say_len = time

func note(s: String) -> void: _note = s; _note_t = 0.0

func _process(dt: float) -> void:
	_note_t += dt
	_xp_pop = maxf(0.0, _xp_pop - dt * 1.2)
	if _xp != [Level.level, Level.xp]: _xp = [Level.level, Level.xp]; _xp_pop = 1.0
	_t += dt
	_say_t += dt
	_coin_t += dt
	_coin_pop = maxf(0.0, _coin_pop - dt * 3.5)
	if Purse.coins != _coins:
		_coin_more = Purse.coins - _coins + (_coin_more if _coin_t < 0.8 else 0)
		_coins = Purse.coins
		_coin_pop = 1.0
		_coin_t = 0.0
	for q: Fighter in _hp_old:
		if q.hp > _hp_old[q] or duel.state == Duel.State.INTRO: _hp_old[q] = q.hp
		_hp_wait[q] = maxf(0.0, _hp_wait[q] - dt)
		if _hp_wait[q] <= 0.0: _hp_old[q] = move_toward(_hp_old[q], q.hp, dt * 55.0)
	_hurt = maxf(0.0, _hurt - dt * 1.8)
	_no_mana = maxf(0.0, _no_mana - dt * 2.6)
	_dash_flash = maxf(0.0, _dash_flash - dt * 4.0)
	_heal = maxf(0.0, _heal - dt * 1.5)
	for q: Fighter in _shaken: _shaken[q] = maxf(0.0, _shaken[q] - dt * 5.0)
	_hit_mark = maxf(0.0, _hit_mark - dt * 6.0)
	for k: String in _press: _press[k] = maxf(0.0, _press[k] - dt * 4.0)
	var m := vignette.material as ShaderMaterial
	m.set_shader_parameter("hurt", _hurt)
	m.set_shader_parameter("low", clampf(1.0 - hero.hp / 30.0, 0.0, 1.0) if hero.alive() else 0.7)
	console.modulate.a = move_toward(console.modulate.a, 0.0 if duel.village.busy() else 0.28 if _foe_behind_console() else 0.5 if duel.village.quiet() else 1.0, dt * 4.0)
	console.queue_redraw()
	queue_redraw()

func _foe_behind_console() -> bool:
	if duel.state != Duel.State.FIGHT: return false
	var panel := Rect2(size.x * 0.5 - BAR_W * 0.5 - 150, size.y - 190, BAR_W + 300, 190).grow(30)
	return duel.enemies().any(func(q: Fighter) -> bool:
		var at := q.get_global_transform_interpolated().origin
		return q.alive() and not duel.camera.is_position_behind(at) and panel.has_point(duel.camera.unproject_position(at)))

# ================================================================ рисование
func _draw() -> void:
	if duel.state == Duel.State.TITLE: return
	for q in duel.enemies(): if duel.shown(q): _draw_foe(q)
	_draw_message()
	_draw_note()
	if not Story.on or Purse.coins > 0 or _coin_t < 2.0: _draw_coins()
	if duel.training or duel.state == Duel.State.WON or duel.state == Duel.State.LOST: _draw_score()
	if (duel.state == Duel.State.FIGHT or duel.state == Duel.State.WON and hero.control) and not get_tree().paused and not duel.village.busy(): _draw_cursor()

func _text(font: Font, at: Vector2, s: String, size: int, c: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0, outline := 5) -> void:
	if outline > 0: layer.draw_string_outline(font, at, s, align, width, size, outline, Color(0.02, 0.03, 0.05, 0.85 * c.a))
	layer.draw_string(font, at, s, align, width, size, c)

## Полоска со скошенными краями.
func _bar(r: Rect2, k: float, c: Color, old := -1.0, back := Color(0.03, 0.04, 0.06, 0.82)) -> void:
	var s := r.size.y * 0.45
	_slab(r.grow(2.0), s + 1.0, Color(0.01, 0.015, 0.02, 0.75))
	_slab(r, s, back)
	old = minf(old, 1.0)
	if old > k: _slab(Rect2(r.position, Vector2(maxf(r.size.x * old, s * 2.0), r.size.y)), s, Look.HP_OLD)
	if k > 0.004:
		var w := maxf(r.size.x * k, s * 2.0)
		_slab(Rect2(r.position, Vector2(w, r.size.y)), s, c)
		_slab(Rect2(r.position + Vector2(s * 0.4, 1.0), Vector2(w - s * 0.8, r.size.y * 0.36)), s * 0.4, Color(1, 1, 1, 0.22))

## Такая же полоска на чужом слое.
func bar_on(on: CanvasItem, r: Rect2, k: float, c: Color, old := -1.0) -> void:
	layer = on
	_bar(r, k, c, old)
	layer = self

func _slab(r: Rect2, s: float, c: Color) -> void:
	var a := r.position
	var b := r.end
	s = minf(s, r.size.x * 0.5 - 0.5)                 # углы не должны сойтись в точку: такой многоугольник не рисуется
	if s <= 0.0: return
	layer.draw_colored_polygon(PackedVector2Array([Vector2(a.x + s, a.y), Vector2(b.x - s, a.y), Vector2(b.x, (a.y + b.y) * 0.5), Vector2(b.x - s, b.y), Vector2(a.x + s, b.y), Vector2(a.x, (a.y + b.y) * 0.5)]), c)

func _draw_console() -> void:
	var cx := size.x * 0.5
	var base := size.y - 40.0
	var x0 := cx - BAR_W * 0.5
	var slots_y := base - SLOT
	var mana_y := slots_y - 34.0
	var hp_y := mana_y - 28.0
	var mk := hero.mana / hero.mana_max()
	var shake := Vector2(sin(_t * 70.0) * 5.0 * _no_mana, 0)
	var hc := Look.HP.lerp(Look.POISON, 0.7 if hero.poison_left > 0.0 else 0.0).lerp(Look.HEAL, _heal * 0.8)
	_bar(Rect2(x0 - 40, hp_y, BAR_W + 80, 20), hero.hp / hero.hp_max, hc, _hp_old[hero] / hero.hp_max)
	_bar(Rect2(x0 - 40 + shake.x, mana_y, BAR_W + 80, 15), mk, Look.MANA.lerp(Color(1, 0.35, 0.3), _no_mana * 0.8))
	_text(Look.BOLD, Vector2(x0 - 40, hp_y + 17), "%d" % ceili(hero.hp), 20, Look.PALE, HORIZONTAL_ALIGNMENT_CENTER, BAR_W + 80, 4)
	var cold := "Ты замёрз" if hero.frozen() else "Ноги примёрзли" if hero.bound_left > 0.0 else "Холод сковывает" if hero.chill > 0.35 else ""
	if cold != "": _text(Look.BOLD, Vector2(x0 - 40, hp_y - 14), cold, 24, Look.ICE, HORIZONTAL_ALIGNMENT_CENTER, BAR_W + 80, 5)
	elif hero.slow_left > 0.0: _text(Look.BOLD, Vector2(x0 - 40, hp_y - 14), "Ноги вязнут", 24, Color(0.55, 0.8, 1.0), HORIZONTAL_ALIGNMENT_CENTER, BAR_W + 80, 5)
	if Story.on: _draw_xp(Rect2(x0, size.y - 17, BAR_W, 7))
	for i in 5: _draw_slot(i, Vector2(x0 + i * (SLOT + GAP), slots_y))
	if hero.potions_max > 0: _draw_potion(Vector2(x0 - 40 - SLOT - 18, slots_y))
	var side := Vector2(x0 + BAR_W + 40 + 18, slots_y)
	if not Story.on: _draw_dash(side)
	elif ReadyTree.dash() == ReadyTree.Way.OWN: _draw_mana_dash(side)
	if ReadyTree.beckons() and not duel.fighting():
		_text(Look.BOLD, Vector2(x0 - 40, hp_y - 14 - (30 if cold != "" or hero.slow_left > 0.0 else 0)), "%s: есть очко навыков" % Settings.hint("tree"), 24, Look.MANA.lerp(Color.WHITE, 0.35 + 0.35 * sin(_t * 3.0)), HORIZONTAL_ALIGNMENT_CENTER, BAR_W + 80, 5)

## Опыт: тонкая полоска под скиллами, слева уровень, справа сколько набрано.
func _draw_xp(r: Rect2) -> void:
	var c := Look.XP.lerp(Color.WHITE, _xp_pop * 0.7)
	_bar(r, float(Level.xp) / Level.need(), c)
	_text(Look.BOLD, Vector2(r.position.x - 132, r.end.y + 2), "Уровень %d" % Level.level, 20, Look.PALE, HORIZONTAL_ALIGNMENT_RIGHT, 120, 4)
	_text(Look.BOLD, Vector2(r.end.x + 12, r.end.y + 2), "%d / %d" % [Level.xp, Level.need()], 20, c, HORIZONTAL_ALIGNMENT_LEFT, -1, 4)

func _draw_note() -> void:
	if _note_t > 2.6: return
	_text(Look.BOLD, Vector2(40, 62), _note, 28, Color(Look.PALE, clampf((2.6 - _note_t) / 0.5, 0.0, 1.0)))

func _keycap(at: Vector2, w: float, s: String) -> void:
	var tw := Look.BOLD.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x + 14.0
	var r := Rect2(at.x + w * 0.5 - tw * 0.5, at.y, tw, 23)
	layer.draw_style_box(_cap_box(), r)
	layer.draw_string(Look.BOLD, Vector2(r.position.x, r.position.y + 18), s, HORIZONTAL_ALIGNMENT_CENTER, tw, 19, Look.PALE)

var _cap: StyleBoxFlat
func _cap_box() -> StyleBoxFlat:
	if _cap == null:
		_cap = Look.box(Color(0.13, 0.17, 0.24, 0.98), Color(0.45, 0.56, 0.70, 0.9), 1, 4)
	return _cap

var _slot_box: StyleBoxFlat
func _draw_slot(i: int, at: Vector2) -> void:
	var key: String = Kit.slots[i]
	if key == "":
		# место под будущий скилл
		if _slot_box == null: _slot_box = Look.box(Color(0.06, 0.08, 0.12, 0.88), Look.LINE, 2, 8)
		_slot_box.border_color = Color(Look.LINE, 0.4)
		_slot_box.set_border_width_all(2)
		layer.draw_style_box(_slot_box, Rect2(at, Vector2(SLOT, SLOT)))
		return
	if key == "dash": _draw_dash_slot(at); return
	var skill: Mage.Skill = Kit.SKILLS[key][Kit.SKILL]
	var need := hero.skill_cost(skill)
	var have := clampf(hero.mana / maxf(need, 0.01), 0.0, 1.0)
	var c := Kit.color(key)
	var on: bool = hero.shield if key == "shield" else ACTS.get(hero.act, "") == key or Spells.has(key) and (hero.spell(key).on() or hero.casting == hero.spell(key))
	var p: float = _press.get(key, 0.0)
	var r := Rect2(at, Vector2(SLOT, SLOT)).grow(3.0 * p)
	if _slot_box == null: _slot_box = Look.box(Color(0.06, 0.08, 0.12, 0.88), Look.LINE, 2, 8)
	_slot_box.border_color = c if on else (Color(1, 0.35, 0.3) if _no_mana > 0.0 and _no_mana_skill == skill else Look.LINE)
	_slot_box.set_border_width_all(3 if on else 2)
	layer.draw_style_box(_slot_box, r)
	if on: layer.draw_rect(r.grow(-3), Color(c, 0.16 + 0.05 * sin(_t * 9.0)))
	var tint := Color.WHITE if have >= 1.0 else Color(0.38, 0.42, 0.5, 0.75)
	layer.draw_texture_rect(icons[key], r.grow(-13), false, tint)
	# пока маны не хватает, снизу подрастает полоска: видно, сколько ждать
	if have < 1.0: layer.draw_rect(Rect2(r.position.x + 5, r.end.y - 8, (r.size.x - 10) * have, 3), Color(Look.MANA, 0.9))
	var cost := "%d/с" % Balance.FLAME_COST if key == "flame" else "%d%s" % [need, "+" if key in ["fireball", "drill"] or Spells.has(key) and hero.spell(key).grows() else ""]
	_text(Look.BOLD, r.position + Vector2(0, 18), cost, 17, Color(0.68, 0.86, 1.0) if have >= 1.0 else Color(1.0, 0.55, 0.5), HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 6, 4)
	if p > 0.0: layer.draw_rect(r.grow(-2), Color(1, 1, 1, 0.35 * p))
	_keycap(Vector2(at.x, at.y + SLOT - 8), SLOT, Settings.hint(Kit.KEYS[i]))

func _draw_potion(at: Vector2) -> void:
	var have := hero.potions > 0
	if _slot_box == null: return
	_slot_box.border_color = Look.HEAL if hero.act == Mage.Act.DRINK else Look.LINE
	_slot_box.set_border_width_all(2)
	layer.draw_style_box(_slot_box, Rect2(at, Vector2(SLOT, SLOT)))
	layer.draw_texture_rect(icons.potion, Rect2(at, Vector2(SLOT, SLOT)).grow(-12), false, Color.WHITE if have else Color(0.35, 0.38, 0.45, 0.7))
	_text(Look.BOLD, at + Vector2(0, 22), "×%d" % hero.potions, 23, Look.PALE if have else Look.DIM, HORIZONTAL_ALIGNMENT_RIGHT, SLOT - 6, 4)
	if hero.act == Mage.Act.DRINK:
		var k := clampf(hero.act_time / Balance.POTION_HEAL_AT, 0.0, 1.0)
		layer.draw_rect(Rect2(at.x + 5, at.y + SLOT - 8, (SLOT - 10) * k, 4), Look.HEAL)
	_keycap(Vector2(at.x, at.y + SLOT - 8), SLOT, Settings.hint("potion"))

func _draw_dash(at: Vector2) -> void:
	var way := ReadyTree.dash()
	var rich := hero.mana >= Balance.MANA_DASH_COST
	var dash: Texture2D = icons.mana_dash if way == ReadyTree.Way.SAME and rich else icons.dash      # на общей клавише видно, какой рывок выйдет
	if way == ReadyTree.Way.OWN: _draw_mana_dash(at + Vector2(hero.dash_max() * 40.0 + 22.0, 0))
	elif way == ReadyTree.Way.SAME: _dash_cost(Rect2(at + Vector2(0, 14), Vector2(84, 44)), rich)
	for i in hero.dash_max():
		var r := Rect2(at + Vector2(i * 40.0, 14), Vector2(44, 44))
		var k := clampf(hero.dash_charges - i, 0.0, 1.0)
		layer.draw_texture_rect(dash, r, false, Color(0.32, 0.38, 0.47, 0.6))
		if k >= 1.0: layer.draw_texture_rect(dash, r, false, Color(0.75, 0.92, 1.0).lerp(Color.WHITE, _dash_flash))
		elif k > 0.0: layer.draw_texture_rect_region(dash, Rect2(r.position, Vector2(r.size.x * k, r.size.y)), Rect2(0, 0, 128 * k, 128), Color(0.55, 0.72, 0.88, 0.85))
	_keycap(Vector2(at.x, at.y + SLOT - 8), 84, Settings.hint("dash"))

func _draw_mana_dash(at: Vector2) -> void:
	var rich := hero.mana >= Balance.MANA_DASH_COST
	var m := Rect2(at + Vector2(0, 14), Vector2(44, 44))
	layer.draw_texture_rect(icons.mana_dash, m, false, Color.WHITE if rich and hero.dash_charges >= 1.0 else Color(0.38, 0.42, 0.5, 0.75))
	_dash_cost(m, rich)
	_keycap(Vector2(m.position.x, at.y + SLOT - 8), 44, Settings.hint("mana_dash"))

## Рывок на одном из пяти мест: внизу чёрточки зарядов, полная готова.
func _draw_dash_slot(at: Vector2) -> void:
	var ghost := ReadyTree.dash() == ReadyTree.Way.SAME and hero.mana >= Balance.MANA_DASH_COST
	var r := Rect2(at, Vector2(SLOT, SLOT)).grow(3.0 * _dash_flash)
	if _slot_box == null: _slot_box = Look.box(Color(0.06, 0.08, 0.12, 0.88), Look.LINE, 2, 8)
	_slot_box.border_color = Look.LINE
	_slot_box.set_border_width_all(2)
	layer.draw_style_box(_slot_box, r)
	layer.draw_texture_rect(icons.mana_dash if ghost else icons.dash, r.grow(-13), false, Color.WHITE if hero.dash_charges >= 1.0 else Color(0.38, 0.42, 0.5, 0.75))
	var n := hero.dash_max()
	var w := (r.size.x - 12.0 - 4.0 * (n - 1)) / n
	for i in n:
		var bar := Rect2(r.position + Vector2(6.0 + i * (w + 4.0), 6.0), Vector2(w, 4.0))
		layer.draw_rect(bar, Color(0.32, 0.38, 0.47, 0.6))
		layer.draw_rect(Rect2(bar.position, Vector2(w * clampf(hero.dash_charges - i, 0.0, 1.0), 4.0)), Look.PALE)
	if ghost: _text(Look.BOLD, r.position + Vector2(0, 27), "%d" % Balance.MANA_DASH_COST, 17, Color(0.68, 0.86, 1.0), HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 6, 4)
	_keycap(Vector2(at.x, at.y + SLOT - 8), SLOT, Settings.hint("dash"))

func _dash_cost(r: Rect2, rich: bool) -> void:
	var c := Color(1.0, 0.55, 0.5) if not rich or _no_mana > 0.0 and _no_mana_skill == -1 else Color(0.68, 0.86, 1.0)
	_text(Look.BOLD, r.position - Vector2(0, 4), "%d" % Balance.MANA_DASH_COST, 17, c, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 4)

## Полоски над врагом: у мага здоровье, мана и зелья, у рыцаря только здоровье. За краем экрана вместо них стрелка.
func _draw_foe(foe: Fighter) -> void:
	if not foe.alive() or foe.unseen(): return
	var m := foe as Mage
	var cam := duel.camera
	var at := foe.get_global_transform_interpolated().origin
	var head := at + Vector3.UP * 2.0 * foe.tall()
	var p := cam.unproject_position(head)
	var seen := Rect2(Vector2(20, 10), size - Vector2(40, 30)).has_point(cam.unproject_position(at + Vector3.UP))
	if seen:
		var w := 150.0 if m else 86.0 * sqrt(foe.hp_max / Balance.KNIGHT_HP)      # у кого здоровья больше, у того и полоска длиннее
		# у края экрана полоски прижимаются к нему, но не пропадают
		p = p.clamp(Vector2(w * 0.5 + 12, 58), size - Vector2(w * 0.5 + 12, 30))
		p += Vector2(sin(_t * 80.0) * 5.0 * _shaken[foe], -14)
		var r := Rect2(p - Vector2(w * 0.5, 22), Vector2(w, 13)) if m else Rect2(p - Vector2(w * 0.5, 6), Vector2(w, 10))
		_bar(r, foe.hp / foe.hp_max, Look.HP, _hp_old[foe] / foe.hp_max)
		if m == null: return
		_bar(Rect2(r.position + Vector2(6, 17), Vector2(w - 12, 9)), m.mana / m.mana_max(), Look.MANA_FOE)
		for i in m.potions_max: draw_circle(Vector2(p.x + (i - (m.potions_max - 1) * 0.5) * 13.0, r.position.y - 9), 4.0, Look.HEAL if i < m.potions else Color(0.2, 0.24, 0.3, 0.8))
	else:
		# враг за краем экрана: стрелка у границы
		var mid := size * 0.5
		var hero_p := cam.unproject_position(hero.get_global_transform_interpolated().origin + Vector3.UP)
		var foe_p := cam.unproject_position(at + Vector3.UP)
		var d := (foe_p - hero_p).normalized()
		var half := size * 0.5 - Vector2(90, 90)
		var k := minf(half.x / maxf(absf(d.x), 0.001), half.y / maxf(absf(d.y), 0.001))
		var e := mid + d * k
		e.y = minf(e.y, size.y - 215.0)
		var n := Vector2(-d.y, d.x)
		draw_colored_polygon(PackedVector2Array([e + d * 24, e - d * 12 + n * 17, e - d * 4, e - d * 12 - n * 17]), Color(Look.MANA_FOE if m else Look.HP, 0.75 + 0.25 * sin(_t * 6.0)))

## Чем и сколько раз попал. На тренировке видно всегда, после боя вместе с итогом.
func _draw_score() -> void:
	var sc := duel.score
	# показываем то, что взято в бой, и то, чем уже били: набор могли сменить посреди тренировки
	var rows := Score.ROWS.filter(func(r: Array) -> bool: return r[0] == "punch" or Kit.slots.has(r[0]) or sc.used[r[0]] > 0.0)
	var at := Vector2(36, 34)
	var col := 130.0                    # столбец с числами встаёт правее самого длинного названия
	for r: Array in rows: col = maxf(col, Look.BOLD.get_string_size(r[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x + 18.0)
	var w := col + 280.0
	if _score_box == null: _score_box = Look.box(Color(0.04, 0.055, 0.085, 0.72), Color(Look.LINE, 0.35), 1, 8)
	var lesson := _lesson()
	draw_style_box(_score_box, Rect2(at, Vector2(w, 104 + rows.size() * 34 + 36 + (28 if lesson != "" else 0))))
	at += Vector2(20, 40)
	_text(Look.TITLE, at, "Тренировка" if duel.training else "Твои попадания", 36, Look.PALE)
	var what := duel.against()
	if duel.training:
		var many := duel.enemies().size() > 1
		what += ([", стоят", ", под щитом", ", уворачиваются", ", дерутся"] if many else [", стоит", ", под щитом", ", уворачивается", ", дерётся"])[duel.drill]
	_text(Look.TEXT, at + Vector2(0, 28), what, 21, Look.DIM)
	if lesson != "": _text(Look.TEXT, at + Vector2(0, 56), lesson, 21, Look.PALE); at.y += 28
	at.y += 66
	for r: Array in rows:
		var id: String = r[0]
		var some: bool = sc.used[id] > 0.0
		_text(Look.BOLD, at, r[1], 23, Look.PALE if some else Color(Look.DIM, 0.6))
		_text(Look.TEXT, at + Vector2(col, 0), sc.words(id) if some else "нет", 22, Look.PALE if some else Color(Look.DIM, 0.6))
		if some and sc.aims(id): _text(Look.BOLD, at, "%d%%" % roundi(sc.part(id) * 100.0), 23, Look.FIRE, HORIZONTAL_ALIGNMENT_RIGHT, w - 40)
		at.y += 34
	_text(Look.TEXT, at, "Урон %d, время %d с" % [sc.damage, duel.fight_time], 21, Look.DIM)

## Что магу велено на тренировке: «Столб огня, атаки ледяные».
func _lesson() -> String:
	if not duel.training or duel.mages.is_empty(): return ""
	var out := PackedStringArray()
	if duel.foe_skill != "": out.append(Kit.SKILLS[duel.foe_skill][Kit.TITLE])
	if duel.foe_mode != Mage.Mode.NONE: out.append("атаки огненные" if duel.foe_mode == Mage.Mode.FIRE else "атаки ледяные")
	return "Маг: " + ", ".join(out).to_lower() if not out.is_empty() else ""

## Монеты в правом верхнем углу. Прибавилось: число подпрыгивает и рядом видно, сколько.
func _draw_coins() -> void:
	var s := "%d" % Purse.coins
	var px := int(34 * (1.0 + 0.28 * _coin_pop))
	var w := Look.BOLD.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var at := Vector2(size.x - 40.0 - w, 62)
	draw_texture_rect(icons.coin, Rect2(at + Vector2(-46, -29), Vector2(38, 38)), false)
	_text(Look.BOLD, at, s, px, Color(1.0, 0.92, 0.70).lerp(Color.WHITE, _coin_pop))
	if _coin_t < 2.0 and _coin_more != 0:
		_text(Look.BOLD, Vector2(size.x - 240, 98), "%+d" % _coin_more, 26, Color(Color(1.0, 0.82, 0.38) if _coin_more > 0 else Look.DIM, clampf((2.0 - _coin_t) / 0.4, 0.0, 1.0)), HORIZONTAL_ALIGNMENT_RIGHT, 200)

func _draw_message() -> void:
	if _say_t > _say_len or _big == "": return
	var a := minf(clampf(_say_t / 0.25, 0.0, 1.0), clampf((_say_len - _say_t) / 0.4, 0.0, 1.0))
	# ниже героя: над ним обычно стоит враг, и его гибель не должна прятаться за буквами
	var y := size.y * 0.71
	# длинный отряд пишем мельче, иначе края надписи уходят за экран
	var fit := minf(1.0, (size.x - 160.0) / maxf(1.0, Look.TITLE.get_string_size(_big, HORIZONTAL_ALIGNMENT_LEFT, -1, 92).x))
	var grow := fit * (1.0 + 0.04 * (1.0 - a))
	_text(Look.TITLE, Vector2(0, y), _big, int(92 * grow), Color(Look.PALE, a), HORIZONTAL_ALIGNMENT_CENTER, size.x, 12)
	if _small != "": _text(Look.TEXT, Vector2(0, y + 48), _small, 32, Color(Look.DIM, a), HORIZONTAL_ALIGNMENT_CENTER, size.x, 7)

func _draw_cursor() -> void:
	var m := get_local_mouse_position()
	var c := Color(0.92, 0.97, 1.0, 0.95)
	var r := 13.0
	draw_arc(m, r, 0, TAU, 28, Color(0, 0, 0, 0.55), 5.0, true)
	draw_arc(m, r, 0, TAU, 28, c, 2.0, true)
	draw_circle(m, 2.6, c)
	if hero.act == Mage.Act.CHARGE or hero.act == Mage.Act.DRILL:
		var full := hero.charge >= 0.999
		draw_arc(m, r + 8, -PI * 0.5, -PI * 0.5 + TAU, 36, Color(0, 0, 0, 0.45), 7.0, true)
		draw_arc(m, r + 8, -PI * 0.5, -PI * 0.5 + TAU * maxf(0.02, hero.charge), 36, (Color(1, 0.9, 0.6) if full else Look.FIRE) if hero.act == Mage.Act.CHARGE else (Color(0.95, 1, 0.98) if full else Color(Look.WIND, 1.0 if hero.charge >= Balance.DRILL_HEAVY_AT else 0.5)), 5.0 + (1.5 * sin(_t * 30.0) if full else 0.0), true)
	if hero.casting and hero.casting.charging() >= 0.0:
		var k := hero.casting.charging()
		draw_arc(m, r + 8, -PI * 0.5, -PI * 0.5 + TAU, 36, Color(0, 0, 0, 0.45), 7.0, true)
		draw_arc(m, r + 8, -PI * 0.5, -PI * 0.5 + TAU * maxf(0.02, k), 36, Color.WHITE if k >= 0.999 else Kit.color(hero.casting.id), 5.0 + (1.5 * sin(_t * 30.0) if k >= 0.999 else 0.0), true)
	if hero.act == Mage.Act.DRILL and Balance.DRILL_HEAVY_AT > 0.0:
		# риска: дальше сверло ломает щит
		var u := Vector2.UP.rotated(TAU * Balance.DRILL_HEAVY_AT)
		draw_line(m + u * (r + 3), m + u * (r + 15), Color(0, 0, 0, 0.6), 6.0, true)
		draw_line(m + u * (r + 4), m + u * (r + 14), Color.WHITE, 3.0, true)
	if _hit_mark > 0.0:
		for d: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			var u := d.normalized()
			draw_line(m + u * (r + 3), m + u * (r + 12), Color(1, 1, 1, _hit_mark), 3.0, true)
