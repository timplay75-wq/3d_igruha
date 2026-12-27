class_name Duel
extends Node3D
## Ведёт бой: заставка, вступление, бой, победа или смерть, быстрый повтор. И тренировку: без победы и смерти.
## Против героя маг, рыцари или те и другие, выбирают в меню.

enum State { TITLE, INTRO, FIGHT, WON, LOST }

signal state_changed(s: State)
signal said(big: String, small: String, time: float)

const HERO_AT := Vector3(0, 0, 5.2)
const FOE_AT := Vector3(0, 0, -4.4)
const INTRO := 1.5
const MOST := 4                       ## больше рыцарей разом не выходит
const KNIGHT := preload("res://scenes/knight.tscn")

@onready var hero: Mage = $Hero
@onready var foe: Mage = $Enemy
@onready var camera: CameraRig = $Camera
@onready var arena: Place = $Arena
@onready var ears: AudioListener3D = $Ears
@onready var hud: Hud = $Interface/Hud
@onready var menu: Menu = $Interface/Menu

var state := State.TITLE
var level := 1                        ## какой маг в этом бою, 0 без мага
var pick := 1                         ## какого выбрали в меню на следующий бой
var band := 0                         ## сколько рыцарей в этом бою
var pack := 0                         ## и сколько выбрали на следующий
var knights: Array[Knight] = []       ## все, кто может выйти; в бою первые band
var squad := Squad.new()
var siege := Siege.new()
var school := AILevel.School.FIRE       ## его стихия в этом бою; выбранная в меню лежит в Settings
var time := 0.0                       ## сколько идёт текущее состояние
var fight_time := 0.0
var tries := 0

var training := false
var drill := AIBrain.Drill.DODGE      ## что делает маг на тренировке
var endless_hp := true
var endless_mana := false
var score: Score                      ## попадания героя
var foe_score: Score
var _rules_were := ""

func _ready() -> void:
	Fx.world = $Effects
	if OS.get_cmdline_user_args().has("map=outpost"):
		arena.free()
		arena = Place.make("outpost")
		add_child(arena)
		(arena as Outpost).hero = hero
	level = Settings.level
	school = Settings.school
	pick = level
	pack = Settings.knights
	band = pack
	var pb := PlayerBrain.new()
	pb.camera = camera
	hero.set_brain(pb)
	var ab := AIBrain.new()
	foe.set_brain(ab)
	ab.covers = arena.covers
	ab.view = _unseen
	camera.target = hero
	hero.died.connect(func(_h: Hit) -> void: _finish(State.LOST))
	score = Score.new(hero)
	add_child(squad)
	for i in MOST:
		var k := KNIGHT.instantiate() as Knight
		k.name = "Knight%d" % (i + 1)
		add_child(k)
		var kb := KnightBrain.new()
		k.set_brain(kb)
		kb.covers = arena.covers
		kb.view = _unseen
		squad.count(k)
		k.appear(false)
		knights.append(k)
	for m: Fighter in [foe as Fighter] + knights:
		score.watch(m)
		m.died.connect(func(_h: Hit) -> void: if enemies().all(func(q: Fighter) -> bool: return not q.alive()): _finish(State.WON))
	foe_score = Score.new(foe)
	foe_score.watch(hero)
	hud.setup(self)
	add_child(siege)
	siege.setup(self, $Interface, menu)
	menu.setup(self)
	menu.closed.connect(_resume)
	get_window().focus_exited.connect(func() -> void: if state == State.FIGHT or state == State.INTRO: pause())
	_place()
	parade()
	camera.stage = arena.stage
	camera.cinema = true
	_warm_up()

## На заставке все стоят ближе друг к другу, камера облетает двор. Кого выбрали в меню, тот и вышел.
func parade() -> void:
	siege.garrison.stop()
	level = pick
	band = pack
	_muster()
	var o := arena.stage
	hero.reset(o + Vector3(0.3, 0, 2.2), o + Vector3(0, 0, -5))
	if level > 0:
		foe.visual().dress(AILevel.get_level(level, Settings.school))
		foe.reset(o + Vector3(0.1, 0, -2.3), o + Vector3(0, 0, 5))
	var spots: Array = [Vector3(1.9, 0, -2.6), Vector3(-1.5, 0, -2.9), Vector3(3.6, 0, -3.5), Vector3(-3.0, 0, -3.9)]
	if level == 0: spots[0] = Vector3(0.6, 0, -2.2); spots[1] = Vector3(-1.4, 0, -2.8)
	for i in band: knights[i].reset(o + spots[i], o + Vector3(0, 0, 4))
	for m in enemies(): m.visual().reset()

