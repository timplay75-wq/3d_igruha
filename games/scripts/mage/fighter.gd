class_name Fighter
extends CharacterBody3D
## Тело бойца: здоровье, ходьба, толчки, горение, удар о камень. Одно на всех, поэтому и физика у всех одна.
## Что он умеет, решает наследник: маг (Mage) колдует, рыцарь (Knight) бьёт мечом.

signal hurt(hit: Hit, dealt: float)
signal slammed(at: Vector3, n: Vector3)   ## отбросило в камень
signal stood(dir: Vector3)             ## упёрся: порыв его не швырнул или удар не сбил каст
signal slowed                        ## три снаряда подряд, ноги вязнут
signal froze(time: float)              ## замёрз целиком
signal thawed(cracked: bool)            ## оттаял сам или лёд на нём разбили
signal bound(time: float)              ## ноги примёрзли
signal poisoned                        ## яд подействовал
signal doused                          ## холод погасил на нём огонь
signal mended(amount: float)          ## свой маг подлечил
signal died(hit: Hit)

@export var is_player := false

var brain: Brain
var control := false                  ## false: стоит и ждёт (до начала боя, на паузе между боями)
var intent := Intent.new()
var orders := Callable()              ## приказ поверх головы: orders(intent, dt) -> bool. true: в этот тик решил он, голова молчит
var endless_hp := false               ## тренировка: не умирает и быстро лечится сам

var hp := Balance.HP
var hp_max := Balance.HP
var swift := 1.0                      ## во сколько раз быстрее ходит
var mercy := 1.0                      ## какую долю его урона получают свои, если он их задел
var heft := 1.0                       ## вес: во столько раз слабее его двигает любой толчок
var drawn := 1.0                      ## во сколько раз сильнее его тянет вихрь
var burn_left := 0.0
var slow_left := 0.0
var poison_left := 0.0                 ## отравлен: здоровье уходит понемногу, щит от этого не спасает
var chill := 0.0                       ## сколько в нём холода, 0..1: чем больше, тем медленнее идёт
var frozen_left := 0.0                 ## замёрз: не двигается и не колдует
var bound_left := 0.0                  ## ноги примёрзли: колдует, но не идёт и не рвётся
var act_time := 0.0                   ## сколько длится то, что он делает сейчас
var yaw := 0.0                        ## куда смотрит, радианы; 0 = к камере (+Z)
var clock := 0.0

var _walk := Vector3.ZERO
var _push := Vector3.ZERO
var _pushed_by: Fighter               ## кто сейчас швырнул: удар о стену на его счету
var _braced_until := 0.0              ## после удара о камень упирается
var _stagger := 0.0
var _burn_tick := 0.0
var _burn_src: Fighter
var _poison_tick := 0.0
var _poison_src: Fighter
var _bolts_in := 0                    ## сколько снарядов подряд поймал
var _bolts_until := 0.0
var _hurt_at := -9.0
var _chilled_at := -9.0
var _rest_from_ice := 0.0             ## столько после оттаивания его не заморозить снова: решает тот, кто заморозил
var _warm_until := 0.0                ## недавно оттаял: снова замёрзнуть пока не может

func _ready() -> void:
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	appear(true)

func set_brain(b: Brain) -> void:
	if brain: brain.queue_free()
	brain = b
	b.take(self)
	add_child(b)

## Вышел на поле или ушёл с него. Кого на поле нет, того не видно, не задеть и не толкнуть.
func appear(on: bool) -> void:
	visible = on
	process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	if on: add_to_group("fighters")
	elif is_in_group("fighters"): remove_from_group("fighters")
	_solid(on)

func _solid(on: bool) -> void:
	collision_layer = Combat.LAYER_BODY if on else 0
	collision_mask = Combat.LAYER_WORLD | Combat.LAYER_LOW | (Combat.LAYER_BODY if on else 0)

