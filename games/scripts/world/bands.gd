class_name Bands
extends Node
## Шайки на общей карте, список в OpenWorld.BANDS. Каждая сама по себе: свой пост, своя тревога, свой отряд, другая о ней не знает.
## Лагерь: двое с дубинками и двое с камнями у костра. Перебил их, у огня можно отогреться и залечить раны.
## Телега: хобгоблин и двое обычных, купол, под которым сидит лекарь, ломают двое. Их слышно с тропы. Отбил его, и он отдаст первое зелье.
## Дорога: гоблины сидят в кустах, пока герой не зайдёт между ними, и выскакивают все разом. Дальше солдаты у костра. Шайки деревни ведёт сама деревня.

const SIGHT := 0.75                   ## гоблины видят ближе рыцарей
const HEARD_FROM := 37.0              ## с этого места тропы (x) слышен бой
const EARSHOT := 11.0                 ## дальше этого шум приходит с той стороны, но не глохнет совсем
const CALLS := 26.0                   ## ближе этого слышно, как зовут на помощь
const WARM := 2.6                     ## столько от костра греет
const SPRING := 101.0                 ## герой дошёл до этого x: засада выскакивает
const SLEEPS := 46.0                  ## шайка дальше этого от героя замирает целиком, чтобы не тратить процессор
const PAST := 85.0                    ## ушёл сюда, не поговорив: лекарь шлёт огонёк вдогонку
const HEALS := 22.0                   ## здоровья в секунду

signal won(id: String)                 ## перебита целиком
signal captured(id: String)            ## знамя аванпоста теперь у героя
signal saved_him                       ## лекарь отдал огонёк и исчез

class Band:
	var id := ""
	var plan := {}                    ## строка из OpenWorld.BANDS
	var mid := Vector3.ZERO
	var asleep := false
	var foes: Array[Fighter] = []
	var garrison := Garrison.new()
	var squad := Squad.new()
	var marks := GuardMarks.new()
	var beat := {}                    ## пост: когда ударит снова
	var who: Array[int] = []          ## каким по счёту в списке стоит каждый из foes
	var lost: Array[int] = []         ## кого убили ещё до загрузки: их на карте нет
	func over() -> bool: return foes.all(func(f: Fighter) -> bool: return not f.alive())

var duel: Duel
var hero: Mage
var world: OpenWorld
var all: Array[Band] = []
var camp: Band
var cart: Band
var ambush: Band
var fire: Band
var done := {}                        ## шайки, которых больше не будет, даже если герой погибнет
var saved: bool:                      ## лекарь спасён: дальше гоблинов нет ни там, ни тут
	get: return done.has("cart")
var on := false
var warm := false
var _won := {}
var _back := {}                       ## из сохранения: какие шайки уже перебиты
var _gone := {}                       ## и кого в остальных нет, шайка: номера
var _called := false
var _cry := 0.0
var _rustle := 1.0

func setup(d: Duel, face: CanvasLayer) -> void:
	duel = d
	hero = d.hero
	for plan in OpenWorld.BANDS:
		var b := Band.new()
		b.id = plan.id
		b.plan = plan
		for p: Vector2 in plan.spots: b.mid += BuiltArena.v3(p) / plan.spots.size()
		all.append(b)
		add_child(b.garrison)
		add_child(b.squad)
		if not b.plan.kinds.has("sword") and not b.plan.kinds.has("heavy"): b.garrison.sight = SIGHT; b.garrison.together = true; b.marks.cry = "hurt"
		b.marks.setup(b.garrison, d.siege.trophy, d.camera, hero)
		b.marks.leads = b.id == Fort.ID
		b.marks.hide()
		face.add_child(b.marks)
		face.move_child(b.marks, d.menu.get_index())
		b.garrison.noticed.connect(func(_f: Fighter) -> void: Sfx.music(1.0))
		b.garrison.calmed.connect(func() -> void: Sfx.music(0.12))
		var land: Rect2 = plan.land
		b.garrison.land = func(p: Vector3) -> bool: return land.has_point(BuiltArena.v2(p))
	camp = band("camp"); cart = band("cart"); ambush = band("ambush"); fire = band("fire")
	cart.garrison.pastime = _beat
	d.siege.trophy.taken.connect(_take)
	ambush.garrison.sight = 0.25                                         # из куста видно плохо, их поднимает _spring
	d.village.gift.connect(func(_v: Villager) -> void: _give())
	d.village.left_us.connect(func(_v: Villager) -> void: _depart())

func band(id: String) -> Band:
	for b in all: if b.id == id: return b
	return null
