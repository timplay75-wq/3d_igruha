class_name Duel
extends Node3D
## Ведёт бой: заставка, вступление, бой, победа или смерть, быстрый повтор. И тренировку: без победы и смерти.
## Кто против героя, лежит в Roster, на какой карте, в Settings.map. То и другое выбирают в меню.

enum State { TITLE, INTRO, FIGHT, WON, LOST }

signal state_changed(s: State)
signal said(big: String, small: String, time: float)
signal joined(who: Fighter)           ## такого врага ещё не было: экрану пора его узнать

const INTRO := 1.5
const MAGE := preload("res://scenes/mage_enemy.tscn")
const LITTER: Array[String] = ["projectiles", "pillars", "vortexes", "rifts", "fields"]   ## что остаётся от прошлого боя

static var hurry := false             ## съёмка для проверок: без прогрева эффектов, он там занимает полминуты

@onready var hero: Mage = $Hero
@onready var camera: CameraRig = $Camera
@onready var ears: AudioListener3D = $Ears
@onready var hud: Hud = $Interface/Hud
@onready var menu: Menu = $Interface/Menu

var _rate := Engine.physics_ticks_per_second   ## шагов в секунду в обычном бою
var arena: Place
var state := State.TITLE
var crew: Array[Dictionary] = []      ## список врагов этого боя, выбранный на следующий лежит в Roster.list
var team: Array[Fighter] = []         ## они сами, в том же порядке
var mages: Array[Mage] = []           ## из них маги
var knights: Array[Knight] = []       ## и все остальные
var squad := Squad.new()
var siege := Siege.new()
var time := 0.0                       ## сколько идёт текущее состояние
var fight_time := 0.0
var tries := 0

var visiting := false                 ## герой в деревне: врагов нет
var village := VillageLife.new()
var journey := Journey.new()          ## общая карта: сцены, свет, звуки
var raid := Raid.new()                ## солдаты в деревне
var homecoming := Homecoming.new()    ## и что бывает, когда её отбили
var training := false
var drill := AIBrain.Drill.DODGE      ## что делает маг на тренировке
var endless_hp := true
var endless_mana := false
var foe_skill := ""                   ## какой скилл маги повторяют на тренировке. Пусто: решают сами
var foe_gap := 2.0                    ## с какой паузой
var foe_mode := Mage.Mode.NONE        ## огненные у них атаки, ледяные или обычные
var score: Score                      ## попадания героя
var foe_scores := {}                  ## маг: его попадания
var _pool := {}                       ## вид врага: все такие, кого уже создали
var _rules_were := ""
var _books := {}                      ## набор скиллов каждого мага в этом бою

# коротко, для боя с одним магом и рыцарями: кто первый маг, каким он выбран, сколько рыцарей
var foe: Mage:
	get: return mages[0] if not mages.is_empty() else _fighter(Roster.MAGE, 0) as Mage
var level: int:
	get:
		var of := crew.filter(func(q: Dictionary) -> bool: return q.kind == Roster.MAGE)
		return of[0].level if not of.is_empty() else 0
var band: int:
	get: return knights.size()
var pick: int:
	get: return Settings.level
	set(v): Settings.level = v
var pack: int:
	get: return Settings.knights
	set(v): Settings.knights = v
var foe_score: Score:
	get: return foe_scores[foe]

func _ready() -> void:
	Fx.world = $Effects
	var pb := PlayerBrain.new()
	pb.camera = camera
	hero.set_brain(pb)
	hero.suit_up()
	camera.target = hero
	hero.died.connect(func(_h: Hit) -> void: _finish(State.LOST))
	hero.perfected.connect(func(k: Perfect.Kind, at: Vector3) -> void: Fx.perfect(hero, k, at))
	hero.shield_broken.connect(func(_h: Hit) -> void: Fx.shield_break(hero.global_position, true))
	score = Score.new(hero)
	add_child(squad)
	hud.setup(self)
	add_child(siege)
	siege.setup(self, $Interface, menu)
	add_child(village)
	village.setup(self, $Interface, menu)
	add_child(journey)
	add_child(raid)
	raid.setup(self)
	journey.setup(self, $Interface)
	add_child(homecoming)
	homecoming.setup(self, $Interface)
	journey.bands.won.connect(func(id: String) -> void:
		if id == "cart": deed("healer")
		elif id == "outpost": deed("outpost")
		elif id.begins_with("village") and journey.bands.done.has("village"): deed("village"))
	menu.setup(self)
	menu.closed.connect(_resume)
	get_window().focus_exited.connect(func() -> void: if state == State.FIGHT or state == State.INTRO: pause())
	for a in OS.get_cmdline_user_args(): if a.begins_with("map=") and Maps.has(a.substr(4)): Settings.map = a.substr(4)
	parade()
	camera.cinema = true
	_warm_up()

