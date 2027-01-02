class_name Intent
extends RefCounted
## Чего боец хочет в этот тик. Игрок заполняет это клавишами, ИИ своими решениями.
## Сам боец не знает, кто им управляет, поэтому правила у всех одинаковые.

var move := Vector2.ZERO          ## куда идти, x вправо, y к камере, длина до 1
var aim := Vector3.ZERO           ## точка прицела на высоте груди
var ground := Vector3.ZERO        ## точка прицела на земле (для столба огня и рассечения)

# удерживаемые
var bolt := false
var fireball := false
var flame := false
var pillar := false
var punch := false
var blade := false
var gust := false
var vortex := false
var sweep := false
var rift := false
var wave := false
var drill := false
# нажатия (на один тик)
var dash := false
var mana_dash := false                ## рывок сквозь урон, за ману
var shield := false
var potion := false
# удары рыцаря, тоже нажатия
var swing := false
var chop := false
var lunge := false
var bash := false                     ## удар щитом
var shot := false                     ## натянуть лук и выстрелить
var fan := false                      ## выстрелить веером
var pierce := false                   ## тяжёлой стрелой
var throw := false                    ## бросить копьё
var smoke := false                    ## разбить дымовую шашку
var flurry := false                   ## несколько быстрых уколов подряд
var spin := false                     ## раскрутиться с дубиной
var stone := false                    ## бросить камень
var cuts := false                     ## прорезать воздух, следы полетят сами
var hop := false                      ## отскочить туда, куда идёт (move)

## Скиллы из отдельных файлов (Spells): id: держит ли. Читать и писать можно как обычные: intent.set("ice_wall", true).
var more := {}

func _set(what: StringName, v: Variant) -> bool:
	if not Spells.has(what): return false
	more[String(what)] = v
	return true

func _get(what: StringName) -> Variant: return more.get(String(what), false) if Spells.has(what) else null

func clear() -> void:
	more.clear()
	move = Vector2.ZERO
	bolt = false; fireball = false; flame = false; pillar = false; punch = false
	blade = false; gust = false; vortex = false; sweep = false; rift = false; wave = false; drill = false
	dash = false; mana_dash = false; shield = false; potion = false
	hop = false
	swing = false; chop = false; lunge = false; bash = false; shot = false
	fan = false; pierce = false; throw = false; smoke = false; flurry = false; spin = false; stone = false; cuts = false
