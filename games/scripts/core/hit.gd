class_name Hit
extends RefCounted
## Одно попадание.

enum Kind { BOLT, FIREBALL, PILLAR, FLAME, BURN, PUNCH, BLADE, GUST, VORTEX, SLAM, SWORD, ARROW, BARREL, TRAP, ICE, POISON }

var kind := Kind.BOLT
var amount := 0.0
var source: Fighter
var pos := Vector3.ZERO
var push := Vector3.ZERO          ## толчок, м/с
var stagger := 0.0                ## на сколько секунд теряется управление
var breaks_cast := true
var burns := false                ## поджигает
var burn_for := Balance.BURN_TIME ## и горит столько секунд
var full := false                 ## от полностью заряженной атаки
var heavy := false                ## ломает щит при любой силе
var ground := false               ## жжёт горящая земля, а не струя
var held := false                 ## пришлось в щит рыцаря: прошло мало, с ног не сбило

var poison := 0.0                 ## отравляет на столько секунд
var chill := 0.0                  ## холод: копится в бойце, от единицы он замерзает
var bind := 0.0                   ## на столько секунд примораживает ноги
var freeze := 0.0                 ## замораживает целиком на столько секунд сразу
var skill := ""                   ## id скилла, если он живёт в своём файле: для счёта попаданий
var again := false                ## то же нажатие уже попало раньше: в счёт не идёт
var cracked := false              ## разбил лёд на замёрзшем

var fanned := false               ## ветер раздул огонь на горящем

## Бьёт понемногу много раз в секунду: струя, луч, вихрь, наледь. От каждого раза не вздрагивают и не вскрикивают.
func drips() -> bool: return kind in [Kind.BURN, Kind.FLAME, Kind.VORTEX, Kind.POISON] or kind == Kind.ICE and not breaks_cast

static func make(k: Kind, dmg: float, src: Fighter, p: Vector3) -> Hit:
	var h := Hit.new()
	h.kind = k; h.source = src; h.pos = p
	# в огненном режиме огонь сильнее, а лёд слабее, в ледяном наоборот
	h.amount = dmg * ((src as Mage).power(Spells.school_of(k)) if src is Mage else 1.0)
	return h