# ================================================================ карта
## Где герой сейчас: в деревне или на карте, выбранной в меню.
func where() -> String: return Maps.WORLD if Story.on else Maps.VILLAGE if visiting else Settings.map

func _same_map() -> bool: return arena.id == where() and arena.look == Maps.look_of(where())

## Ставит нужную карту. Если она уже стоит, ничего не трогает.
func _build_map() -> void:
	if arena and _same_map(): return
	siege.garrison.stop()
	if arena: arena.free()
	arena = Maps.build(where())
	arena.hero = hero
	add_child(arena)
	arena.light_up($WorldEnvironment.environment, $Moon)
	camera.show_at = arena.show_at
	for kind: String in _pool: for f: Fighter in _pool[kind]: _brief(f)

## Выбрали карту в меню. На заставке она меняется сразу, посреди боя ждёт следующего.
func choose_map(id: String) -> void:
	if id == Settings.map or not Maps.has(id): return
	await _show_map(id)

## Взяли готовый лагерь: его форма и его гоблины.
func choose_camp(plan: Dictionary) -> void:
	Camps.now = plan
	Camps.look = plan.look
	Roster.all[plan.map] = Camps.crew(plan.kinds)
	await _show_map(plan.map)

func _show_map(id: String) -> void:
	Settings.map = id
	Settings.save_roster()
	if state != State.TITLE: return
	var c := _curtain(Maps.title_of(id))
	for i in 2: await get_tree().process_frame
	parade()
	_lift(c, 0.4)

## Чёрный занавес с надписью: за ним видеокарта готовит то, чего ещё не показывала.
func _curtain(text: String) -> ColorRect:
	var black := ColorRect.new()
	black.color = Color(0.015, 0.02, 0.03)
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	var note := Look.label(text, 32, Look.TEXT, Look.DIM)
	note.set_anchors_preset(Control.PRESET_FULL_RECT)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	black.add_child(note)
	$Interface.add_child(black)
	$Interface.move_child(black, menu.get_index())      # открытое меню остаётся на виду
	return black

func _lift(black: ColorRect, sec: float) -> void:
	for i in 4: await get_tree().process_frame
	black.get_child(0).hide()
	var tw := black.create_tween()
	tw.tween_property(black, "color:a", 0.0, sec)
	tw.tween_callback(black.queue_free)

# ================================================================ враги
## Кто из врагов на поле. Остальных как будто нет вовсе.
func enemies() -> Array[Fighter]: return team

## n-й боец такого вида. Готовых держим и между боями, нового создаём, только когда их не хватило.
func _fighter(kind: String, n: int) -> Fighter:
	var all: Array = _pool.get_or_add(kind, [])
	while all.size() <= n: all.append(_recruit(kind))
	return all[n]

func _recruit(kind: String) -> Fighter:
	var f: Fighter
	if kind == Roster.MAGE or kind in Foes.MAGIC:
		f = Foes.caster(kind) if kind in Foes.MAGIC else MAGE.instantiate() as Mage
		add_child(f)
		if f.brain == null: f.set_brain(AIBrain.new())
		foe_scores[f] = Score.new(f as Mage)
		(foe_scores[f] as Score).watch(hero)
	else:
		f = Foes.make(kind)
		add_child(f)
		squad.count(f as Knight)
	_brief(f)
	score.watch(f)
	f.died.connect(func(_h: Hit) -> void: if not Story.on and team.all(func(q: Fighter) -> bool: return not q.alive()): Fx.moment(f.global_position, 0.10, 0.8, true); _finish(State.WON))
	f.died.connect(func(_h: Hit) -> void: _pay(f))
	f.hurt.connect(func(h: Hit, _d: float) -> void: if h.full and h.source == hero: Fx.full_hit(f.global_position))
	# раскол разбил лёд на враге, а удар героя сломал чужой щит
	f.hurt.connect(func(h: Hit, _d: float) -> void: if h.cracked and h.kind == Hit.Kind.ICE: Fx.moment(f.global_position))
	if f is Mage: (f as Mage).shield_broken.connect(func(h: Hit) -> void: if h.source == hero: Fx.shield_break(f.global_position, false, h.full))
	elif f is ShieldKnight: (f as ShieldKnight).opened.connect(func(h: Hit) -> void: if h.source == hero: Fx.shield_break(f.global_position, false, h.full))
	f.appear(false)
	joined.emit(f)
	return f

