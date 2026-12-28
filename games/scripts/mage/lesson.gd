class_name Lesson
extends RefCounted
## Тренировка: маг раз за разом повторяет один и тот же скилл, чтобы на нём спокойно посмотреть, что с чем взаимодействует.
## Нажимает те же «кнопки» в Intent, что и всегда. Заряжаемое заряжает до конца, длящееся держит HOLD секунд.

enum { REST, PRESS, CAST }

const HOLD := {flame = 2.0, ice_beam = 2.5, hurricane = 2.5, ice_breath = 2.5}
## Режимы выбирают отдельно (Duel.foe_mode), для щита есть «под щитом».
const NOT_HERE: Array[String] = ["shield", "fire_mode", "ice_mode"]
## Как целиться: у кого из прежних планов такой же полёт.
const LIKE := {bolt = AIBrain.Plan.BOLTS, icicle = AIBrain.Plan.BOLTS, fireball = AIBrain.Plan.FIREBALL, blade = AIBrain.Plan.BLADE, vortex = AIBrain.Plan.VORTEX, pillar = AIBrain.Plan.PILLAR}
## С какого расстояния бьёт, когда «дерётся». Остальное достаёт с FAR.
const NEAR := {chill = 1.8, hurricane = 2.2, gust = 2.8, sweep = 3.0, fire_ring = 3.0, ice_breath = 2.8, flame = 3.4, blade_fan = 3.6, shatter = 4.0, wind_pull = 4.5, blade = 5.0, wave = 5.0, frost = 5.0, phoenix = 5.0, wind_step = 5.0, ice_beam = 6.0, vortex = 6.5}
const FAR := 8.0
const STRAY := 1.2                    ## отнесло с места дальше этого: в паузе вернётся

var id := ""                          ## что повторяет. Пусто: решает сам
var gap := 2.0                        ## секунд между повторами
var post := Vector3.ZERO              ## где стоит, если велено стоять
var _step := REST
var _left := 0.5
var _back := false

func on() -> bool: return id != ""
func near() -> float: return NEAR.get(id, FAR)

static func skills() -> Array: return Kit.SKILLS.keys().filter(func(k: String) -> bool: return not k in NOT_HERE)

## Другое задание. Прежний скилл, если он включается и выключается, гаснет.
func give(what: String, pause: float, mage: Mage) -> void:
	gap = pause
	if what == id: _left = minf(_left, gap); return
	if on() and Spells.has(id) and mage.spell(id).on(): mage.spell(id).press()
	id = what
	restart()

func restart() -> void: _step = REST; _left = 0.5; _back = false

## may: можно ли сейчас начинать. То, что уже начато, доводит в любом случае.
func run(it: Intent, dt: float, mage: Mage, may := true) -> void:
	if not on(): return
	if Spells.has(id) and mage.spell(id).instant():                 # включил и держит
		it.set(id, not mage.spell(id).on() and mage.act != Mage.Act.STAGGER and mage.act != Mage.Act.DASH)
		return
	if _step == REST:
		_left -= dt
		if _left > 0.0 or not may or mage.act != Mage.Act.NONE: return
		_step = PRESS
	if _step == PRESS and mage.is_casting(): _step = CAST
	if _step == PRESS: it.set(id, true)
	elif mage.is_casting(): it.set(id, not _enough(mage))
	else: _step = REST; _left = gap                               # закончил или сбили

## Пора ли отпустить клавишу.
func _enough(mage: Mage) -> bool:
	if HOLD.has(id): return mage.act_time >= HOLD[id]
	if mage.act == Mage.Act.CHARGE or mage.act == Mage.Act.DRILL: return mage.charge >= 1.0
	return mage.casting == null or mage.casting.charging() < 0.0 or mage.casting.charging() >= 1.0

## Рывки и отдача уносят его с места: в паузе возвращается, чтобы каждый повтор был таким же.
func walk_back(it: Intent, mage: Mage) -> void:
	if not on() or mage.act != Mage.Act.NONE: return
	var off := Field.flat(post - mage.global_position)
	if off.length() > STRAY: _back = true
	elif off.length() < 0.25: _back = false
	if not _back: return
	var to := Field.flat(Place.now.toward(mage.global_position, post, mage.hit_radius(), 1.0) - mage.global_position)
	it.move = Vector2(to.x, to.z).normalized()
