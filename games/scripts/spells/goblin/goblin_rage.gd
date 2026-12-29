extends GoblinSpell
## Ярость: гоблины в круге на время бьют больнее и чаще, бегают быстрее, и одного из них отряд пускает в драку сверх обычного (Squad.at_once).
func cost() -> float: return Balance.SHAMAN_RAGE_COST
func colour() -> Color: return ShamanCircle.RAGE
func lifts() -> float: return Balance.SHAMAN_RAGE_CAST
func voice() -> void: Sfx.play("hurt", mage.global_position, 4.0, 0.6)
func touch(f: Fighter) -> void: if f is Knight: (f as Knight).enrage(Balance.RAGE_TIME)