## За убитого врага платят, но только в настоящем бою.
func _pay(f: Fighter) -> void:
	if training or visiting or not f in team: return
	var n := Purse.worth(crew[team.find(f)])
	Purse.earn(n)
	Fx.word(f.global_position + Vector3.UP * 1.3, "+%d" % n, Color(1.0, 0.82, 0.38))
	Fx.sparks(f.global_position + Vector3.UP * 0.8, Vector3.UP, Color(1.0, 0.72, 0.25), 12, 4.5, 50.0, 0.8, 0.7)
	Sfx.play("coins", f.global_position, -4.0)
	if not Story.on: return
	var xp := _learn(Level.worth(crew[team.find(f)]), journey.bands.name_of(f))
	if xp > 0: Fx.word(f.global_position + Vector3.UP * 1.85, "+%d XP" % xp, Look.XP)

## Опыт за задание или отбитое место: список в Level.DEEDS.
func deed(id: String) -> void: if Story.on: _learn(Level.prize(id), id)

func _learn(n: int, why: String) -> int:
	var was := Level.level
	n = Level.gain(n, why)
	if Level.level == was: return n
	hero.suit_up()
	if hero.alive(): hero.hp += Level.HP * (Level.level - was); hero.gain(Level.MANA * (Level.level - was))
	Sfx.play("mana_wake", hero.chest(), 1.0)
	Fx.ring(hero.global_position, 2.0, Look.XP, 0.9, 1.6)
	Fx.sparks(hero.chest(), Vector3.UP, Look.XP, 26, 2.6, 80.0, 0.8, 1.1, 0.5)
	said.emit("Уровень %d" % Level.level, "Здоровья и маны чуть больше. %s: есть очко навыков" % Settings.hint("tree"), 4.0)
	return n

## Рассказывает врагу, где на этой карте камни и где край экрана игрока.
func _brief(f: Fighter) -> void:
	if f.brain is AIBrain:
		(f.brain as AIBrain).covers = arena.covers
		(f.brain as AIBrain).view = _unseen
	elif f.brain is KnightBrain:
		(f.brain as KnightBrain).covers = arena.covers
		(f.brain as KnightBrain).view = _unseen

## Выводит на поле тех, кто в списке, и прячет остальных. bare: на заставке обычной игры врагов нет.
func _muster(bare := false) -> void:
	crew.assign([] if visiting or Story.on and bare else journey.bands.crew() if Story.on else Roster.list.duplicate(true))
	# толпа при полной частоте тормозила бы, а между шагами движок сглаживает сам. На общей карте дальние шайки спят (Bands)
	Engine.physics_ticks_per_second = mini(_rate, 60) if crew.size() > Roster.CROWD and not Story.on else _rate
	team.clear()
	mages.clear()
	knights.clear()
	var got := {}
	for q in crew:
		var n: int = got.get(q.kind, 0)
		got[q.kind] = n + 1
		var f := _fighter(q.kind, n)
		team.append(f)
		if f is Mage: mages.append(f as Mage)
		else: knights.append(f as Knight)
	for kind: String in _pool:
		for i in (_pool[kind] as Array).size():
			var f: Fighter = _pool[kind][i]
			if f.is_in_group("fighters") != (i < int(got.get(kind, 0))): f.appear(i < int(got.get(kind, 0)))

## На сколько метров точка за краем экрана. Кого не видно под крышей, тот тоже за краем.
func _unseen(p: Vector3) -> float: return maxf(camera.outside(p), 3.0 if arena.hidden(p) else 0.0)
func shown(m: Fighter) -> bool: return not arena.hidden(m.global_position) and not (siege.on and siege.garrison.calm(m)) and not journey.bands.calm(m)

