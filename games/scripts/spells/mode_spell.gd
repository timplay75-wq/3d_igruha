class_name ModeSpell
extends Spell
## Режим мага: огненный или ледяной. Ветер в нём бьёт с этой стихией, она сама сильнее, а другая слабее (Mage.power, size, lasts).
## Рук не занимает, ударом его не сбить, но он понемногу пьёт ману и без неё гаснет. Один режим гасит другой.

var into := Mage.Mode.NONE            ## какой режим включает

func cost() -> float: return Balance.MODE_COST
func price() -> String:
	if Balance.MODE_COST + Balance.MODE_DRAIN <= 0.0: return "маны не стоит"
	return "%d маны и %d в секунду" % [roundi(Balance.MODE_COST), roundi(Balance.MODE_DRAIN)]
func instant() -> bool: return true
func on() -> bool: return mage.mode == into

func press() -> void:
	if on(): _go_out(); return
	if mage.mana < cost(): mage._lack(Spells.number(id) as Mage.Skill); return
	mage.mana -= cost()
	mage.set_mode(into)
	mage.spell_cast.emit(id)
	Sfx.play(id, mage.chest())

func tick(dt: float) -> void:
	if not on() or Balance.MODE_DRAIN <= 0.0: return
	mage.mana -= Balance.MODE_DRAIN * dt
	if mage.mana < Balance.MODE_DRY: mage.mana = maxf(0.0, mage.mana); _go_out()

## Вид у обоих режимов общий, хватит показать его один раз.
func warm() -> void:
	if into != Mage.Mode.FIRE: return
	for q in mage.visual().get_children(): if q is ModeLook: (q as ModeLook).warm()

func _go_out() -> void:
	mage.set_mode(Mage.Mode.NONE)
	Sfx.play(id + "_off", mage.chest())
