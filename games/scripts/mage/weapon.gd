class_name Weapon
extends RefCounted
## Чем герой бьёт вблизи: кулаки или то, что в правой руке. Числа в Balance.WEAPONS, вещи в Wardrobe.THINGS.

const LOOKS := {dagger = "stab", daggers = "pair", spear = "thrust", wand = "stab"}      ## какими движениями бьёт, остальные рубят: "slash"
const BLUNT := ["staff", "staff_orb", "wand"]

var id := ""                          ## пусто: кулаки
var damage: Array[float] = []
var mana: Array[float] = [0.0, 0.0, 0.0]
var hit_at := 0.0
var time := 0.0
var last := 0.0
var reach := 0.0
var arc := 0.0
var look := ""
var blunt := false

static func of(what: String) -> Weapon:
	var w := Weapon.new()
	if not Balance.WEAPONS.has(what): return w
	var q: Dictionary = Balance.WEAPONS[what]
	w.id = what
	w.damage.assign(q.damage)
	if q.has("mana"): w.mana.assign(q.mana)
	w.hit_at = q.hit_at; w.time = q.time; w.last = q.last; w.reach = q.reach; w.arc = q.arc
	w.look = LOOKS.get(what, "slash")
	w.blunt = what in BLUNT
	return w

func _init() -> void:
	hit_at = Balance.PUNCH_HIT_AT; time = Balance.PUNCH_TIME; last = Balance.PUNCH_LAST_TIME
	reach = Balance.PUNCH_RANGE; arc = Balance.PUNCH_ARC

func fists() -> bool: return id == ""
## Урон i-го удара серии. У кулаков его на ходу меняют правила.
func bite(i: int) -> float: return Balance.PUNCH_DAMAGE[i] if fists() else damage[i]
func lasts(i: int) -> float: return last if i == 2 else time
