class_name Garrison
extends Node
## Стража карты. Стоит на местах, замечает героя, поднимает тревогу и возвращается, когда он далеко ушёл.
## Пока стражник на посту, за него решает она (Fighter.orders), в бою он думает сам.
##
##   CALM     стоит на посту и смотрит в свою сторону, маг сидит за столом
##   NOTICED  заметил: повернулся к герою или встаёт из-за стола. Через SHOUT секунд крикнет, и узнают все рыцари
##   FIGHT    дерётся. Маг из зала не выходит: пока героя в доме нет, ждёт у стола
##   HOME     герой далеко: идёт на место, там лечится и успокаивается

signal noticed(who: Fighter)          ## один заметил, остальные ещё не знают
signal alarmed(who: Fighter)          ## крикнул: знают все
signal gave_up                        ## погоня кончилась, идут на места
signal calmed                         ## все на местах и о герое забыли

enum Mood { CALM, NOTICED, FIGHT, HOME }

const SEES := 11.0                    ## на столько метров видит рыцарь
const MAGE_SEES := 15.0
const CONE := 68.0                    ## и на столько градусов в обе стороны от взгляда
const FEELS := 2.3                    ## ближе этого замечает и спиной
const PEERS := Vector2(0.3, 1.0)      ## сколько секунд присматривается: вблизи и издалека
const SHOUT := 2.2                    ## столько есть, чтобы убить заметившего
const YELL := 0.6                      ## а гоблин кричит так скоро
const RISE := 0.7                     ## поворачивается к герою, маг встаёт из-за стола
const LOSES := 2.5                    ## герой ушёл на столько секунд: погоня кончилась
const ANGRY := 4.0                    ## но после удара гонится ещё столько
const LEAVES := 6.0                   ## столько маг ждёт у стола, потом садится
const HEALS := 30.0                   ## здоровья в секунду на посту
const FORGETS := 5.0                  ## столько стоит на посту, потом о герое забывает
const MUFFLES := 1.8                  ## за стеной звук слышен во столько раз ближе

class Guard:
	var who: Fighter
	var home := Vector3.ZERO
	var watch := Vector3.ZERO         ## куда смотрит с поста
	var mood := Mood.CALM
	var since := 0.0                  ## сколько секунд он в этом состоянии
	var doubt := 0.0                  ## насколько присмотрелся, 0..1
	var shout := 0.0                  ## сколько осталось до крика, 0: кричать не собирается
	var angry := 0.0
	var rest := 0.0                   ## сколько уже на посту
	var housed := false               ## маг в своём зале: наружу не выходит и на крик не бежит
	var sits := false                 ## он же, если его место за столом
	var seat := 0.0                   ## 1 сидит, 0 стоит
	var waits := false                ## ждёт героя у стола
	var sees := false
	var _look_in := 0.0
	func knight() -> Knight: return who as Knight
	func mage() -> Mage: return who as Mage

var hero: Mage
var squad: Squad
var guards: Array[Guard] = []
var alarm := false                    ## о герое знают все
var awake := false                    ## тренировка: знают с самого начала и на посты не возвращаются
var clock := 0.0
var land := Callable()                 ## land(точка героя) -> bool: своя земля этой стражи. Пусто: спрашивает карту
var sight := 1.0                      ## во сколько раз дальше обычного видит
var together := false                 ## гоблины: задели одного, и сразу знают все, а кто заметил сам, кричит почти сразу
var deaf := false                     ## занят своим: на шум и крики не отвлекается, только на удар по себе
var pastime := Callable()             ## pastime(пост, Intent): чем занят, пока спокоен
var _by := {}                         ## боец -> его пост
var _heard := {}                      ## чьи сигналы уже слушаем
var _away := 0.0                      ## сколько герой за пределами охраняемой земли
var _out := 0.0                       ## и сколько его нет у мага

func _enter_tree() -> void: get_tree().node_added.connect(_listen)
func _exit_tree() -> void: get_tree().node_added.disconnect(_listen)