func reset(at: Vector3, look: Vector3) -> void:
	hp = hp_max
	burn_left = 0.0; slow_left = 0.0; poison_left = 0.0; _bolts_in = 0
	chill = 0.0; frozen_left = 0.0; bound_left = 0.0; _warm_until = 0.0
	_walk = Vector3.ZERO; _push = Vector3.ZERO; velocity = Vector3.ZERO; _braced_until = 0.0
	global_position = at
	yaw = atan2(look.x - at.x, look.z - at.z)
	_solid(true)
	reset_physics_interpolation()

# ------------------------------------------------------------ полезное снаружи
func alive() -> bool: return hp > 0.0
## Враг ли он мне. Герой один, остальные против него.
func against(m: Fighter) -> bool: return m != null and m != self and m.is_player != is_player
func facing() -> Vector3: return Vector3(sin(yaw), 0, cos(yaw))
func chest() -> Vector3: return global_position + Vector3.UP * Balance.CHEST
func hit_radius() -> float: return Balance.BODY_RADIUS
## Во сколько раз он выше обычного человека.
func tall() -> float: return 1.0
func shielded() -> bool: return false
## Сейчас его ничем не задеть: снаряды летят насквозь, урон не проходит.
func ghostly() -> bool: return false
func visual() -> BodyVisual: return get_node_or_null("Visual") as BodyVisual
## Скрыт дымом: полоски над ним нет, самого едва видно.
func unseen() -> bool: return false
func frozen() -> bool: return frozen_left > 0.0
func braced() -> bool: return clock < _braced_until

# ------------------------------------------------------------ тик
func _physics_process(dt: float) -> void:
	clock += dt
	act_time += dt
	if not alive():
		_walk = Vector3.ZERO
		_slide(dt)
		return
	intent.clear()
	if control and brain and not (orders.is_valid() and orders.call(intent, dt)): brain.think(intent, dt)
	_live(dt)
	if alive(): _slide(dt)

## Всё, чем занят живой боец: повороты, силы, удары и касты.
func _live(dt: float) -> void: _upkeep(dt)

func _upkeep(dt: float) -> void:
	if endless_hp and clock - _hurt_at > 1.5: hp = minf(hp_max, hp + 80.0 * dt)
	slow_left = maxf(0.0, slow_left - dt)
	bound_left = maxf(0.0, bound_left - dt)
	if frozen_left > 0.0:
		frozen_left -= dt
		if frozen_left <= 0.0: _thaw(false)
	elif clock - _chilled_at > Balance.CHILL_STAYS: chill = maxf(0.0, chill - Balance.CHILL_FADES * dt)
	if poison_left > 0.0: _suffer(dt)
	if burn_left <= 0.0 or not alive(): return
	burn_left -= dt
	_burn_tick -= dt
	if _burn_tick > 0.0: return
	_burn_tick = 0.25
	var h := Hit.make(Hit.Kind.BURN, Balance.BURN_DPS * 0.25, _burn_src if is_instance_valid(_burn_src) else null, chest())
	h.breaks_cast = false
	take_hit(h)

## Яд. Свежий удар начинает срок заново, но сильнее от этого не травит.
func _suffer(dt: float) -> void:
	poison_left -= dt
	_poison_tick -= dt
	if _poison_tick > 0.0: return
	_poison_tick = Balance.POISON_TICK
	var h := Hit.make(Hit.Kind.POISON, Balance.POISON_DPS * Balance.POISON_TICK, _poison_src if is_instance_valid(_poison_src) else null, chest())
	h.breaks_cast = false
	take_hit(h)

