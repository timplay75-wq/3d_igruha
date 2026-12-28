class_name SpearKnight
extends ShieldKnight
## Рыцарь с копьём и щитом. Колет дальше меча, а подошедшего вплотную отталкивает щитом: копьём так близко не достать.
## На уколе щит уходит в сторону. Разбег идёт прямо и до конца: промахнулся, и секунду открыт, врезался в камень, и оглушён.
## Сильный (veteran) при смерти бросает копьё и дальше дерётся одним щитом.

signal loosed(p: Arrow)

@export var veteran := false

var armed := true                     ## копьё ещё в руке

func sort() -> String: return "spear_strong" if veteran else "spear"

func _measure() -> void:
	super()
	hp_max = Balance.SPEAR_STRONG_HP if veteran else Balance.SPEAR_HP
	swift = Balance.KNIGHT_SWIFT * Balance.SPEAR_SWIFT
	lunge_rest = Balance.SPEAR_LUNGES
	if veteran: wits = 0.9

func reset(at: Vector3, look: Vector3) -> void:
	armed = true
	super(at, look)

## Пробежал с копьём: пока разворачивается, открыт.
func guarding() -> bool: return super() and not (act == Act.LUNGE and act_time > _blow.windup + _blow.lasts)

func can_throw() -> bool: return veteran and armed and hp <= hp_max * Balance.SPEAR_THROW_AT

func _start() -> void:
	if not armed: intent.swing = false; intent.lunge = false; intent.throw = false
	super()

func _strike() -> void:
	var was := _fell
	super()
	if act == Act.THROW and _fell and not was:
		armed = false
		loosed.emit(Arrow.loose(self, _blow))

## Укол прямой: задевает сразу всех, кто на его пути.
func _swept(_m: Fighter) -> bool: return true

func _slide(dt: float) -> void:
	var ran := act == Act.LUNGE and _darting()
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