func ai(m: Mage = foe) -> AIBrain: return m.brain as AIBrain
## Каким выбран i-й враг и какие у него в этом бою скиллы.
func level_of(i: int) -> AILevel:
	if crew[i].kind in Foes.MAGIC: return Foes.level(crew[i].kind)
	var l := AILevel.get_level(crew[i].level, crew[i].school, crew[i].temper)
	l.kit = _book(i)
	return l

## Набор i-го мага. Раздаётся один раз и держится, пока враг тот же: проиграл и пробуешь снова, у него то же самое.
func _book(i: int) -> Array[String]:
	if Balance.FOE_KIT == 0 or crew[i].kind != Roster.MAGE: return []
	var key := "%d %d %d" % [i, crew[i].level, crew[i].school]
	if not _books.has(key): _books[key] = Spellbook.deal(crew[i].school, crew[i].level)
	return _books[key]
func foe_level() -> AILevel: return ai().lvl
func _kit_of(m: Mage) -> Array[String]: return ai(m).lvl.kit if m.brain is AIBrain else [] as Array[String]

## Против кого бой, словами.
func against() -> String: return Roster.words(crew)

## На заставке все стоят ближе друг к другу, камера облетает двор. Кого выбрали в меню, тот и вышел.
func parade() -> void:
	Settings.save_roster()
	if state != State.TITLE: return
	_build_map()
	siege.garrison.stop()
	_muster(true)
	var o := arena.show_at
	hero.reset(o + Vector3(0.3, 0, 2.2), o + Vector3(0, 0, -5))
	var m := 0
	var k := 0
	var alone := mages.is_empty()
	var taken: Array[Vector3] = [hero.global_position]
	for i in team.size():
		# маги в середине, рыцари вокруг них, дальние ряды левее и правее
		var at := Vector3(0.1, 0, -2.3)
		if team[i] is Mage:
			if m > 0: at = Vector3([0, -2.2, 2.4, -4.4, 4.7, -6.4][m % 6], 0, -2.7 - 0.5 * m)
			m += 1
		else:
			var side := 1.0 if k % 2 == 0 else -1.0
			at = Vector3(side * (1.9 + 1.6 * (k / 2)) + 0.2, 0, -2.6 - 0.65 * k) if not alone else Vector3(0.6 + side * (k + 1) / 2 * 1.9 * (1.0 if k > 0 else 0.0), 0, -2.2 - 0.5 * k)
			if m > 1 and not alone: at.z -= 1.6
			k += 1
		taken.append(arena.beside(o + at, taken))
		team[i].reset(taken[-1], o + Vector3(0, 0, 4))
		if team[i] is Mage: team[i].visual().dress(level_of(i))
		team[i].visual().reset()

## Первый показ каждого эффекта заставляет видеокарту собрать шейдер, это рывок на долю секунды.
## Поэтому показываем всё сразу под чёрным экраном, до заставки.
func _warm_up() -> void:
	if DisplayServer.get_name() != "headless" and not hurry:
		var black := _curtain("Готовлю эффекты…")
		# сначала надпись, потом работа для видеокарты: при первом запуске она занимает несколько секунд
		get_viewport().disable_3d = true
		for i in 3: await get_tree().process_frame
		get_viewport().disable_3d = false
		var at := arena.show_at + Vector3.UP
		var man := _fighter("sword", 0)
		var all: Array[Fighter] = [hero, foe]
		for id: String in Foes.LIST: all.append(_fighter(id, 0))
		for f in all:
			if not f.is_in_group("fighters"): f.global_position = arena.show_at
			f.visible = true
			f.visual().warm(true)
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
		# все виды рассечения: переключить их можно и посреди боя
		var look := Balance.RIFT_LOOK
		for i in 3:
			Balance.RIFT_LOOK = i
			var r := Rift.spawn(hero, Vector3(-1, 0, 0))
			r.set_physics_process(false)
			Fx.rift(r)
			r.struck.emit([] as Array[Fighter])
		Balance.RIFT_LOOK = look
		Fx.explosion(at, 2.0, 1.0)
		Fx.fizzle(at, Fx.FIRE, 1.0)
		Fx.punch_hit(at, Vector3.RIGHT, true)
		for c: Color in [Fx.MANA_HERO, Fx.MANA_FOE, Fx.HEAL]: Fx.sparks(at, Vector3.UP, c)
		for id: String in Spells.FILES: hero.spell(id).warm()
		for i in 12: await get_tree().process_frame
		for f in all: f.visual().warm(false); f.visible = f.is_in_group("fighters")
		for g in LITTER: for n in get_tree().get_nodes_in_group(g): n.queue_free()
		Fx.clear()
		_lift(black, 0.8)
	menu.open("title")
	Sfx.music(0.5)