# ------------------------------------------------------------ получить удар
func take_hit(h: Hit) -> void:
	if not alive() or not control or ghostly(): return
	if h.source is Mage and h.source != self and h.source.against(self) and Spells.school_of(h.kind) == Spells.School.WIND: (h.source as Mage).wind_hit()
	# иначе у стены порывами можно забить, не дав пошевелиться
	if h.kind == Hit.Kind.GUST and braced():
		stood.emit(h.push.normalized())
		h.push *= Balance.BRACE_LETS
		h.stagger = 0.0
		h.breaks_cast = false
	var dmg := _guard(h)
	if dmg < 0.0: return
	dmg *= softens(h)
	# ветер по горящему раздувает огонь на нём
	if burn_left > 0.0 and Balance.WIND_FEEDS_FIRE and (h.kind == Hit.Kind.BLADE or h.kind == Hit.Kind.GUST):
		dmg += Balance.FAN_DAMAGE
		h.burns = true
		h.fanned = true
	if frozen(): dmg = _crack(h, dmg)
	if h.source and h.source != self and not h.source.against(self): dmg *= h.source.mercy
	hp -= dmg
	_hurt_at = clock
	if endless_hp: hp = maxf(hp, 1.0)
	if h.burns: _warm_up(h)
	if h.poison > 0.0:
		if poison_left <= 0.0: _poison_tick = Balance.POISON_TICK
		poison_left = maxf(poison_left, h.poison)
		_poison_src = h.source
		poisoned.emit()
	_push += h.push / heft
	if h.push.length() >= Balance.SLAM_PUSH: _pushed_by = h.source
	hurt.emit(h, dmg)
	if h.kind == Hit.Kind.BOLT and Balance.BOLT_SLOWS: _count_bolt()
	if hp <= 0.0:
		hp = 0.0
		burn_left = 0.0; poison_left = 0.0; frozen_left = 0.0; bound_left = 0.0; chill = 0.0
		_solid(false)                                                 # через павшего можно пройти
		_fall()
		died.emit(h)
	else:
		# замёрзший и так не шевелится: удар его раньше времени не отпускает
		if not frozen(): _flinch(h)
		_take_cold(h, 1.0)

## Сколько урона прошло через защиту. Меньше нуля: удар удержан целиком.
func _guard(h: Hit) -> float: return h.amount
## Какую долю этого урона пропускает то, что на нём надето.
func softens(_h: Hit) -> float: return 1.0
## Удар сбивает то, чем он занят, или оглушает.
func _flinch(_h: Hit) -> void: pass
func _fall() -> void: pass

func _count_bolt() -> void:
	if clock > _bolts_until: _bolts_in = 0
	_bolts_until = clock + Balance.SLOW_WINDOW
	_bolts_in += 1
	if _bolts_in < 3: return
	_bolts_in = 0
	slow_left = Balance.SLOW_TIME
	slowed.emit()

# ------------------------------------------------------------ холод
## Холод копится и замедляет. Накопился полностью: замёрз. k: какая доля дошла (щит пропускает часть).
func _take_cold(h: Hit, k: float) -> void:
	if h.chill <= 0.0 and h.bind <= 0.0 and h.freeze <= 0.0: return
	var who := h.source as Mage
	var m := who.power(Spells.School.ICE) if who else 1.0
	if burn_left > 0.0: burn_left = 0.0; doused.emit()
	var lets := lets_cold(who)
	if frozen() or lets <= 0.0: return
	_chilled_at = clock
	if h.bind > 0.0 and k >= 1.0:
		bound_left = maxf(bound_left, h.bind * m)
		bound.emit(h.bind * m)
	chill = minf(1.0, chill + h.chill * k * m * lets)
	if lets < 1.0 and who == self: chill = minf(chill, Balance.CHILL_SAFE); return      # свой лёд замедлит, но не заморозит
	if h.freeze > 0.0 and k >= 1.0: _freeze(h.freeze * m, who)
	elif chill >= 1.0: _freeze(Balance.FREEZE_TIME * (who.lasts(Spells.School.ICE) if who and who.deep() else 1.0), who)

## Какая доля холода от этого мага его берёт: 1 вся, 0 никакой. Маг во льду сам к нему привычен.
func lets_cold(_from: Mage) -> float: return 1.0