## Все стоят там, где их поставили: это и есть их посты.
func post(target: Mage, foes: Array[Fighter], band: Squad, know := false) -> void:
	stop()
	hero = target
	squad = band
	awake = know
	alarm = know
	_hear(hero)
	if not Place.now.sounded.is_connected(noise): Place.now.sounded.connect(noise)
	for f in foes:
		var g := Guard.new()
		g.who = f
		g.home = Place.flat(f.global_position)
		g.watch = Place.now.watch(g.home)
		g.housed = f is Mage and Place.now.lair().has_point(Vector2(g.home.x, g.home.z))
		g.sits = g.housed and g.home.distance_to(Place.now.spot(0, 1, true)) < 0.5
		guards.append(g)
		_by[f] = g
		_hear(f)
		f.orders = _order.bind(g)
		_limits(g, false)
		if awake: _join(g); continue
		if f is Knight: squad.members = squad.members.filter(func(k: Knight) -> bool: return k != f)
		if g.sits: g.seat = 1.0
		f.yaw = _yaw(g.watch - g.home)
	_show_seats()

## Все сразу в бою.
func wake() -> void:
	awake = true
	alarm = true
	for g in guards: if g.who.alive() and g.mood != Mood.FIGHT: g.seat = 0.0; _join(g)
	_show_seats()

## Стражи больше нет: каждый решает сам.
func stop() -> void:
	for g in guards:
		if not is_instance_valid(g.who): continue
		g.who.orders = Callable()
		if g.who is Knight: Squad.head(g.knight()).errand = Vector3.INF; continue
		g.mage().seated = 0.0
		_limits(g, false)
		if g.who.brain is AIBrain: (g.who.brain as AIBrain).bounds = Rect2()
	guards.clear()
	_by.clear()
	alarm = false
	_away = 0.0
	_out = 0.0

func mood_of(f: Fighter) -> Mood: return (_by[f] as Guard).mood if _by.has(f) else Mood.FIGHT
## Спокоен и цел: полоску здоровья над ним показывать незачем.
func calm(f: Fighter) -> bool: return mood_of(f) == Mood.CALM and f.hp >= f.hp_max
func fighting() -> bool: return guards.any(func(g: Guard) -> bool: return g.who.alive() and (g.mood == Mood.FIGHT or g.mood == Mood.NOTICED))

static func _yaw(to: Vector3) -> float: return atan2(to.x, to.z)

# ------------------------------------------------------------ тик
func _physics_process(dt: float) -> void:
	if guards.is_empty() or not hero.alive() or not hero.control: return
	clock += dt
	_away = 0.0 if _on_land() else _away + dt
	_out = 0.0 if Place.now.at_lair(hero.global_position) else _out + dt
	for g in guards:
		if not g.who.alive() or not g.who.control: continue
		g.since += dt
		g.angry = maxf(0.0, g.angry - dt)
		g._look_in -= dt
		if g._look_in <= 0.0: g._look_in = 0.1; g.sees = _sees(g)
		match g.mood:
			Mood.CALM: _peer(g, dt)
			Mood.NOTICED: if g.since >= RISE and g.seat <= 0.0: _join(g)
			Mood.FIGHT: _chase(g)
			Mood.HOME: _recover(g, dt)
		if g.shout > 0.0 and not alarm and not _stunned(g.who):
			g.shout -= dt
			if g.shout <= 0.0: _raise(g)
		g.seat = move_toward(g.seat, 1.0 if g.sits and g.mood == Mood.CALM else 0.0, dt / (0.9 if g.mood == Mood.CALM else RISE))
	_show_seats()

## Присматривается: вблизи узнаёт почти сразу, издалека за секунду.
func _peer(g: Guard, dt: float) -> void:
	if not g.sees: g.doubt = maxf(0.0, g.doubt - dt * 0.6); return
	var far := _off(g).length() / _reach(g)
	var takes := lerpf(PEERS.x, PEERS.y, clampf(far * 1.3 - 0.3, 0.0, 1.0)) * (0.5 if alarm else 1.0)
	# маг встаёт, когда и герою его хорошо видно: вставать за краем экрана незачем
	if g.sits and _unseen(g): takes = 4.0
	g.doubt += dt / takes
	if g.doubt >= 1.0: _notice(g)

func _sees(g: Guard) -> bool:
	var off := _off(g)
	var far := off.length()
	if far > _reach(g): return false
	if far > FEELS and rad_to_deg(g.who.facing().angle_to(off)) > CONE and g.mood == Mood.CALM: return false
	return not Combat.wall_between(hero, g.who.global_position + Vector3.UP * (1.65 - 0.4 * g.seat), hero.global_position + Vector3.UP * 1.6)

