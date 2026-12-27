class_name Hit
extends RefCounted
## Одно попадание.

enum Kind { BOLT, FIREBALL, PILLAR, FLAME, BURN, PUNCH, BLADE, GUST, VORTEX, SLAM, SWORD, ARROW, BARREL, TRAP }

var kind := Kind.BOLT
var amount := 0.0
var source: Fighter
var pos := Vector3.ZERO
var push := Vector3.ZERO          ## толчок, м/с
var stagger := 0.0                ## на сколько секунд теряется управление
var breaks_cast := true
var burns := false                ## поджигает
var heavy := false                ## ломает щит при любой силе
var ground := false               ## жжёт горящая земля, а не струя
var held := false                 ## пришлось в щит рыцаря: прошло мало, с ног не сбило

var fanned := false               ## ветер раздул огонь на горящем

static func make(k: Kind, dmg: float, src: Fighter, p: Vector3) -> Hit:
	var h := Hit.new()
	h.kind = k; h.amount = dmg; h.source = src; h.pos = p
	return h
