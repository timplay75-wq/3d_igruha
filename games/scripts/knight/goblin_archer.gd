class_name GoblinArcher
extends Archer
## Гоблин с луком: лучник, только гоблин. Крупнее и крепче мелких, стреляет чуть чаще человека, стрела чуть слабее.

var seated := 0.0                     ## 1 сидит у костра, 0 стоит

func sort() -> String: return "goblin_archer"

func _measure() -> void:
	super()
	hp_max = Balance.BIG_GOBLIN_HP
	swift = Balance.KNIGHT_SWIFT * Balance.GOBLIN_ARCHER_SWIFT
	heft = Balance.BIG_GOBLIN_HEFT

func tall() -> float: return Balance.BIG_GOBLIN_TALL
func hit_radius() -> float: return Balance.BIG_GOBLIN_RADIUS