## На сколько метров точка за краем экрана. Кого не видно под крышей, тот тоже за краем.
func _unseen(p: Vector3) -> float: return maxf(camera.outside(p), 3.0 if arena.hidden(p) else 0.0)
func shown(m: Fighter) -> bool: return not arena.hidden(m.global_position) and not (siege.on and siege.garrison.calm(m))

## Кто из врагов на поле. Остальных как будто нет вовсе.
func enemies() -> Array[Fighter]:
	var out: Array[Fighter] = []
	if level > 0: out.append(foe)
	for i in band: out.append(knights[i])
	return out

func _muster() -> void:
	var here := enemies()
	for m: Fighter in [foe as Fighter] + knights:
		if m.is_in_group("fighters") != here.has(m): m.appear(here.has(m))

## Первый показ каждого эффекта заставляет видеокарту собрать шейдер, это рывок на долю секунды.
## Поэтому показываем всё сразу под чёрным экраном, до заставки.
func _warm_up() -> void:
	if DisplayServer.get_name() != "headless":
		var black := ColorRect.new()
		black.color = Color(0.015, 0.02, 0.03)
		black.set_anchors_preset(Control.PRESET_FULL_RECT)
		var note := Look.label("Готовлю эффекты…", 32, Look.TEXT, Look.DIM)
		note.set_anchors_preset(Control.PRESET_FULL_RECT)
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		black.add_child(note)
		$Interface.add_child(black)
		# сначала надпись, потом работа для видеокарты: при первом запуске она занимает несколько секунд
		get_viewport().disable_3d = true
		for i in 3: await get_tree().process_frame
		get_viewport().disable_3d = false
		var at := Vector3(0, 1, 0)
		for m: Mage in [hero, foe]: m.visual().warm(true)
		var man := knights[0]
		man.visible = true
		man.visual().warm(true)
		Fx.slash(man, 1.9, 72.0, 1.0)
		Fx.chop(man, 2.1, 0.09)
		Fx.thrust(man, Vector3.RIGHT, 3.0, 0.3)
		Fx.sword_hit(at, Vector3.RIGHT, true, false)
		Fx.glint(at, true)
		FoeFx.warm(at)
		for k: Projectile.Kind in [Projectile.Kind.BOLT, Projectile.Kind.FIREBALL, Projectile.Kind.BLADE, Projectile.Kind.WAVE, Projectile.Kind.DRILL]:
			var p := Projectile.spawn(hero, k, 1.0)
			p.set_physics_process(false)
			if k == Projectile.Kind.BOLT: Fx.bolt(p, Fx.MANA_HERO)
			elif k == Projectile.Kind.DRILL: Fx.drill(p)
			elif p.cuts(): Fx.blade(p); p.caught_fire.emit()
			else: Fx.fireball(p)
		var z := FirePillar.spawn(hero, Vector3(1, 0, 0))
		z.set_physics_process(false)
		Fx.pillar(z)
		z.erupted.emit()
		var v := Vortex.spawn(hero, Vector3.RIGHT)
		v.set_physics_process(false)
		v.heat = 0.6
		Fx.vortex(v)
		Fx.gust(hero, at, Vector3.RIGHT, [] as Array[Vector3])
		Fx.sweep(hero, [] as Array[Fighter], false, 1.0)
		var r := Rift.spawn(hero, Vector3(-1, 0, 0))
		r.set_physics_process(false)
		Fx.rift(r)
		r.struck.emit([] as Array[Fighter])
		Fx.explosion(at, 2.0, 1.0)
		Fx.fizzle(at, Fx.FIRE, 1.0)
		Fx.punch_hit(at, Vector3.RIGHT, true)
		for c: Color in [Fx.MANA_HERO, Fx.MANA_FOE, Fx.HEAL]: Fx.sparks(at, Vector3.UP, c)
		for i in 12: await get_tree().process_frame
		for m: Mage in [hero, foe]: m.visual().warm(false)
		man.visual().warm(false)
		man.visible = man.is_in_group("fighters")
		for g: String in ["projectiles", "pillars", "vortexes", "rifts"]:
			for n in get_tree().get_nodes_in_group(g): n.queue_free()
		Fx.clear()
		note.hide()
		var tw := black.create_tween()
		tw.tween_property(black, "color:a", 0.0, 0.8)
		tw.tween_callback(black.queue_free)
	menu.open("title")
	Sfx.music(0.5)

func ai() -> AIBrain: return foe.brain as AIBrain
func foe_level() -> AILevel: return AILevel.get_level(level, school)

## Против кого бой, словами.
func against(lv := level, n := band) -> String:
	var men: String = "" if n == 0 else "Рыцарь" if n == 1 else "%d рыцаря" % n
	if lv == 0: return men
	var who := AILevel.get_level(lv, school).title
	return who if n == 0 else "%s и %s" % [who, men.to_lower()]

