extends GoblinSpell
## Лечение: каждый гоблин в круге и сам шаман получают здоровье.
func cost() -> float: return Balance.SHAMAN_HEAL_COST
func colour() -> Color: return Fx.HEAL
func lifts() -> float: return Balance.SHAMAN_HEAL_CAST
func voice() -> void: Sfx.play("heal", mage.global_position, 2.0, 0.8)
func touch(f: Fighter) -> void: f.mend(Balance.SHAMAN_HEAL)