## Убирает с карты всё, что осталось от боя.
func clean_up() -> void:
	Fx.clear()
	# до конца кадра они ещё живы: останавливаем, чтобы напоследок ничего не оставили на земле
	for g in LITTER: for n in get_tree().get_nodes_in_group(g): n.process_mode = Node.PROCESS_MODE_DISABLED; n.queue_free()

## Расставляет всех заново.
func _place() -> void:
	said.emit("", "", 0.0)
	Engine.time_scale = 1.0
	clean_up()
	hero.control = false
	for f in team: f.control = false
	if not _same_map(): _lift(_curtain(Maps.title_of(where())), 0.4)
	_build_map()
	_muster()
	arena.layout = Settings.posts
	arena.restart()
	_set_up()
	hero.reset(arena.hero_at, arena.foe_at)
	hero.visual().reset()
	var posts := arena.posts(crew)
	for i in team.size():
		team[i].control = false
		team[i].reset(posts[i], arena.watch(posts[i]) if arena.posted else arena.hero_at)
		team[i].visual().reset()
	for m in mages:
		if not m.brain is AIBrain: continue
		ai(m).restart()
		if training: m.set_mode(foe_mode)                              # reset режим погасил
	if not Story.on: squad.gather(knights.duplicate(), hero, mages)
	siege.begin()
	village.begin()

## Противники и условия. На тренировке их меняют на ходу, поэтому отдельно от расстановки.
func _set_up() -> void:
	for i in team.size():
		var f := team[i]
		f.endless_hp = training and endless_hp
		if f is Mage:
			(f as Mage).endless_mana = training and (endless_mana or foe_skill != "")
			f.mercy = Balance.SHAMAN_MERCY if f is GoblinShaman else Balance.FOE_MATES if mages.size() > 1 else 1.0
			f.visual().dress(level_of(i))
			if not f.brain is AIBrain: continue
			ai(f as Mage).fight(hero, level_of(i))
			ai(f as Mage).drill = drill if training else AIBrain.Drill.FIGHT
			ai(f as Mage).teach(foe_skill if training else "", foe_gap)
			(f as Mage).set_mode(foe_mode if training else Mage.Mode.NONE)
		else: Squad.head(f as Knight).mood = [KnightBrain.Mood.STAND, KnightBrain.Mood.STAND, KnightBrain.Mood.WALK, KnightBrain.Mood.FIGHT][drill] if training else KnightBrain.Mood.FIGHT
	hero.suit_up()
	hero.endless_hp = training and endless_hp or visiting
	hero.endless_mana = training and endless_mana

# ================================================================ ход боя
## Esc или потеря окна: всё замирает, открывается меню. Отдельная клавиша ведёт прямо в настройки боя.
func pause(page := "pause") -> void:
	if menu.is_open() or state == State.TITLE or not get_window().is_inside_tree(): return
	get_tree().paused = true
	menu.open(page)
	Sfx.music(0.3)

## Идёт бой: вещи, скиллы и пассивки пока не меняют.
func fighting() -> bool:
	if state != State.INTRO and state != State.FIGHT or training or visiting: return false
	return journey.bands.fighting() if Story.on else siege.garrison.fighting() if siege.on else true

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
	elif Story.on and state == State.FIGHT and e.is_action("quicksave"):
		quicksave()
		get_viewport().set_input_as_handled()
	elif Story.on and e.is_action("rules"): return                       # этой страницы здесь нет
	elif e.is_action("rules") and not (e is InputEventKey and (e as InputEventKey).alt_pressed):
		pause(menu.last)
		get_viewport().set_input_as_handled()
	elif BookTabs.asked(e) != "":
		if not homecoming.busy and not village.busy() and not journey.busy(): pause(BookTabs.asked(e))
		get_viewport().set_input_as_handled()
	elif _asks_next(e): next()

