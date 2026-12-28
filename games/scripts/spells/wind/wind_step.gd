class_name WindStep
extends Spell
## Шаг ветра: маг на миг сам становится ветром и проносится по прямой. Кто на пути, того сбивает в сторону.
## Не рывок: зарядов не тратит, зато стоит маны и начинается с короткого замаха. Камень его останавливает, удар по дороге сбивает.

signal struck(m: Fighter, side: Vector3)   ## сбил того, кто на пути
signal landed(stone: bool)                 ## снова стал собой; stone: упёрся в камень

var way := Vector3.ZERO
var flying := false
var with := 0                              ## что он несёт в себе: 1 огонь, -1 лёд, 0 один ветер
var _start := Vector3.ZERO
var _was := Vector3.ZERO                   ## где был тик назад и на сколько должен был продвинуться
var _hope := 0.0
var _met: Array[Fighter] = []
var _bit := false

func cost() -> float: return Balance.WIND_STEP_COST
func ready() -> bool: return mage.bound_left <= 0.0
func carries() -> bool: return flying
func carry() -> Vector3:
	return way * mage.pace(Spells.School.WIND) * (Balance.WIND_STEP_FAR / Balance.WIND_STEP_TIME) * lerpf(1.4, 0.6, clampf((t - Balance.WIND_STEP_WINDUP) / Balance.WIND_STEP_TIME, 0.0, 1.0))

func begin() -> void: way = Vector3.ZERO

func run(dt: float) -> bool:
	if not flying:
		# за короткий замах направление можно и нажать, и отпустить: берём последнее
		if _wish() != Vector3.ZERO: way = _wish()
		if t < Balance.WIND_STEP_WINDUP: return false
		if not ready(): return true
		_go()
	else:
		var here := mage.global_position
		var far := Field.flat(here - _was).dot(way)
		with = clampi(with + int(Combat.fire_across(mage, _was, here, 0.4)) - int(Combat.ice_across(mage, _was, here, 0.4)), -1, 1)
		_knock(_was, here)
		_was = here
		# вскользь по камню пролетает, а упёрся в него: приехал
		if far < _hope * 0.35: _land(true); return true
		if t >= Balance.WIND_STEP_WINDUP + Balance.WIND_STEP_TIME or not ready() or not mage.control: _land(false); return true
	_hope = carry().length() * dt
	return false

## Куда он сейчас идёт или, если так выбрано в меню, куда целится. Ноль: никуда.
func _wish() -> Vector3:
	var to := Field.flat(mage.intent.aim - mage.global_position) if Balance.WIND_STEP_AIMED else Vector3(mage.intent.move.x, 0, mage.intent.move.y)
	return to.normalized() if to.length() > 0.1 else Vector3.ZERO

func _go() -> void:
	if way == Vector3.ZERO: way = mage.facing()
	with = mage.gale(true)
	_start = mage.global_position; _was = _start
	_met.clear(); _bit = false
	flying = true
	mage.collision_mask = Combat.LAYER_WORLD | Combat.LAYER_LOW   # сквозь бойцов проносится, а камень и край пропасти держат
	mage.spell_cast.emit(id)
	WindFx.step(self)

func _knock(a: Vector3, b: Vector3) -> void:
	var across := way.cross(Vector3.UP)
	for m in Combat.fighters(mage):
		if m == mage or not m.alive() or _met.has(m) or Field.gap(m.global_position, a, b) > Balance.WIND_STEP_WIDE + m.hit_radius(): continue
		var off := m.global_position - _start
		if off.dot(way) <= 0.0 or Combat.wall_between(mage, a + Vector3.UP * Balance.CHEST, m.chest()): continue
		_met.append(m)
		var side := across if off.dot(across) >= 0.0 else -across
		var h := hit(Hit.Kind.GUST, Balance.WIND_STEP_DAMAGE, m, a)
		h.push = side * Balance.WIND_STEP_PUSH
		h.stagger = Balance.WIND_STEP_STUN
		h.burns = with > 0
		h.chill = Balance.WIND_STEP_CHILL * mage.frosty() if with < 0 else 0.0
		h.again = _bit                                        # сбил двоих: в счёте одно попадание
		if mage.against(m): _bit = true
		struck.emit(m, side)
		m.take_hit(h)

func _land(stone: bool, quiet := false) -> void:
	if not flying: return
	flying = false
	if quiet: mage._solid(mage.alive()); landed.emit(stone); return    # новый бой: на земле ничего не оставляет
	# упёрся в ледяную стену или пронёсся по наледи
	Combat.smash(mage, _start, mage.global_position + way * 0.8, Balance.WIND_STEP_WIDE * 0.6, Balance.GALE_STEP, with, 0.35)
	if with < 0: Combat.frost_line(mage, _start, mage.global_position, 4, 0.5)
	mage._solid(mage.alive())
	landed.emit(stone)

func stop(_broken: bool) -> void: _land(false)
func reset() -> void: _land(false, true)

func warm() -> void:
	way = Vector3.RIGHT
	WindFx.step(self)
	landed.emit(true)

# ------------------------------------------------------------ вид
## Руки назад, корпус вперёд: сейчас сорвётся с места. Дальше тела не видно.
func pose(s: float, _mine: bool) -> Dictionary:
	return {pos = Vector3(s * 0.40, 1.04, -0.30), dir = Vector3(s * 0.25, -0.25, -1.0), palm = Vector3(0, 1, -0.2), curl = 0.0, bend = 0.42, nod = -0.2, k = 60.0}
func hands() -> Array: return [WindFx.hue(mage), 3.0]
