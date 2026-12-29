class_name Bands
extends Node
## Шайки гоблинов на общей карте. Каждая сама по себе: свой пост, своя тревога, свой отряд, другая о ней не знает.
## Лагерь: двое с дубинками и двое с камнями у костра. Перебил их, у огня можно отогреться и залечить раны.
## Телега: хобгоблин и двое обычных, купол, под которым сидит лекарь, ломают двое. Их слышно с тропы. Отбил его, и он отдаст первое зелье.

const SIGHT := 0.75                   ## гоблины видят ближе рыцарей
const HEARD_FROM := 37.0              ## с этого места тропы (x) слышен бой
const EARSHOT := 11.0                 ## дальше этого шум приходит с той стороны, но не глохнет совсем
const CALLS := 26.0                   ## ближе этого слышно, как зовут на помощь
const WARM := 2.6                     ## столько от костра греет
const HEALS := 22.0                   ## здоровья в секунду

class Band:
	var name := ""
	var foes: Array[Fighter] = []
	var garrison := Garrison.new()
	var squad := Squad.new()
	var marks := GuardMarks.new()
	var beat := {}                    ## пост: когда ударит снова
	func over() -> bool: return foes.all(func(f: Fighter) -> bool: return not f.alive())

var duel: Duel
var hero: Mage
var world: OpenWorld
var camp := Band.new()
var cart := Band.new()
var saved := false                    ## лекарь спасён: дальше гоблинов нет ни там, ни тут
var on := false
var warm := false
var _won := {}
var _called := false
var _cry := 0.0

func setup(d: Duel, face: CanvasLayer) -> void:
	duel = d
	hero = d.hero
	for b: Band in [camp, cart]:
		add_child(b.garrison)
		add_child(b.squad)
		b.garrison.sight = SIGHT
		b.marks.cry = "hurt"
		b.marks.setup(b.garrison, d.siege.trophy, d.camera, hero)
		b.marks.hide()
		face.add_child(b.marks)
		face.move_child(b.marks, d.menu.get_index())
		b.garrison.noticed.connect(func(_f: Fighter) -> void: Sfx.music(1.0))
		b.garrison.calmed.connect(func() -> void: Sfx.music(0.12))
	camp.garrison.land = func(p: Vector3) -> bool: return p.x < 29.0 and p.z < -27.0
	cart.garrison.land = func(p: Vector3) -> bool: return p.x > 40.0
	cart.garrison.pastime = _beat
	d.village.gift.connect(func(_v: Villager) -> void: _give())

## Кого вывести на карту: строки, как в Roster.
func crew() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if saved: return out
	var kinds := OpenWorld.CAMP_KINDS + OpenWorld.CART_KINDS
	var spots := OpenWorld.CAMP_FOES + OpenWorld.CART_FOES
	for i in kinds.size(): out.append(Roster.one(kinds[i], 1, 0, 0, BuiltArena.v3(spots[i])))
	return out

## Все расставлены и ждут.
func begin(map: OpenWorld) -> void:
	stop()
	world = map
	on = true
	_won = {}
	_called = false
	_cry = 0.0
	var all := duel.enemies()
	camp.foes.assign(all.slice(0, OpenWorld.CAMP_FOES.size()))
	cart.foes.assign(all.slice(OpenWorld.CAMP_FOES.size()))
	for b: Band in [camp, cart]:
		b.squad.gather([] as Array[Knight], hero, [] as Array[Mage])
		b.garrison.post(hero, b.foes, b.squad)
		b.marks.show()
		b.beat.clear()
	for f in all: if not f.died.is_connected(_fell): f.died.connect(_fell)
	for f in cart.foes: (f as Knight).blow_fell.connect(_struck.bind(f))
	for f in camp.foes: f.set("seated", 1.0)
	# на светлой траве бледный гоблин теряется: там он темнее, чем у костра
	for f in all: f.visual()._paint_all("lift", 0.62 if f in cart.foes else 1.40); f.visual()._paint_all("rim", 0.05 if f in cart.foes else 0.32)
	_friend().greets = "hello" if Story.potions == 0 else "after"
	_free(saved)

func stop() -> void:
	if not on: return
	on = false
	warm = false
	for b: Band in [camp, cart]:
		b.garrison.stop()
		b.marks.hide()
		for f in b.foes:
			f.set("seated", 0.0)
			if (f as Knight).blow_fell.is_connected(_struck): (f as Knight).blow_fell.disconnect(_struck)
		b.foes.clear()

## Спокоен и цел: полоску над ним показывать незачем.
func calm(f: Fighter) -> bool:
	if not on: return false
	return (camp if f in camp.foes else cart).garrison.calm(f)

func _friend() -> Villager: return world.folk[0]

## Купол снят, с лекарем можно говорить.
func _free(yes: bool) -> void:
	world.ward.raise(not yes)
	_friend().reach = 2.6 if yes else 0.0
	_friend().says = ""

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
	for b: Band in [camp, cart]:
		if _won.has(b) or b.foes.is_empty() or not b.over(): continue
		_won[b] = true
		b.garrison.stop()
		Fx.moment(hero.global_position, 0.10, 0.8, true)
		Sfx.music(0.12)
		if not hero.alive(): continue
		if b == camp: duel.said.emit("Лагерь пуст", "У костра можно залечить раны", 4.0)
		else:
			saved = true
			_free(true)
			duel.said.emit("Отбились", "Поговори с лекарем", 4.0)

## Пока героя не видят, двое по очереди бьют по куполу.
func _beat(g: Garrison.Guard, it: Intent) -> void:
	if cart.foes.find(g.who) >= OpenWorld.BEATS or hero.global_position.x < HEARD_FROM: return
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
	for f in camp.foes:
		f.set("seated", move_toward(f.get("seated"), 1.0 if camp.garrison.guards.size() > 0 and camp.garrison.mood_of(f) == Garrison.Mood.CALM else 0.0, dt / 0.45))
	_call(dt)
	var was := warm
	warm = _won.has(camp) and hero.global_position.distance_to(BuiltArena.v3(OpenWorld.CAMP)) < WARM and hero.hp < hero.hp_max
	if not warm: return
	if not was: Sfx.play("rest", BuiltArena.v3(OpenWorld.CAMP) + Vector3.UP)
	hero.hp = minf(hero.hp_max, hero.hp + HEALS * dt)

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
