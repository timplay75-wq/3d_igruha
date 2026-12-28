class_name Spell
extends RefCounted
## Скилл в своём файле. Маг создаёт по одному на каждый и сам ведёт его: платит, считает время, прерывает ударом.
## Обычный скилл: begin один раз, потом run каждый тик, пока тот не вернёт true. Скилл-переключатель: instant и press.
## Всё, что скилл оставляет в мире, это Field или Projectile. Картинку и звук он вызывает сам: Fx, IceFx, FireFx, WindFx, Sfx.

var id := ""
var mage: Mage
var t: float:                         ## сколько секунд длится этот каст
	get: return mage.act_time

# ------------------------------------------------------------ цена
func cost() -> float: return 0.0      ## маны за нажатие. Меню спрашивает цену без мага, поэтому mage здесь не трогать
func price() -> String: return "%d маны" % roundi(cost())   ## цена словами для меню
func grows() -> bool: return false    ## цена растёт, пока держишь: на экране рядом с ней плюс

# ------------------------------------------------------------ обычный скилл
func ready() -> bool: return true     ## можно ли начать сейчас (ману проверяет маг)
func begin() -> void: pass
func run(_dt: float) -> bool: return true                  ## true: каст закончен
func stop(_broken: bool) -> void: pass                     ## каст кончился: сам или его сбили. Зовётся всегда
func held() -> bool: return mage.holds(id)                 ## держит ли клавишу
func walk() -> float: return 0.5      ## во сколько раз медленнее идёт во время каста
func turn() -> float: return 22.0     ## как быстро поворачивается, рад/с
func charging() -> float: return -1.0 ## 0..1: кольцо заряда у прицела; меньше нуля, кольца нет
func carries() -> bool: return false  ## несёт сам, как рывок: ходьба и толчки не действуют
func carry() -> Vector3: return Vector3.ZERO
func stands(_h: Hit) -> bool: return false                 ## устоит под этим ударом: каст не сбит, урон и толчок как обычно

## Куда придётся удар, пока он ещё замахивается (Mage.zone). Пусто: враги узнают о нём, когда он уже в мире.
func zone() -> Dictionary: return {}
func field() -> Field: return null             ## что он держит в мире, пока колдует

# ------------------------------------------------------------ переключатель
func instant() -> bool: return false  ## не занимает рук: сработал по нажатию, даже посреди другого каста
func press() -> void: pass
func on() -> bool: return false       ## включён: значок на экране горит

func tick(_dt: float) -> void: pass   ## каждый тик, пока маг жив, и без каста тоже
func reset() -> void: pass            ## новый бой: всё выключить и убрать своё
func warm() -> void: pass             ## показать свои эффекты разом под чёрным экраном, чтобы видеокарта заранее собрала шейдеры. Сцена сама потом всё уберёт

# ------------------------------------------------------------ вид
## Поза руки. s: 1 левая, -1 правая; mine: ведущая ли она сейчас. Ключи, какие нужны:
## pos, dir, palm, pole (Vector3), weight, curl, k (скорость перехода), twist, bend, nod, sink (присел, метры).
func pose(_s: float, _mine: bool) -> Dictionary: return {}
func hands() -> Array: return [Fx.WIND, 1.5]               ## цвет и яркость ладоней
func frame(_dt: float, _mid: Vector3) -> void: pass        ## каждый кадр во время каста; mid: точка между ладонями в мире

# ------------------------------------------------------------ помощь
## Точка под прицелом на земле, не дальше far от мага и не за краем арены.
func ground(far: float) -> Vector3:
	var to := mage.intent.ground - mage.global_position
	to.y = 0
	return mage._ground_at(to.limit_length(far))

## Удар от этого скилла.
func hit(kind: Hit.Kind, amount: float, m: Fighter, from: Vector3) -> Hit:
	var way := m.global_position - from
	way.y = 0
	var h := Hit.make(kind, amount, mage, m.chest() - way.normalized() * m.hit_radius())
	h.skill = id
	return h