func of(f: Fighter) -> Band:
	for b in all: if f in b.foes: return b
	return null

## Новая игра: все снова на местах.
func forget() -> void:
	done.clear()
	Story.taken.clear()
	_back = {}
	_gone = {}

# ------------------------------------------------------------ сохранения
func beaten() -> Array: return _won.keys()

## Кто убит, шайка: номера по списку.
func dead() -> Dictionary:
	var out := {}
	for b in all:
		if done.has(b.id): continue
		var n: Array = b.lost.duplicate()
		for i in b.foes.size(): if not b.foes[i].alive(): n.append(b.who[i])
		if not n.is_empty(): out[b.id] = n
	return out

## При следующей расстановке убитые не вернутся.
func recall(won_: Dictionary, gone: Dictionary) -> void:
	_back = won_
	_gone = gone

func _here(b: Band) -> Array: return range(b.plan.kinds.size()).filter(func(i: int) -> bool: return not (_gone.get(b.id, []) as Array).has(i))

## Имя этого врага на карте, одно и то же в каждой попытке. Пусто: он не из шайки.
func name_of(f: Fighter) -> String:
	var b := of(f)
	return "%s/%d" % [b.id, b.who[b.foes.find(f)]] if b else ""

## Ближе near есть те, с кем ещё драться, и они пока не заметили: их шайки.
func ahead(near: float) -> Array[Band]:
	return all.filter(func(b: Band) -> bool: return not b.foes.is_empty() and not b.over() and not b.garrison.fighting() and b.mid.distance_to(hero.global_position) < near)

## Кого вывести на карту: строки, как в Roster.
func crew() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for b in all:
		if done.has(b.id): continue
		for i: int in _here(b): out.append(Roster.one(b.plan.kinds[i], 1, 0, 0, BuiltArena.v3(b.plan.spots[i])))
	return out

## Все расставлены и ждут.
func begin(map: OpenWorld) -> void:
	stop()
	world = map
	on = true
	_won = _back
	_back = {}
	_called = false
	_cry = 0.0
	var team := duel.enemies()
	var from := 0
	for b in all:
		b.beat.clear()
		b.lost.assign(_gone.get(b.id, []))
		if done.has(b.id): continue
		b.who.assign(_here(b))
		b.foes.assign(team.slice(from, from + b.who.size()))
		from += b.foes.size()
		var mages: Array[Mage] = []
		mages.assign(b.foes.filter(func(f: Fighter) -> bool: return f is Mage))
		b.squad.gather([] as Array[Knight], hero, mages)
		b.garrison.post(hero, b.foes, b.squad)
		b.marks.show()
	_gone = {}
	for f in team: if not f.died.is_connected(_fell): f.died.connect(_fell)
	for f in cart.foes: (f as Knight).blow_fell.connect(_struck.bind(f))
	for f in team: f.show()
	for f in ambush.foes: f.hide()
	for f in camp.foes + ambush.foes: f.set("seated", 1.0)
	# на светлой траве бледный гоблин теряется: там он темнее, чем у костра
	for f in team: if not f in camp.foes: f.visual()._paint_all("lift", 0.62); f.visual()._paint_all("rim", 0.05)
	for f in camp.foes: f.visual()._paint_all("lift", 1.40); f.visual()._paint_all("rim", 0.32)
	if Story.taken.has(Fort.ID): duel.siege.trophy.keep(hero)
	elif done.has(Fort.ID): duel.siege.trophy.open(hero)
	_friend().greets = "hello" if Story.potions == 0 else "after"
	if Story.stage >= Story.Stage.ROAD: _vanish()
	else: _friend().show(); _free(saved)

func stop() -> void:
	if not on: return
	on = false
	warm = false
	for b in all:
		_sleep(b, false)
		b.garrison.stop()
		b.marks.hide()
		for f in b.foes:
			f.set("seated", 0.0)
			if f is Knight and (f as Knight).blow_fell.is_connected(_struck): (f as Knight).blow_fell.disconnect(_struck)
		b.foes.clear()

## Спокоен и цел: полоску над ним показывать незачем.
func calm(f: Fighter) -> bool:
	if not on: return false
	var b := of(f)
	return b != null and b.garrison.calm(f)

## Заметил героя и дерётся: такого видно на мини-карте.
func awake(f: Fighter) -> bool:
	var b := of(f)
	return b != null and b.garrison.mood_of(f) in [Garrison.Mood.NOTICED, Garrison.Mood.FIGHT]

## Бой идёт сейчас.
func fighting() -> bool: return on and all.any(func(b: Band) -> bool: return not b.asleep and b.garrison.fighting())