func _place() -> void:
	said.emit("", "", 0.0)
	Engine.time_scale = 1.0
	Fx.clear()
	for g: String in ["projectiles", "pillars", "vortexes", "rifts"]:
		for n in get_tree().get_nodes_in_group(g): n.queue_free()
	hero.control = false
	foe.control = false
	for k in knights: k.control = false
	_muster()
	_set_up()
	var posted := arena.posted
	hero.reset(arena.hero_at if posted else HERO_AT, arena.foe_at if posted else FOE_AT)
	hero.visual().reset()
	if level > 0:
		var p := arena.spot(0, 1, true) if posted else FOE_AT if band == 0 else FOE_AT + Vector3.FORWARD * 1.4
		foe.reset(p, arena.watch(p) if posted else HERO_AT)
		ai().restart()
	for i in band:
		var p := arena.spot(i, band, false) if posted else Squad.start_at(i, band, HERO_AT, 8.6 if level == 0 else 7.4)
		knights[i].reset(p, arena.watch(p) if posted else HERO_AT)
	for m in enemies(): m.visual().reset()
	squad.gather(knights.slice(0, band), hero, foe if level > 0 else null)
	siege.begin()

## Противник и условия. На тренировке их меняют на ходу, поэтому отдельно от расстановки.
func _set_up() -> void:
	foe.potions_max = foe_level().potions if level > 0 else 0
	ai().fight(hero, foe_level())
	ai().drill = drill if training else AIBrain.Drill.FIGHT
	for m: Mage in [hero, foe]:
		m.endless_hp = training and endless_hp
		m.endless_mana = training and endless_mana
	foe.visual().dress(foe_level())
	for k in knights:
		k.endless_hp = training and endless_hp
		Squad.head(k).mood = [KnightBrain.Mood.STAND, KnightBrain.Mood.STAND, KnightBrain.Mood.WALK, KnightBrain.Mood.FIGHT][drill] if training else KnightBrain.Mood.FIGHT

## Esc или потеря окна: всё замирает, открывается меню. Отдельная клавиша сразу открывает правила.
func pause(page := "pause") -> void:
	if menu.is_open() or state == State.TITLE or not get_window().is_inside_tree(): return
	get_tree().paused = true
	menu.open(page)
	Sfx.music(0.3)

func _resume() -> void:
	get_tree().paused = false
	if state != State.TITLE: _new_rules()
	Input.mouse_mode = Input.MOUSE_MODE_CONFINED_HIDDEN
	Sfx.music(1.0)

func _unhandled_input(e: InputEvent) -> void:
	if e.is_echo() or not e.is_pressed(): return
	if e is InputEventKey and (e as InputEventKey).keycode == KEY_ESCAPE:
		pause()
		get_viewport().set_input_as_handled()
	elif e.is_action("rules") and not (e is InputEventKey and (e as InputEventKey).alt_pressed):
		pause("rules")
		get_viewport().set_input_as_handled()
	elif (state == State.WON or state == State.LOST) and time > (2.2 if state == State.WON else 1.5) and (not siege.on or state == State.WON and e is InputEventKey and (e as InputEventKey).physical_keycode in [KEY_ENTER, KEY_KP_ENTER]) and (e is InputEventKey or (e is InputEventMouseButton and (e as InputEventMouseButton).button_index <= 2)):
		next()

func _set_state(s: State) -> void:
	state = s
	time = 0.0
	state_changed.emit(s)

## Начать бой с выбранным противником.
func start(lv := -1) -> void:
	if lv >= 0: pick = lv
	if training: _write("тренировка")
	_choose()
	Settings.level = level
	Settings.knights = band
	Settings.save()
	Settings.save_kit()
	tries += 1
	training = false
	_begin()
	if siege.on: _go(); Sfx.music(0.45); siege.hello(); return
	_set_state(State.INTRO)
	Sfx.flat("fight")
	Sfx.music(1.0)
	said.emit(against(), "Противник %d из 3" % level if band == 0 else "Блеснул меч: уходи вбок", INTRO + 0.4)

## Тренировка: маги сразу в деле, никто не побеждает, под рукой меню правил.
func train() -> void:
	if training: _write("тренировка")
	_choose()
	training = true
	_begin()
	_go()
	Sfx.music(0.6)
	said.emit("Тренировка", "%s открывает правила боя и настройки мага" % Settings.hint("rules"), 4.0)

## Выбранное в меню становится противником этого боя. Совсем без врагов боя не бывает.
func _choose() -> void:
	if pick == 0 and pack == 0: pack = 1
	level = pick
	band = pack
	school = Settings.school