## После боя любая клавиша зовёт следующий. На карте со стражей герой ещё ходит, поэтому только Enter.
func _asks_next(e: InputEvent) -> bool:
	if state != State.WON and state != State.LOST or time < (2.2 if state == State.WON else 1.5): return false
	if siege.on: return state == State.WON and e is InputEventKey and (e as InputEventKey).physical_keycode in [KEY_ENTER, KEY_KP_ENTER]
	return e is InputEventKey or e is InputEventMouseButton and (e as InputEventMouseButton).button_index <= 2

func _set_state(s: State) -> void:
	state = s
	time = 0.0
	state_changed.emit(s)

## Начать бой с теми, кто выбран в меню. lv: коротко, каким должен быть первый маг, 0 без мага.
func start(lv := -1) -> void:
	if lv >= 0: Settings.level = lv
	if training: _write("тренировка")
	_choose()
	Settings.save()
	Settings.save_kit()
	tries += 1
	training = false
	visiting = false
	_begin()
	if siege.on: _go(); Sfx.music(0.45); siege.hello(); return
	_set_state(State.INTRO)
	Sfx.flat("fight")
	Sfx.music(1.0)
	said.emit(against(), _hint(), INTRO + 0.4)

## На что смотреть в этом бою. Подсказки разных врагов идут по очереди.
func _hint() -> String:
	if knights.is_empty() and mages.size() == 1: return "Противник %d из 3" % level if _kit_of(mages[0]).is_empty() else "Умеет: " + Spellbook.words(_kit_of(mages[0]))
	var all := PackedStringArray()
	if mages.size() > 1: all.append("Не стой между магами, держи их с одной стороны")
	for id: String in Foes.HINTS: if Roster.count(id, crew) > 0: all.append(Foes.HINTS[id])
	return all[tries % all.size()] if not all.is_empty() else ""

## Тренировка: враги сразу в деле, никто не побеждает, под рукой меню правил.
func train() -> void:
	if training: _write("тренировка")
	_choose()
	training = true
	visiting = false
	if menu.last == "rules": menu.last = "practice"                     # пока никуда не заходил, клавиша ведёт к заданию
	_begin()
	_go()
	Sfx.music(0.6)
	said.emit("Тренировка", "%s открывает задание магу, противников и магию" % Settings.hint("rules"), 4.0)

## В деревню: врагов там нет, поэтому ни победы, ни смерти.
func visit() -> void:
	if training: _write("тренировка")
	training = false
	visiting = true
	_begin()
	_go()
	Sfx.music(0.2)
	said.emit(arena.title, "Здесь мирно: магия действует только на площадке с манекенами", 4.5)

## Обычная игра с начала: герой в пещере, ничего не выбирают.
func play(fresh := true) -> void:
	training = false
	visiting = false
	homecoming.stop()
	if fresh: journey.forget(); homecoming.forget()
	if fresh: Save.part()
	_enter(fresh)

func _enter(fresh: bool, saved := {}) -> void:
	_begin()
	_go()
	journey.begin(fresh, saved)
	if Story.stage == Story.Stage.HOME: village.begin()                 # теперь герой на своём месте
	raid.begin()
	homecoming.begin()
	Sfx.music(0.12)

## Продолжить с сохранения.
func resume(q: Dictionary) -> void:
	training = false
	visiting = false
	homecoming.stop()
	Save.restore(self, q)
	homecoming.recall()
	hero.equip()
	Save.part()
	_enter(false, q)

func autosave() -> void: if Save.auto(Save.take(self)): hud.note("Игра сохранена")

## Сохранить самому. Получилось ли.
func quicksave() -> bool:
	var no := Save.blocked(self)
	if no == "" and not Save.write(Save.QUICK, Save.take(self)): no = "Не удалось записать сохранение"
	hud.note(no if no != "" else "Игра сохранена")
	Sfx.flat("no_mana" if no != "" else "coins", -8.0)
	return no == ""

