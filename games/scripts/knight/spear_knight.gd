class_name SpearKnight
extends ShieldKnight
## Рыцарь с копьём и щитом. Колет дальше меча, а подошедшего вплотную отталкивает щитом: копьём так близко не достать.
## На уколе щит уходит в сторону. Разбег идёт прямо и до конца: промахнулся, и секунду открыт, врезался в камень, и оглушён.
## Сильный (veteran) крупнее, у него турнирное копьё: на разбеге он чуть доворачивает за героем, вблизи колет три раза подряд.
## Еле живой он бросает копьё и дальше дерётся одним щитом.

signal loosed(p: Arrow)

@export var veteran := false

var armed := true                     ## копьё ещё в руке
var cut := 0                          ## который укол серии идёт

func sort() -> String: return "spear_strong" if veteran else "spear"

func _measure() -> void:
	super()
	hp_max = Balance.SPEAR_STRONG_HP if veteran else Balance.SPEAR_HP
	swift = Balance.KNIGHT_SWIFT * Balance.SPEAR_SWIFT
	lunge_rest = Balance.SPEAR_STRONG_LUNGES if veteran else Balance.SPEAR_LUNGES
	if veteran:
		wits = 0.9
		heft = Balance.SPEAR_STRONG_HEFT
		swift = Balance.KNIGHT_SWIFT * Balance.SPEAR_STRONG_SWIFT

func hit_radius() -> float: return Balance.SPEAR_STRONG_RADIUS if veteran else super()
func tall() -> float: return Balance.SPEAR_STRONG_TALL if veteran else super()
func hard_blow() -> Act: return Act.FLURRY if veteran and armed else super()

func reset(at: Vector3, look: Vector3) -> void:
	armed = true
	super(at, look)

## Пробежал с копьём: пока разворачивается, открыт.
func guarding() -> bool: return super() and not (act == Act.LUNGE and act_time > _blow.windup + _blow.lasts)

func can_throw() -> bool: return veteran and armed and hp <= hp_max * Balance.SPEAR_THROW_AT

func _start() -> void:
	if not armed: intent.swing = false; intent.lunge = false; intent.throw = false; intent.flurry = false
	super()

func _set_act(a: Act) -> void:
	cut = 0
	super(a)

func _strike() -> void:
	# серия: укол прошёл, рука назад и снова вперёд. Между уколами он доворачивает и его можно сбить
	if act == Act.FLURRY and _fell and act_time >= _blow.windup + _blow.lasts and cut + 1 < _blow.cuts:
		cut += 1
		act_time = _blow.windup - _blow.gap
		_fell = false
		_got.clear()
	var was := _fell
	super()
	if act == Act.THROW and _fell and not was:
		armed = false
		loosed.emit(Arrow.loose(self, _blow))

## Укол прямой: задевает сразу всех, кто на его пути.
func _swept(_m: Fighter) -> bool: return true

## Сильный на бегу правит чуть влево или вправо. Кто ушёл далеко вбок, за тем уже не повернёт.
func _steer(dt: float) -> void:
	var to := Place.flat(intent.aim - global_position)
	if not control or to.length() < 1.0 or rad_to_deg(_way.angle_to(to)) > Balance.LANCE_SEES: return
	_way = _way.rotated(Vector3.UP, clampf(_way.signed_angle_to(to, Vector3.UP), -Balance.LANCE_TURN * dt, Balance.LANCE_TURN * dt))
	yaw = atan2(_way.x, _way.z)

func _slide(dt: float) -> void:
	var ran := act == Act.LUNGE and _darting()
	if ran and veteran: _steer(dt)
	super(dt)
	if ran: _crash()

## Влетел с разбега в стену или колонну. Ледяную стену копьё при этом бьёт.
func _crash() -> void:
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		if c.get_collider() is Fighter or (c.get_collider() as CollisionObject3D).collision_layer & Combat.LAYER_LOW: continue
		var n := Vector3(c.get_normal().x, 0, c.get_normal().z).normalized()
		if n.dot(_way) > -0.6: continue
		Combat.strike(self, chest(), _way, 1.2, _blow.damage, Spells.School.MANA)
		_stiffen(Balance.SPEAR_CRASH)
		slammed.emit(Vector3(c.get_position().x, Balance.CHEST, c.get_position().z), n)
		return