func _begin() -> void:
	fight_time = 0.0
	camera.cinema = false
	_rules_were = Rules.code()
	_clear_score()
	_place()

func _go() -> void:
	hero.control = true
	for m in enemies(): m.control = true
	_set_state(State.FIGHT)

## Правила поменяли посреди боя: попадания считаем заново, чтобы было видно, что дала правка.
func _new_rules() -> void:
	if training:
		var same := level == pick and band == pack
		_choose()
		if same: _set_up()
		else: _place(); _go()
	if _rules_were == Rules.code(): return
	if training: _write("тренировка")
	_rules_were = Rules.code()
	fight_time = 0.0
	_clear_score()

func reset_score() -> void:
	fight_time = 0.0
	_clear_score()

func _clear_score() -> void:
	for q: Score in [score, foe_score]: q.clear()
	squad.forget()

## Строка в файл с итогами. По ним удобно видеть, чем человек попадает, а чем нет.
func _write(how: String) -> void: if not score.empty(): Settings.note("Итоги боёв.txt", summary(how), true)

## Бой одной строкой: против кого, чем кончился, кто чем попадал и что у кого осталось.
func summary(how: String) -> String:
	var out := PackedStringArray([Time.get_datetime_string_from_system(false, true), against(), how, "%d с" % fight_time, "правила %s" % _rules_were])
	out.append("набор: " + ", ".join(Kit.slots.map(func(id: String) -> String: return (Kit.SKILLS[id][Kit.TITLE] as String).to_lower())))
	out.append("ты: " + score.line())
	var left := "осталось: ты %d и зелий %d" % [hero.hp, hero.potions]
	if level > 0:
		out.append("маг: " + foe_score.line())
		left += ", маг %d и зелий %d" % [foe.hp, foe.potions]
	if band > 0:
		out.append("рыцари: " + squad.line())
		left += ", рыцарей %d" % squad.living().size()
	out.append(left)
	return " | ".join(out)

func _finish(s: State) -> void:
	if state != State.FIGHT: return
	if training:
		await get_tree().create_timer(1.4, false).timeout
		if training and state == State.FIGHT: _place(); _go()
		return
	_write("победа" if s == State.WON else "поражение")
	if siege.on and s == State.WON: siege.cleared(); Sfx.music(0.25); Sfx.heart(0.0); return
	hero.control = hero.alive()
	for m in enemies(): m.control = false
	hero.intent.clear()
	if s == State.WON and level > 0:
		Settings.best = maxi(Settings.best, level)
		Settings.save()
	_set_state(s)
	Sfx.music(0.25)
	Sfx.heart(0.0)
	if siege.on: siege.fell(); return
	await get_tree().create_timer(0.9, false).timeout
	if state != s: return
	if s == State.WON:
		Sfx.flat("win")
		var next_ := _after(s)
		var more := "Дальше: %s" % against(next_.x, next_.y)
		if next_ == Vector2i(level, band): more = "Ты победил всех троих" if band == 0 else "Дальше они же ещё раз"
		said.emit("Победа", "%s. Нажми любую клавишу" % more, 999.0)
	else:
		Sfx.flat("lose")
		said.emit("Ты погиб", "Нажми любую клавишу, чтобы попробовать ещё раз", 999.0)

## Герой погиб на карте со стражей: та же расстановка с начала, без вопросов.
func again() -> void:
	tries += 1
	_begin()
	_go()
	Sfx.music(0.45)

## Знамя взято: победа, но герой волен ходить дальше.
func captured() -> void:
	Settings.best = maxi(Settings.best, level)
	Settings.save()
	_set_state(State.WON)
	Sfx.flat("win")

## Кто следующий (маг, рыцарей): выбранные в меню, иначе после победы на шаг труднее, после смерти те же.
## Без мага растёт число рыцарей, с магом сам маг.
func _after(s: State) -> Vector2i:
	if pick != level or pack != band or s != State.WON: return Vector2i(pick, pack)
	return Vector2i(mini(level + 1, 3), band) if level > 0 else Vector2i(0, mini(band + 1, MOST))

func next() -> void:
	if siege.on: start(pick); return
	var n := _after(state)
	pack = n.y
	start(n.x)

func _process(dt: float) -> void:
	time += dt
	ears.global_position = hero.global_position + Vector3.UP * 1.5
	if state == State.FIGHT: Sfx.heart(clampf(1.0 - hero.hp / 30.0, 0.0, 1.0))
	match state:
		State.INTRO:
			if time >= INTRO: _go()
		State.FIGHT: fight_time += dt

func _exit_tree() -> void:
	if training: _write("тренировка")

func _physics_process(dt: float) -> void:
	if state != State.FIGHT: return
	score.tick(dt)
	foe_score.tick(dt)