func _freeze(sec: float, who: Mage = null) -> void:
	if clock < _warm_until: chill = minf(chill, Balance.CHILL_SAFE); return
	_rest_from_ice = Balance.FREEZE_AGAIN * (Balance.DEEP_AGAIN if who and who.deep() else 1.0)
	frozen_left = sec
	chill = 1.0
	_walk = Vector3.ZERO
	_stiffen(sec)
	froze.emit(sec)

## Всё, чем он был занят, прервано, и на sec секунд он ничего не может. Решает наследник.
func _stiffen(_sec: float) -> void: pass
## Отпустило раньше срока.
func _loosen() -> void: pass

func _thaw(cracked: bool) -> void:
	frozen_left = 0.0
	bound_left = 0.0
	chill = 0.0
	_warm_until = clock + _rest_from_ice
	_loosen()
	thawed.emit(cracked)

## Удар по замёрзшему. Сильный разбивает лёд и бьёт больнее, слабый ничего не меняет, огонь растапливает.
func _crack(h: Hit, dmg: float) -> float:
	if h.burns: _thaw(false); return dmg
	if h.kind == Hit.Kind.PUNCH or h.heavy or dmg >= Balance.CRACK_AT:
		h.cracked = true
		_thaw(true)
		return dmg * Balance.CRACK_DAMAGE
	return dmg

## Подожгли: холод уходит.
func _warm_up(h: Hit) -> void:
	burn_left = maxf(burn_left, h.burn_for)
	_burn_src = h.source
	chill = 0.0
	bound_left = 0.0

## Свой маг подлечил.
func mend(amount: float) -> void:
	if not alive() or hp >= hp_max: return
	var was := hp
	hp = minf(hp_max, hp + amount)
	mended.emit(hp - was)

## Толчок без урона.
func shove(v: Vector3) -> void:
	if alive() and control: _push += v / heft

# ------------------------------------------------------------ ходьба
## Во сколько раз медленнее идёт из-за того, чем занят.
func move_mult() -> float:
	if frozen() or bound_left > 0.0: return 0.0
	return (Balance.SLOW_MOVE if slow_left > 0.0 else 1.0) * lerpf(1.0, Balance.CHILL_MOVE, chill)
## Рывок несёт сам: ходьба и толчки в это время не действуют.
func _darting() -> bool: return false
func _dart() -> Vector3: return Vector3.ZERO

func _slide(dt: float) -> void:
	var want := Vector3(intent.move.x, 0, intent.move.y).limit_length(1.0) * Balance.SPEED * swift * move_mult()
	_walk = _walk.move_toward(want, Balance.ACCEL * dt)
	velocity = _dart() if _darting() else _walk + _push
	_push *= exp(-7.0 * dt)
	if _push.length() < 0.05: _push = Vector3.ZERO
	velocity.y = 0.0
	move_and_slide()
	if absf(global_position.y) > 0.001: global_position.y = 0.0
	if _pushed_by and not _darting() and _push.length() > Balance.SLAM_AT: _slam()
	else: _pushed_by = null

## Отбросило в стену или колонну: чем быстрее летел, тем больнее. Правило одно для всех.
func _slam() -> void:
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		if c.get_collider() is Fighter or (c.get_collider() as CollisionObject3D).collision_layer & Combat.LAYER_LOW: continue   # о край пропасти не бьются
		var n := Vector3(c.get_normal().x, 0, c.get_normal().z).normalized()
		var over := -_push.dot(n) - Balance.SLAM_AT
		if over < 0.0: continue
		_push = _push.bounce(n) * 0.2
		var who := _pushed_by
		_pushed_by = null
		_braced_until = clock + Balance.BRACE_TIME
		var h := Hit.make(Hit.Kind.SLAM, Balance.SLAM_DAMAGE + over * Balance.SLAM_PER_SPEED, who, Vector3(c.get_position().x, Balance.CHEST, c.get_position().z))
		h.stagger = Balance.SLAM_STUN + over * Balance.SLAM_STUN_PER_SPEED
		slammed.emit(h.pos, n)
		take_hit(h)
		return
