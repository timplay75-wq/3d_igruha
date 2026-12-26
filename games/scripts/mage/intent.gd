class_name Intent
extends RefCounted
## Чего маг хочет в этот тик. Игрок заполняет это клавишами, ИИ своими решениями.
## Сам маг не знает, кто им управляет, поэтому правила у обоих одинаковые.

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
var shield := false
var potion := false

func clear() -> void:
	move = Vector2.ZERO
	bolt = false; fireball = false; flame = false; pillar = false; punch = false
	blade = false; gust = false; vortex = false; sweep = false; rift = false; wave = false; drill = false
	dash = false; shield = false; potion = false