## Из игры на заставку.
func leave() -> void:
	get_tree().paused = false
	homecoming.stop()
	journey.stop()
	_set_state(State.TITLE)
	hero.control = false
	parade()
	camera.cinema = true
	menu.open("title")
	Sfx.music(0.5)

## Совсем без врагов боя не бывает.
func _choose() -> void:
	if Roster.list.is_empty(): Roster.add("sword")
	Settings.save_roster()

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

## Правила или врагов поменяли посреди боя: попадания считаем заново, чтобы было видно, что дала правка.
func _new_rules() -> void:
	hero.suit_up()
	if training:
		var same := crew == Roster.list and arena.id == Settings.map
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
	score.clear()
	for m: Mage in foe_scores: (foe_scores[m] as Score).clear()
	squad.forget()

## Строка в файл с итогами. По ним удобно видеть, чем человек попадает, а чем нет.
func _write(how: String) -> void: if not score.empty(): Settings.note("Итоги боёв.txt", summary(how), true)

## Бой одной строкой: где, против кого, чем кончился, кто чем попадал и что у кого осталось.
func summary(how: String) -> String:
	var who := against()
	if mages.size() > 1: who += " (%s)" % ", ".join(range(mages.size()).map(func(i: int) -> String: return ai(mages[i]).lvl.title.to_lower()))
	var out := PackedStringArray([Time.get_datetime_string_from_system(false, true), who, how, "%d с" % fight_time, "правила %s" % _rules_were])
	if arena.id != "arena": out.insert(1, arena.title)
	out.append("набор: " + ", ".join(Kit.slots.filter(func(id: String) -> bool: return id != "").map(func(id: String) -> String: return Kit.name_of(id).to_lower())))
	out.append("ты: " + score.line())
	var left := "осталось: ты %d и зелий %d" % [hero.hp, hero.potions]
	for i in mages.size():
		var name_ := "маг" if mages.size() == 1 else "маг %d" % (i + 1)
		if not _kit_of(mages[i]).is_empty(): out.append("%s умел: %s" % [name_, Spellbook.words(_kit_of(mages[i]))])
		out.append("%s: %s" % [name_, (foe_scores[mages[i]] as Score).line()])
		left += ", %s %d и зелий %d" % [name_, mages[i].hp, mages[i].potions]
	if not knights.is_empty():
		out.append("рыцари: " + squad.line())
		left += ", рыцарей %d" % knights.filter(func(k: Knight) -> bool: return k.alive()).size()
	out.append(left)
	return " | ".join(out)

func _finish(s: State) -> void:
	if state != State.FIGHT: return
	if training:
		await get_tree().create_timer(1.4, false).timeout
		if training and state == State.FIGHT: _place(); _go()
		return
	_write("победа" if s == State.WON else "поражение")
	if s == State.WON or Balance.FOE_KIT == 1: _books.clear()
	if siege.on and s == State.WON: siege.cleared(); Sfx.music(0.25); Sfx.heart(0.0); return
	hero.control = hero.alive()
	for m in enemies(): m.control = false
	hero.intent.clear()
	_set_state(s)
	Sfx.music(0.25)
	Sfx.heart(0.0)
	if siege.on: siege.fell(); return
	await get_tree().create_timer(0.9, false).timeout
	if state != s: return
	if s == State.WON:
		Sfx.flat("win")
		var then := _after(s)
		said.emit("Победа", "%s. Нажми любую клавишу" % ("Дальше они же ещё раз" if then == crew else "Дальше: " + Roster.words(then)), 999.0)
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
	_set_state(State.WON)
	Sfx.flat("win")

## Кто следующий: после победы те же на шаг труднее, если так выбрано. После смерти те же. Поменяли в меню, значит кого выбрали.
func _after(s: State) -> Array[Dictionary]:
	return Roster.harder(crew) if s == State.WON and Settings.grow and Roster.list == crew else Roster.list

func next() -> void:
	if Story.on: play(false); return
	# после лагеря сразу новый, такого же размера и сложности
	if siege.on and arena.wild and state == State.WON and Camps.untouched(): choose_camp(Camps.deal(Camps.now.size, Camps.now.step, 1)[0])
	if not siege.on: Roster.list = _after(state)
	start()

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
	for m in mages: (foe_scores[m] as Score).tick(dt)