func _reach(g: Guard) -> float: return (MAGE_SEES if g.who is Mage else SEES) * sight
func _on_land() -> bool: return land.call(hero.global_position) if land.is_valid() else Place.now.guarded(hero.global_position)
func _off(g: Guard) -> Vector3: return Place.flat(hero.global_position - g.who.global_position)
func _unseen(g: Guard) -> bool:
	var view: Callable = (g.who.brain as AIBrain).view if g.who.brain is AIBrain else Callable()
	return view.is_valid() and float(view.call(g.who.global_position - _off(g).normalized() * 1.6)) > 0.0
func _stunned(f: Fighter) -> bool: return f is Knight and (f as Knight).act == Knight.Act.STAGGER or f is Mage and (f as Mage).act == Mage.Act.STAGGER

func _set_mood(g: Guard, m: Mood) -> void:
	g.mood = m
	g.since = 0.0
	g.rest = 0.0
	g.doubt = 0.0

func _notice(g: Guard) -> void:
	if g.mood == Mood.FIGHT or g.mood == Mood.NOTICED: return
	_set_mood(g, Mood.NOTICED)
	if alarm: return
	g.shout = shout_time()
	noticed.emit(g.who)

func shout_time() -> float: return YELL if together else SHOUT

## Крик слышат все. Но маг из-за стола не встаёт: ждёт, пока герой войдёт сам.
func _raise(g: Guard) -> void:
	alarm = true
	for q in guards:
		q.shout = 0.0
		if q == g or not q.who.alive() or q.housed: continue
		if q.mood == Mood.CALM or q.mood == Mood.HOME: _set_mood(q, Mood.NOTICED); q.since = randf_range(0.0, RISE * 0.6)
	alarmed.emit(g.who)

func _join(g: Guard) -> void:
	_set_mood(g, Mood.FIGHT)
	if g.who is Mage:
		_limits(g, false)
		if g.who.brain is AIBrain: (g.who.brain as AIBrain).restart()
		return
	var k := g.knight()
	var h := Squad.head(k)
	h.errand = Vector3.INF
	if not squad.members.has(k): squad.members.append(k)
	h.join(squad)

func _chase(g: Guard) -> void:
	if g.housed: _limits(g, _out > 0.6 and not (g.angry > 0.0 and g.sees))
	if awake: return
	if g.housed:
		if _out > LEAVES and g.angry <= 0.0: _set_mood(g, Mood.HOME); _limits(g, false)
		return
	if _away < LOSES or g.angry > 0.0: return
	_set_mood(g, Mood.HOME)
	if g.who is Knight:
		squad.members.erase(g.knight())
		Squad.head(g.knight()).errand = g.home
	if not guards.any(func(q: Guard) -> bool: return not q.housed and q.who.alive() and q.mood == Mood.FIGHT): gave_up.emit()

## Идёт на пост, там лечится. Герой вернулся: сразу снова в бой, они его помнят.
func _recover(g: Guard, dt: float) -> void:
	if (_out if g.housed else _away) <= 0.0: _set_mood(g, Mood.NOTICED); g.since = RISE * 0.5; return
	if Place.flat(g.who.global_position).distance_to(g.home) > 0.6: g.rest = 0.0; return
	g.rest += dt
	g.who.hp = minf(g.who.hp_max, g.who.hp + HEALS * dt)
	if g.rest < FORGETS: return
	_set_mood(g, Mood.CALM)
	g.who.hp = g.who.hp_max
	if g.who is Mage: g.mage().potions = g.mage().potions_max; g.mage().mana = g.mage().mana_max()
	if guards.any(func(q: Guard) -> bool: return q.who.alive() and q.mood != Mood.CALM): return
	alarm = false
	calmed.emit()

## Зал для мага: дальше не выходит, а пока ждёт, держится у своего места и только уворачивается.
func _limits(g: Guard, wait: bool) -> void:
	var b := g.who.brain as AIBrain
	if b == null or not g.housed: return
	var all := Place.now.lair() if Place.now else Rect2()
	b.bounds = Rect2(Vector2(g.home.x, g.home.z) - Vector2(2.6, 2.6), Vector2(5.2, 5.2)).intersection(all) if wait else all
	if wait and b.drill == AIBrain.Drill.FIGHT: b.drill = AIBrain.Drill.DODGE; g.waits = true
	elif not wait and g.waits:
		if b.drill == AIBrain.Drill.DODGE: b.drill = AIBrain.Drill.FIGHT
		g.waits = false

func _show_seats() -> void:
	for g in guards:
		if not g.who is Mage: continue
		g.mage().seated = g.seat
		if g.sits: Place.now.chair(g.seat)

