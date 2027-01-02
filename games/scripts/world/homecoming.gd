class_name Homecoming
extends Node
## Деревня отбита: темнеет, и вот она уже отстроена. Лекарь благодарит, даёт монеты, показывает площадку и лавки, подсказывает, что выучить за новый уровень.
## Слова лежат в Talks (healer_home), сама деревня в Hamlet.

const COINS := 40                     ## сколько собрали жители
const BREATH := 1.8                   ## столько после последнего удара, прежде чем стемнеет
const KNOCKS: Array[float] = [0.25, 0.6, 0.95, 1.5, 1.85]   ## стук молотков в темноте, секунды

## Что показывает камера, пока звучит эта реплика: куда смотрит (от колодца) и откуда.
const VIEWS := {
	yard = [Vector3(14.6, 0.6, 1.6), Vector3(-2.2, 7.6, 10.5)],
	shops = [Vector3(-3.2, 0.6, -4.2), Vector3(0.6, 10.5, 12.5)],
	shield = [Vector3(-3.8, 1.0, 3.6), Vector3(0.9, 2.6, 4.6)],
}

var duel: Duel
var hero: Mage
var busy := false                     ## темнота: герой не ходит и меню боя не нужно
var given := {}                       ## что лекарь уже отдал: coins, point (разбудил ману)
var _run := 0                         ## вышли из игры посреди сцены: прежний прогон это заметит и замолчит
var _black := ColorRect.new()
var _hold := 0.0
var _want := 0.0
var _at := Vector3.ZERO
var _from := Vector3.ZERO

func setup(d: Duel, face: CanvasLayer) -> void:
	duel = d
	hero = d.hero
	_black.color = Color(0.01, 0.012, 0.018, 0.0)
	_black.set_anchors_preset(Control.PRESET_FULL_RECT)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_black.hide()
	face.add_child(_black)
	face.move_child(_black, d.menu.get_index())
	d.journey.bands.won.connect(func(_id: String) -> void: begin())
	d.village.spoke.connect(_spoke)
	d.village.parted.connect(_parted)

func world() -> OpenWorld: return duel.arena as OpenWorld
func _well() -> Vector3: return world().hamlet.global_position

## Новая игра: щита снова нет.
func forget() -> void:
	given.clear()
	if world(): _build(false)
	Kit.slots.assign(Story.START)
	ReadyTree.forget()

## Ушёл на заставку или начинает заново.
func stop() -> void:
	_run += 1
	busy = false
	_black.hide()
	_want = 0.0
	if _hold > 0.0: _hold = 0.0; duel.camera.hold = 0.0

## Герой снова на карте. Деревню он отбил, но до затемнения не дожил или вышел: оно начинается сразу.
func begin() -> void:
	if duel.journey.bands.done.has("village") and Story.stage != Story.Stage.HOME: start()

## Теперь герой возрождается здесь.
func settle_hero() -> void:
	duel.journey.home_at = OpenWorld.HOME + Hamlet.GUEST
	duel.journey.home_look = OpenWorld.HOME + Hamlet.HEALER

## Из сохранения: деревня такая, какой была, и лекарь помнит, что уже говорил.
func recall() -> void:
	_build(Story.stage == Story.Stage.HOME)
	if world().hamlet.whole: healer().greets = "after" if given.has("coins") and given.has("point") else "hello"

func _build(whole: bool) -> void:
	if world().hamlet.whole == whole: return
	world().settle(whole)
	duel.journey.map_.retake()

