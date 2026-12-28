class_name HeavyKnight
extends Knight
## Сильный рыцарь: крупнее и медленнее, здоровья вдвое больше, тяжёлый меч бьёт сильнее и достаёт дальше.
## Слабые попадания не сбивают ни один его удар, только сильные.

func sort() -> String: return "heavy"

func _measure() -> void:
	super()
	hp_max = Balance.BRUTE_HP
	swift *= Balance.BRUTE_SWIFT
	lunge_rest = Balance.BRUTE_LUNGES
	heft = Balance.BRUTE_HEFT
	drawn = 1.0
	hops = false
	wits = 0.9

func hit_radius() -> float: return Balance.BRUTE_RADIUS
func tall() -> float: return Balance.BRUTE_TALL
func _shrugs(h: Hit) -> bool: return Balance.BRUTE_STEADY and not strong(h) or super(h)
