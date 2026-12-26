class_name Duel
extends Node3D
## Ведёт поединок: заставка, вступление, бой, победа или смерть, быстрый повтор. И тренировку: без победы и смерти.

enum State { TITLE, INTRO, FIGHT, WON, LOST }

signal state_changed(s: State)
signal said(big: String, small: String, time: float)

const HERO_AT := Vector3(0, 0, 5.2)
const FOE_AT := Vector3(0, 0, -4.4)
const INTRO := 1.5

@onready var hero: Mage = $Hero
@onready var foe: Mage = $Enemy
@onready var camera: CameraRig = $Camera
@onready var arena: Arena = $Arena
@onready var ears: AudioListener3D = $Ears
@onready var hud: Hud = $Interface/Hud
@onready var menu: Menu = $Interface/Menu

var state := State.TITLE
var level := 1                        ## с кем дерёмся сейчас
var pick := 1                         ## кого выбрали в меню на следующий бой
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
	level = Settings.level
	school = Settings.school
	pick = level
	var pb := PlayerBrain.new()
	pb.camera = camera
	hero.set_brain(pb)
	var ab := AIBrain.new()
	foe.set_brain(ab)
	ab.covers = arena.covers
	ab.view = camera.outside
	camera.target = hero
	hero.died.connect(func(_h: Hit) -> void: _finish(State.LOST))
	foe.died.connect(func(_h: Hit) -> void: _finish(State.WON))
	score = Score.new(hero)
	score.watch(foe)
	foe_score = Score.new(foe)
	foe_score.watch(hero)
	hud.setup(self)
	menu.setup(self)
	menu.closed.connect(_resume)
	get_window().focus_exited.connect(func() -> void: if state == State.FIGHT or state == State.INTRO: pause())
	_place()
	# на заставке маги стоят ближе друг к другу, камера облетает двор
	hero.reset(Vector3(0.3, 0, 2.2), Vector3(0, 0, -5))
	foe.reset(Vector3(0.1, 0, -2.3), Vector3(0, 0, 5))
	camera.cinema = true
	_warm_up()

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

func _place() -> void:
	said.emit("", "", 0.0)
	Engine.time_scale = 1.0
	Fx.clear()
	for g: String in ["projectiles", "pillars", "vortexes", "rifts"]:
		for n in get_tree().get_nodes_in_group(g): n.queue_free()
	hero.control = false
	foe.control = false
	_set_up()
	hero.reset(HERO_AT, FOE_AT)
	foe.reset(FOE_AT, HERO_AT)
	ai().restart()
	for m: Mage in [hero, foe]: m.visual().reset()

## Противник и условия. На тренировке их меняют на ходу, поэтому отдельно от расстановки.
func _set_up() -> void:
	foe.potions_max = foe_level().potions
	ai().fight(hero, foe_level())
	ai().drill = drill if training else AIBrain.Drill.FIGHT
	for m: Mage in [hero, foe]:
		m.endless_hp = training and endless_hp
		m.endless_mana = training and endless_mana
	foe.visual().dress(foe_level())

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
	elif (state == State.WON or state == State.LOST) and time > (2.2 if state == State.WON else 1.5) and (e is InputEventKey or (e is InputEventMouseButton and (e as InputEventMouseButton).button_index <= 2)):
		next()

func _set_state(s: State) -> void:
	state = s
	time = 0.0
	state_changed.emit(s)

## Начать бой с выбранным противником.
func start(lv := 0) -> void:
	if lv > 0: pick = lv
	if training: _write("тренировка")
	level = pick
	school = Settings.school
	Settings.level = level
	Settings.save()
	tries += 1
	training = false
	_begin()
	_set_state(State.INTRO)
	Sfx.flat("fight")
	Sfx.music(1.0)
	said.emit(foe_level().title, "Противник %d из 3" % level, INTRO + 0.4)

## Тренировка: маги сразу в деле, никто не побеждает, под рукой меню правил.
func train() -> void:
	if training: _write("тренировка")
	level = pick
	school = Settings.school
	training = true
	_begin()
	_go()
	Sfx.music(0.6)
	said.emit("Тренировка", "%s открывает правила боя и настройки мага" % Settings.hint("rules"), 4.0)

func _begin() -> void:
	fight_time = 0.0
	camera.cinema = false
	_rules_were = Rules.code()
	for q: Score in [score, foe_score]: q.clear()
	_place()

func _go() -> void:
	hero.control = true
	foe.control = true
	_set_state(State.FIGHT)

## Правила поменяли посреди боя: попадания считаем заново, чтобы было видно, что дала правка.
func _new_rules() -> void:
	if training:
		level = pick
		school = Settings.school
		_set_up()
	if _rules_were == Rules.code(): return
	if training: _write("тренировка")
	_rules_were = Rules.code()
	fight_time = 0.0
	for q: Score in [score, foe_score]: q.clear()

func reset_score() -> void:
	fight_time = 0.0
	for q: Score in [score, foe_score]: q.clear()

## Строка в файл с итогами. По ним удобно видеть, чем человек попадает, а чем нет.
func _write(how: String) -> void:
	if score.empty(): return
	var at := Time.get_datetime_string_from_system(false, true)
	Settings.note("Итоги боёв.txt", "%s | %s | %s | %d с | правила %s | набор: %s | ты: %s | маг: %s | осталось: ты %d и зелий %d, маг %d и зелий %d" % [at, foe_level().title, how, fight_time, _rules_were, ", ".join(Kit.slots.map(func(id: String) -> String: return (Kit.SKILLS[id][Kit.TITLE] as String).to_lower())), score.line(), foe_score.line(), hero.hp, hero.potions, foe.hp, foe.potions], true)

func _finish(s: State) -> void:
	if state != State.FIGHT: return
	if training:
		await get_tree().create_timer(1.4, false).timeout
		if training and state == State.FIGHT: _place(); _go()
		return
	_write("победа" if s == State.WON else "поражение")
	hero.control = hero.alive()
	foe.control = false
	hero.intent.clear()
	if s == State.WON:
		Settings.best = maxi(Settings.best, level)
		Settings.save()
	_set_state(s)
	Sfx.music(0.25)
	Sfx.heart(0.0)
	await get_tree().create_timer(0.9, false).timeout
	if state != s: return
	if s == State.WON:
		Sfx.flat("win")
		var more := "Дальше: %s" % AILevel.get_level(_after(s), Settings.school).title if level < 3 or pick != level else "Ты победил всех троих"
		said.emit("Победа", "%s. Нажми любую клавишу" % more, 999.0)
	else:
		Sfx.flat("lose")
		said.emit("Ты погиб", "Нажми любую клавишу, чтобы попробовать ещё раз", 999.0)

## Кто следующий: выбранный в меню, иначе после победы следующий по силе, после смерти тот же.
func _after(s: State) -> int:
	if pick != level: return pick
	return mini(level + 1, 3) if s == State.WON else level

func next() -> void: start(_after(state))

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
