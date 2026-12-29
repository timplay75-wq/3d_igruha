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

## Гоблины не дальше far от него, он сам тоже.
func kin(far := Balance.SHAMAN_CIRCLE) -> Array[Fighter]:
	return Combat.fighters(self).filter(func(f: Fighter) -> bool: return f.alive() and not against(f) and Foes.goblin(f) and Field.flat(f.global_position - global_position).length() < far)

## Собирает круг и ждёт в него этого гоблина: на лечение раненых, даже тех, кто сейчас дерётся, а на ярость тех, кто не нападает.
func calls(k: Knight, attacks: bool) -> bool:
	var q := casting as GoblinSpell
	if q == null or q.done() or not Foes.goblin(k) or Field.flat(k.global_position - global_position).length() > Balance.SHAMAN_CALLS: return false
	return k.hp < k.hp_max * Balance.SHAMAN_HURT if q.id == "goblin_heal" else not attacks and not k.raging()

## Огонь сейчас полетит по прямой: своим пора с дороги.
func about_to_fire() -> bool: return act == Act.FLAME or act == Act.CHARGE and charge > 0.72