## Далёкая шайка замирает: ни шагов, ни мыслей, ни движений тела.
func _sleep(b: Band, yes: bool) -> void:
	if b.asleep == yes: return
	b.asleep = yes
	for f in b.foes: f.process_mode = Node.PROCESS_MODE_DISABLED if yes else Node.PROCESS_MODE_INHERIT

func _friend() -> Villager: return world.folk[0]

## Купол снят, с лекарем можно говорить.
func _free(yes: bool) -> void:
	world.ward.raise(not yes)
	_friend().reach = 2.6 if yes else 0.0
	_friend().says = ""

## Лекарь переносится к себе в деревню, вместо него остаётся огонёк.
func _depart() -> void:
	if Story.stage >= Story.Stage.ROAD: return
	Story.stage = Story.Stage.ROAD
	if Story.potions == 0: _give()
	var at := _friend().global_position
	Fx.light(at + Vector3.UP, Ward.COLOR, 3.0, 8.0, 0.9)
	Fx.glow(at + Vector3.UP, Ward.COLOR, 3.4, 0.55, 1.6)
	Fx.ring(at + Vector3.UP * 0.05, 2.2, Ward.COLOR, 0.6, 2.0)
	Fx.sparks(at + Vector3.UP * 0.4, Vector3.UP, Ward.COLOR, 34, 6.0, 30.0, 1.1, 0.9, -1.0)
	Sfx.play("wind_step", at, 0.0, 0.8)
	Sfx.play("mana_wake", at, 0.0, 1.2, 0.0)
	_vanish()
	saved_him.emit()

func _vanish() -> void:
	_friend().hide()
	_friend().reach = 0.0
	_friend().says = ""
	world.ward.leave()

func _give() -> void:
	Story.potions = 1
	_friend().greets = "after"
	hero.suit_up()
	hero.potions = hero.potions_max
	Sfx.flat("heal", -2.0)

# ------------------------------------------------------------ бой
## Упал гоблин. Последний в шайке: место свободно.
func _fell(_h: Hit) -> void:
	if not on: return
	for b in all:
		if _won.has(b.id) or b.foes.is_empty() or not b.over(): continue
		_won[b.id] = true
		b.garrison.stop()
		for q in all: if q.plan.done_by.all(func(id: String) -> bool: return _won.has(id)): done[q.id] = true
		Fx.moment(hero.global_position, 0.10, 0.8, true)
		Sfx.music(0.12)
		if hero.alive():
			match b.id:
				"camp": duel.said.emit("Лагерь пуст", "У костра можно залечить раны", 4.0)
				"cart": duel.said.emit("Отбились", "Поговори с лекарем", 4.0)
				"ambush": duel.said.emit("Засада отбита", "", 3.0)
				"fire": duel.said.emit("Костёр твой", "У огня можно залечить раны", 4.0)
				Fort.ID: duel.said.emit("Врагов больше нет", "Подойди к знамени в зале", 4.0)
		if b.id == Fort.ID: duel.siege.trophy.open(hero)
		if b == cart:
			Story.stage = maxi(Story.stage, Story.Stage.CART) as Story.Stage
			if Story.stage < Story.Stage.ROAD: _free(true)
		won.emit(b.id)

## Знамя аванпоста взято: он теперь свой, и возрождаться можно здесь.
func _take() -> void:
	if not on: return
	Story.taken[Fort.ID] = true
	Sfx.flat("win")
	duel.said.emit("Аванпост твой", "У синего огня вернутся здоровье, мана и зелья", 6.0)
	captured.emit(Fort.ID)

## Пока героя не видят, двое по очереди бьют по куполу.
func _beat(g: Garrison.Guard, it: Intent) -> void:
	if cart.who[cart.foes.find(g.who)] >= OpenWorld.BEATS or hero.global_position.x < HEARD_FROM: return
	var t := cart.garrison.clock
	if not cart.beat.has(g): cart.beat[g] = t + randf_range(0.0, 1.2)
	if t < cart.beat[g]: return
	it.swing = true
	cart.beat[g] = t + randf_range(1.1, 2.0)

func _struck(_a: Knight.Act, f: Fighter) -> void:
	if not world.ward.up or cart.garrison.mood_of(f) != Garrison.Mood.CALM: return
	world.ward.hit(f.global_position)
	_friend().cower()
	Sfx.play("guard", _heard(world.ward.global_position), -5.0, 1.25)
	Sfx.play("shield_hit", _heard(world.ward.global_position), -4.0, 0.85)
	if randf() < 0.35: Sfx.play("hurt", _heard(f.global_position), -7.0, 1.75)

