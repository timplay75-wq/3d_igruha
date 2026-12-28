extends Spell
## Холод вокруг: включил, и круг мороза ходит за магом, пока хватает маны. Сам круг это ChillRing.

var _ring: ChillRing

func cost() -> float: return Balance.CHILL_COST
func price() -> String: return "%d маны, потом %d в секунду" % [roundi(Balance.CHILL_COST), roundi(Balance.CHILL_DRAIN)]
func instant() -> bool: return true
func on() -> bool: return is_instance_valid(_ring) and not _ring.over

func press() -> void:
	if on(): _off(); return
	var need := mage.skill_cost(Spells.number(id) as Mage.Skill)
	if mage.mana < need: mage._lack(Spells.number(id) as Mage.Skill); return
	mage.mana -= need
	_ring = ChillRing.raise(mage, id)
	IceGroundFx.chill(_ring)
	mage.spell_cast.emit(id)

func tick(dt: float) -> void:
	if not on(): return
	# сам себя он не удешевляет, только режим
	mage.mana -= Balance.CHILL_DRAIN * mage._by_mode(Spells.School.ICE, Balance.MODE_CHEAP, Balance.MODE_DEAR) * dt
	if mage.mana <= 0.0: mage.mana = 0.0; _off()

func reset() -> void: _off()

func _off() -> void:
	if on(): _ring.end()
	_ring = null

func warm() -> void: IceGroundFx.warm_chill(mage)