## Последний солдат упал.
func start() -> void:
	if busy or not hero.alive(): return
	busy = true
	_run += 1
	var mine := _run
	if not await _wait(BREATH, mine): return
	if not hero.alive(): busy = false; return                           # добили напоследок: начнём, когда он вернётся
	hero.control = false
	hero.intent.clear()
	_black.show()
	if not await _fade(1.0, 1.0, mine): return
	duel.clean_up()
	_build(true)
	Story.stage = Story.Stage.HOME
	settle_hero()
	hero.reset(_well() + BuiltArena.v3(Hamlet.GUEST), _well() + BuiltArena.v3(Hamlet.HEALER))
	hero.visual().reset()
	duel.village.begin()
	var been := 0.0
	for k in KNOCKS:
		if not await _wait(k - been, mine): return
		been = k
		Sfx.play("guard", hero.global_position + Vector3(randf_range(-4, 4), 1, -6), -9.0, 0.62, 0.12)
	if not await _wait(0.6, mine): return
	hero.control = true
	busy = false
	healer().greets = "hello"
	duel.village.meet(healer())
	await _fade(0.0, 1.3, mine)
	if mine == _run: _black.hide()

func healer() -> Villager: return world().hamlet.folk.filter(func(v: Villager) -> bool: return v.id == "healer_home")[0]

func _wait(sec: float, mine: int) -> bool:
	await get_tree().create_timer(maxf(sec, 0.01), false).timeout
	return mine == _run

func _fade(to: float, sec: float, mine: int) -> bool:
	var tw := create_tween()
	tw.tween_property(_black, "color:a", to, sec)
	await tw.finished
	return mine == _run

# ------------------------------------------------------------ разговор
func _spoke(who: Villager, id: String) -> void:
	if who.id != "healer_home": return
	match id:
		"coins": _coins()
		"shield": _wake_mana()
		"after": _heal()
	_want = 1.0 if VIEWS.has(id) and not (id == "shield" and who.greets == "after") else 0.0
	if _want == 0.0: return
	var to: Vector3 = _well() + VIEWS[id][0]
	var from: Vector3 = to + VIEWS[id][1]
	if _hold <= 0.0: _at = to; _from = from
	_goal = [to, from]

var _goal: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]

## Договорили, или игрок ушёл с полуслова: подарки всё равно у него.
func _parted(who: Villager) -> void:
	if who.id != "healer_home": return
	_want = 0.0
	if who.greets == "after": return
	who.greets = "after"
	_coins()
	_wake_mana()
	if ReadyTree.points > 0 and not ReadyTree.has("shield"): duel.said.emit("Очко навыков", "%s: открыть древо и выучить мана-щит" % Settings.hint("tree"), 6.0)
	duel.journey.keep()

func _coins() -> void:
	if given.has("coins"): return
	given.coins = true
	Purse.earn(COINS)
	Sfx.flat("coins", -2.0)

func _wake_mana() -> void:
	if given.has("point"): return
	given.point = true
	var at := hero.chest()
	Sfx.play("mana_wake", at, 1.0)
	Sfx.play("shield_up", at, -4.0)
	Fx.ring(hero.global_position, 2.0, Fx.MANA_HERO, 0.9, 1.6)
	Fx.glow(at, Fx.MANA_HERO, 1.5, 0.8, 0.9)
	Fx.light(at + Vector3.UP * 0.4, Fx.MANA_HERO, 2.0, 7.0, 1.6)
	Fx.sparks(at, Vector3.UP, Fx.MANA_HERO, 26, 2.6, 80.0, 0.8, 1.1, 0.5)

func _heal() -> void:
	if hero.hp >= hero.hp_max: return
	hero.hp = hero.hp_max
	Sfx.flat("heal", -4.0)
	Fx.sparks(hero.chest(), Vector3.UP, Fx.HEAL, 14, 2.0, 70.0, 0.7, 0.9, 0.5)

func _process(dt: float) -> void:
	if _want == 0.0 and _hold == 0.0: return
	_hold = move_toward(_hold, _want, dt / 0.9)
	var k := 1.0 - exp(-4.0 * dt)
	_at = _at.lerp(_goal[0], k)
	_from = _from.lerp(_goal[1], k)
	duel.camera.shot = Transform3D(Basis.IDENTITY, _from).looking_at(_at)
	duel.camera.shot_fov = 40.0
	duel.camera.hold = smoothstep(0.0, 1.0, _hold)