## Откуда слышен далёкий звук: с той же стороны, но ближе, иначе с тропы его не разобрать.
func _heard(at: Vector3) -> Vector3:
	var off := at - hero.global_position
	var far := off.length()
	return at if far < EARSHOT else hero.global_position + off / far * (EARSHOT + (far - EARSHOT) * 0.45)

# ------------------------------------------------------------ каждый кадр
func _physics_process(dt: float) -> void:
	if not on or not hero.alive(): return
	for b in all: if not b.foes.is_empty(): _sleep(b, b.mid.distance_to(hero.global_position) > SLEEPS and not b.garrison.fighting())
	for b: Band in [camp, ambush]:
		if b.asleep: continue
		for f in b.foes: f.set("seated", move_toward(f.get("seated"), 1.0 if b.garrison.guards.size() > 0 and b.garrison.mood_of(f) == Garrison.Mood.CALM else 0.0, dt / (0.45 if b == camp else 0.22)))
	_spring()
	_lurk(dt)
	_call(dt)
	if saved and Story.stage < Story.Stage.ROAD and hero.global_position.x > PAST: _depart()
	var was := warm
	var hot := _rest_near()
	warm = hot != Vector3.INF and hero.hp < hero.hp_max
	if not warm: return
	if not was: Sfx.play("rest", hot + Vector3.UP)
	hero.hp = minf(hero.hp_max, hero.hp + HEALS * dt)

## Где тут можно залечить раны: костры перебитых шаек и камни с прожилками. INF: негде.
func _rest_near() -> Vector3:
	if fighting(): return Vector3.INF
	var here := BuiltArena.v2(hero.global_position)
	for q: Array in [[camp, OpenWorld.CAMP], [fire, OpenWorld.FIRE]]: if (_won.has(q[0].id) or done.has(q[0].id)) and here.distance_to(q[1]) < WARM: return BuiltArena.v3(q[1])
	if here.distance_to(Wilds.CAMP_FIRE) < WARM: return BuiltArena.v3(Wilds.CAMP_FIRE)
	for r in OpenWorld.RESTS: if here.distance_to(r.stone) < WARM: return BuiltArena.v3(r.stone)
	return Vector3.INF

## Пока гоблин сидит в кусте, его не видно, только листья иногда шевелятся. Выскочил: листья в стороны.
func _lurk(dt: float) -> void:
	if ambush.asleep: return
	_rustle -= dt
	for f in ambush.foes:
		var sits := f.alive() and not ambush.garrison.guards.is_empty() and ambush.garrison.mood_of(f) == Garrison.Mood.CALM
		if f.visible == not sits: continue
		f.visible = not sits
		if sits: continue
		_leaves(f.global_position, 16, 4.5)
		Sfx.play("sweep", f.global_position, -4.0, 1.5)
	ambush.marks.visible = ambush.garrison.alarm
	if _rustle > 0.0: return
	_rustle = randf_range(0.9, 2.4)
	var f: Fighter = ambush.foes.pick_random() if not ambush.foes.is_empty() else null
	if f == null or f.visible: return
	_leaves(f.global_position, 4, 1.6)
	Sfx.play("sweep", f.global_position, -20.0, 1.9)

func _leaves(at: Vector3, n: int, speed: float) -> void: Fx.sparks(at + Vector3.UP * 0.8, Vector3.UP, Color(0.30, 0.48, 0.18), n, speed, 80.0, 1.6, 0.7, 5.0)

## Герой зашёл между кустами: гоблины выскакивают разом.
func _spring() -> void:
	var g := ambush.garrison
	if ambush.asleep or g.guards.is_empty() or g.alarm or not g._on_land(): return
	# зашёл между кустами или задел одного выстрелом
	if hero.global_position.x < SPRING and ambush.foes.all(func(f: Fighter) -> bool: return g.mood_of(f) == Garrison.Mood.CALM): return
	for q in g.guards: if q.who.alive(): g._notice(q)
	for q in g.guards:
		if not q.who.alive(): continue
		g._raise(q)
		break

## Лекарь зовёт на помощь: сначала слышно с тропы, потом слова видны над ним самим.
func _call(dt: float) -> void:
	if not world.ward.up: return
	var far := hero.global_position.distance_to(world.ward.global_position)
	if far > CALLS: return
	if not _called: _called = true; duel.said.emit("", "«Помогите! Кто-нибудь!»", 2.8)
	_cry -= dt
	if _cry > 0.0: return
	var v := _friend()
	if v.says == "": v.says = ["Помогите!", "Сюда! Скорее!", "Амулет не выдержит!"].pick_random(); _cry = 2.2
	else: v.says = ""; _cry = 3.0
