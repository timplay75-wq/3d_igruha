class_name DaggerGoblin
extends Goblin
## Гоблин с кинжалом: крупнее мелкого и бьёт больнее. Издалека прыгает и вонзает кинжал двумя руками.
## Повадки те же, голова та же (GoblinBrain). Мана-щит ему тоже не пробить.

func sort() -> String: return "goblin_dagger"

func _measure() -> void:
	super()
	hp_max = Balance.BIG_GOBLIN_HP
	swift = Balance.KNIGHT_SWIFT * Balance.GOBLIN_DAGGER_SWIFT
	heft = Balance.BIG_GOBLIN_HEFT
	lunge_rest = Balance.GOBLIN_DAGGER_LEAPS

func tall() -> float: return Balance.BIG_GOBLIN_TALL
func hit_radius() -> float: return Balance.BIG_GOBLIN_RADIUS
