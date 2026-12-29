class_name GoblinShaman
extends Mage
## Гоблин-шаман: самоучка. Правила магии те же, что у всех, но колдует он дольше, маны у него больше, а рывок всего один.
## Прячется за своими под мана-щитом и надеется убить парой сильных попаданий. Как думает, в ShamanBrain.

func _ready() -> void:
	suit_up()
	super()

func suit_up() -> void:
	gear = Gear.new()
	gear.mana = Balance.MANA * (Balance.SHAMAN_MANA - 1.0)
	gear.regen = Balance.SHAMAN_REGEN
	gear.haste = 1.0 / Balance.SHAMAN_SLOW - 1.0
	gear.weapon = Weapon.of("staff")
	gear.weapon.damage = Balance.SHAMAN_STICK.duplicate()
	gear.weapon.mana = [0.0, 0.0, 0.0]
	hp_max = Balance.SHAMAN_HP
	potions_max = 0
	heft = Balance.BIG_GOBLIN_HEFT

func reset(at: Vector3, look: Vector3) -> void:
	suit_up()                                                         # правила могли поменять в меню
	super(at, look)

func tall() -> float: return Balance.BIG_GOBLIN_TALL
func dash_max() -> int: return 1

func can_heal() -> bool: return alive() and Balance.SHAMAN_HEAL > 0.0 and mana >= Balance.SHAMAN_HEAL_COST
## Гоблины в его круге, он сам тоже.
func kin() -> Array[Fighter]:
	return Combat.fighters(self).filter(func(f: Fighter) -> bool: return f.alive() and not against(f) and Foes.goblin(f) and Field.flat(f.global_position - global_position).length() < Balance.SHAMAN_CIRCLE)

## Огонь сейчас полетит по прямой: своим пора с дороги.
func about_to_fire() -> bool: return act == Act.FLAME or act == Act.CHARGE and charge > 0.72