# ------------------------------------------------------------ приказ
## Решает за стражника, пока он не в бою. true: своя голова в этот тик молчит.
func _order(it: Intent, _dt: float, g: Guard) -> bool:
	match g.mood:
		Mood.FIGHT: return false
		Mood.NOTICED:
			it.aim = hero.chest()
			return true
		Mood.HOME when g.who is Knight:
			if g.rest <= 0.0: return false                              # дорогу домой ищет его же голова
		Mood.HOME:
			if _walk(it, g): return true
	# на посту: стоит и чуть водит взглядом
	var look := (g.watch - g.home).normalized().rotated(Vector3.UP, sin(clock * 0.7 + g.home.x * 1.7) * 0.10 * (1.0 - g.seat))
	if g.mood == Mood.CALM and g.doubt > 0.25 and g.seat <= 0.0: look = _off(g).normalized()
	it.aim = g.who.chest() + look * 5.0
	if g.who is Knight and _walk(it, g, 0.5): return true               # столкнули с места: возвращается
	if pastime.is_valid() and g.mood == Mood.CALM: pastime.call(g, it)
	return true

## Шаг к своему посту. false: уже на месте, ближе near метров.
func _walk(it: Intent, g: Guard, near := 0.12) -> bool:
	var at := Place.flat(g.who.global_position)
	if at.distance_to(g.home) < near: return false
	var to := Place.now.toward(at, g.home, g.who.hit_radius(), 1.0) - at
	it.move = Vector2(to.x, to.z).limit_length(1.0)
	it.aim = g.who.chest() + to.normalized() * 3.0
	return true

# ------------------------------------------------------------ слух
## Удар или взрыв рядом тоже будит. loud: на сколько метров слышно без стен.
func noise(at: Vector3, loud: float) -> void:
	if deaf: return
	if alarm and not guards.any(func(g: Guard) -> bool: return g.mood == Mood.CALM): return
	for g in guards:
		if g.mood != Mood.CALM or not g.who.alive() or not g.who.control: continue
		var far := Place.flat(g.who.global_position - at).length()
		if far > loud: continue
		if far > 0.8 and Combat.wall_between(hero, Place.flat(at) + Vector3.UP * 1.4, g.who.chest()): far *= MUFFLES
		if far < loud: _notice(g)

func _hear(f: Fighter) -> void:
	if _heard.has(f): return
	_heard[f] = true
	f.hurt.connect(func(h: Hit, _d: float) -> void: if not pastime.is_valid() or h.source == null or f.against(h.source): _on_hurt(f))
	f.died.connect(func(_h: Hit) -> void: _on_died(f))
	var m := f as Mage
	if m == null: return
	m.gusted.connect(func(_w: Array[Vector3]) -> void: noise(m.global_position, 5.0))
	m.swept.connect(func(_got: Array[Fighter], _lit: bool) -> void: noise(m.global_position, 4.0))

func _listen(n: Node) -> void:
	if guards.is_empty(): return
	if n is Projectile:
		var p := n as Projectile
		if _by.has(p.source) and (_by[p.source] as Guard).mood == Mood.CALM: return   # свой стреляет от скуки
		p.burst.connect(func(at: Vector3, _n: Vector3, _t: Fighter) -> void: noise(at, 4.0 if p.kind == Projectile.Kind.BOLT or p.kind == Projectile.Kind.BLADE else 7.0 + 3.0 * p.charge))
	elif n is FirePillar: (n as FirePillar).erupted.connect(func() -> void: noise((n as Node3D).global_position, 8.0))
	elif n is Vortex: (n as Vortex).boomed.connect(func(at: Vector3, _r: float) -> void: noise(at, 12.0))
	elif n is Rift: (n as Rift).struck.connect(func(_got: Array[Fighter]) -> void: noise((n as Node3D).global_position, 7.0))

func _on_hurt(f: Fighter) -> void:
	var g: Guard = _by.get(f)
	if g == null: return
	g.angry = ANGRY
	# убитого с одного удара тоже видно и слышно
	if together and not alarm: _notice(g); _raise(g); return
	if g.mood == Mood.CALM: _notice(g)
	elif g.mood == Mood.HOME: _set_mood(g, Mood.NOTICED); g.since = RISE

func _on_died(f: Fighter) -> void:
	var g: Guard = _by.get(f)
	if g == null: return
	g.shout = 0.0
	noise(f.global_position, 4.0)
