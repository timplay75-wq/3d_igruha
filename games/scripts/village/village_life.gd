class_name VillageLife
extends Node
## Жизнь в мирном месте (Place.peaceful): магия и кулаки работают только на площадке, рядом с жителем можно поговорить, из разговора попасть в лавку.
## Где воюют, но есть жители (общая карта), остаётся только разговор.

const ON_FIGURE := 95.0               ## на столько точек от фигуры жителя щелчок ещё считается щелчком по нему

signal gift(from: Villager)            ## житель отдал зелье
signal spoke(who: Villager, id: String) ## прозвучала эта реплика
signal came                            ## герой вошёл в мирное место снаружи
signal parted(who: Villager)           ## разговор кончился
signal left_us(from: Villager)         ## попрощался и уходит совсем

var duel: Duel
var marks := VillageMarks.new()
var talk := TalkBox.new()
var shop := Shop.new()
var on := false                       ## здесь есть с кем говорить
var mild := false                     ## и это мирное место: магия под запретом
var inside := false                   ## он на площадке: магия действует
var away := false                     ## он вообще за пределами мирного места
var near: Villager                    ## с кем можно заговорить
var _with: Villager                   ## с кем разговор
var _asked := 0.0                     ## чтобы подсказка не мелькала на каждое нажатие

func setup(d: Duel, screen: Node, under: Node) -> void:
	duel = d
	marks.setup(self)
	talk.setup()
	shop.setup(d)
	for c: Control in [marks, talk, shop]:
		screen.add_child(c)
		screen.move_child(c, under.get_index())
	talk.chose.connect(_go)
	talk.left.connect(stop_talk)
	shop.left.connect(func() -> void: _say("after"))

## Все расставлены.
func begin() -> void:
	stop_talk()
	mild = Place.now.peaceful or Place.now.hushed
	on = mild or not Place.now.folk.is_empty()
	marks.visible = on
	marks.clear()
	near = null
	inside = mild and not Place.now.peaceful and not Place.now.calm(duel.hero.global_position)
	away = inside
	duel.hero.orders = _order if on else Callable()
	if not on: return
	for v in Place.now.folk: v.guest = duel.hero
	for d in Place.now.dummies: if not d.hurt.is_connected(marks.hit): d.hurt.connect(marks.hit.bind(d))

## Герой занят разговором или лавкой.
func busy() -> bool: return _with != null
## Магия под ним сейчас не действует.
func quiet() -> bool: return mild and not inside

# ------------------------------------------------------------ что герою можно
func _order(it: Intent, dt: float) -> bool:
	duel.hero.brain.think(it, dt)
	if busy():
		it.clear()
		it.aim = _with.global_position
		return true
	if not Place.now.calm(duel.hero.global_position): return true
	var tried := false
	for id in Kit.slots:
		if id in ["", "shield", "dash"] or not it.get(id): continue
		it.set(id, false)
		tried = true
	it.punch = false
	if tried and _asked <= 0.0:
		_asked = 2.5
		Sfx.flat("no_mana", -6.0)
		marks.toast("Здесь магия не действует. Для неё есть площадка за оградой")
	return true

## Вышел с площадки, а в руках недоделанное заклинание: оно гаснет.
func _drop_magic() -> void:
	var h := duel.hero
	if not h.act in [Mage.Act.NONE, Mage.Act.DASH, Mage.Act.DRINK, Mage.Act.STAGGER, Mage.Act.DEAD]: h._set_act(Mage.Act.NONE)
	for q: Spell in h._spells.values(): q.reset()
	if h.mode != Mage.Mode.NONE: h.set_mode(Mage.Mode.NONE)

func _physics_process(dt: float) -> void:
	if not mild: return
	_asked = maxf(0.0, _asked - dt)
	var now := not Place.now.calm(duel.hero.global_position)
	if now != inside:
		inside = now
		var yard := now and Place.now.dummies.any(func(d: Dummy) -> bool: return d.global_position.distance_to(duel.hero.global_position) < 14.0)
		if yard: marks.toast("Здесь магия действует. Манекенам всё нипочём")
		elif now: marks.toast("За воротами магия снова действует")
		else:
			if away: came.emit()
			_drop_magic(); marks.toast("Здесь мирно: магия действует только на площадке" if away else "Магия снова спит")
		away = now and not yard
	# всё, что вылетело с площадки, гаснет у ограды
	for g in Duel.LITTER:
		for n: Node3D in get_tree().get_nodes_in_group(g):
			if n.is_queued_for_deletion() or not _out(n.global_position): continue
			if n is Projectile: (n as Projectile).fizzle()
			elif duel.hero.casting == null:                               # пока заклинание длится, оно само держит своё поле
				Fx.fizzle(n.global_position + Vector3.UP * 0.4, Fx.MANA_HERO, 0.3)
				n.queue_free()

## Дальше шага за оградой.
func _out(p: Vector3) -> bool:
	for d: Vector3 in [Vector3.ZERO, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]: if not Place.now.calm(p + d * 0.7): return false
	return true

# ------------------------------------------------------------ разговор
func _process(_dt: float) -> void:
	if not on: return
	if busy():
		if not duel.menu.is_open() and Input.mouse_mode != Input.MOUSE_MODE_VISIBLE: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return
	near = null
	var best := INF
	for v in Place.now.folk:
		var far := v.global_position.distance_to(duel.hero.global_position)
		if far < v.reach and far < best: best = far; near = v

func _unhandled_input(e: InputEvent) -> void:
	if not on or busy() or near == null or not e.is_pressed() or e.is_echo(): return
	if e.is_action("use") or e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and quiet() and _points_at(near):
		get_viewport().set_input_as_handled()
		meet(near)

func _points_at(v: Villager) -> bool:
	return duel.camera.unproject_position(v.global_position + Vector3.UP).distance_to(duel.hud.get_local_mouse_position()) < ON_FIGURE

func meet(v: Villager) -> void:
	_with = v
	duel.hud.say("", "", 0.0)
	_say(v.greets)

func _say(id: String) -> void:
	var q := Talks.line(_with.id, id) if _with else {}
	if q.is_empty(): stop_talk(); return
	talk.show_line(_with.title, Talks.fill(q.text), q.say.map(func(s: Array) -> String: return Talks.fill(s[0])))
	_line = id
	spoke.emit(_with, id)

var _line := ""

func _go(i: int) -> void:
	if _with == null: return
	var to: String = Talks.line(_with.id, _line).say[i][1]
	if not to.begins_with("!"): _say(to); return
	match to.get_slice(":", 0):
		"!shop":
			talk.close()
			shop.open(_with.id)
		"!road":
			stop_talk()
			Settings.map = to.get_slice(":", 1)
			duel.start()
		"!flask":
			gift.emit(_with)
			_say("given")
		"!gone":
			var v := _with
			stop_talk()
			left_us.emit(v)
		"!map": stop_talk(); duel.pause("map")
		"!magic": stop_talk(); duel.pause("magic")
		_: stop_talk()

func stop_talk() -> void:
	talk.close()
	shop.close()
	if _with and not duel.menu.is_open(): Input.mouse_mode = Input.MOUSE_MODE_CONFINED_HIDDEN
	var who := _with
	_with = null
	if who: parted.emit(who)
