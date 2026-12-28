class_name Field
extends Node3D
## То, что скилл оставил в мире: стена, наледь, полоса огня, ураган. Наследник отвечает на общие вопросы,
## и тогда о нём знают все: огонь его греет, лёд студит, ветер сквозь него загорается или леденеет, враги обходят. Сами правила: Laws.

var source: Mage
var skill := ""                       ## id скилла: по нему считаются попадания
var age := 0.0

## Поставить в мир. Дальше Field живёт сам и убирает себя через gone().
func place(src: Mage, id: String, at: Vector3) -> void:
	source = src
	skill = id
	position = at
	src.get_parent().add_child(self)
	add_to_group("fields")
	reset_physics_interpolation()

## Больше ни на что не влияет, только догорает на экране ещё linger секунд.
func gone(linger := 1.0) -> void:
	if not is_in_group("fields"): return
	remove_from_group("fields")
	get_tree().create_timer(linger, false).timeout.connect(queue_free)

func hot() -> bool: return false      ## горит: ветер от него загорается
func cold() -> bool: return false     ## ледяное: ветер от него леденеет, вихрь становится ледяным
## Задевает ли полоса от a до b шириной wide в каждую сторону.
func covers(_a: Vector3, _b: Vector3, _wide: float) -> bool: return false

func might() -> float: return 0.0     ## сила огня: столько теряет ледяной снаряд, пролетая насквозь
func loose() -> bool: return false    ## просто горящая земля: ветер её сдувает

## Сквозь него пролетел лёд такой силы.
func torn(_at: Vector3, _force: float) -> void: pass

func burns_for() -> float: return 0.0   ## сколько ещё гореть этой земле; 0: это не горящая земля
func snuff() -> void: pass              ## задуло
func creep(_dir: Vector3, _who: Mage) -> void: pass   ## огонь перебирается дальше по ветру

# что с ним делают другие. k: 1 это полный фаербол, струя огнемёта даёт около 1 за секунду
func warm(_k: float, _who: Mage) -> void: pass
func cool(_k: float, _who: Mage) -> void: pass
func blow(_dir: Vector3, _who: Mage) -> void: pass         ## порыв ветра
func crack(_who: Mage) -> void: pass                       ## раскол: ледяное взрывается
func breaks() -> bool: return cold()                      ## есть ли тут что взрывать расколу
func crack_worth(_m: Fighter) -> float: return 0.0         ## сколько урона получит этот боец, если взорвать сейчас
## Ударили прямо в него: снаряд, разрез, кулак, меч. Только для того, во что можно попасть (стена).
func struck(_amount: float, _school: Spells.School, _at: Vector3, _who: Fighter) -> void: pass
## Пропадёт ли здесь влетевший снаряд: сгорит, унесёт ветром. Разрезов это не касается.
func eats(_kind: Projectile.Kind, _school: Spells.School) -> bool: return false

## Насколько опасно идти отсюда (me) с такой скоростью: 0 безопасно, 1 неприятно, от 3 уходить. size: радиус тела.
func danger(_me: Vector3, _vel: Vector3, _size: float) -> float: return 0.0

## Через сколько секунд будет один сильный удар, от которого стоит рвануться. INF: такого не будет.
func strikes_in() -> float: return INF
## В какую сторону отсюда ближе всего наружу.
func way_out(me: Vector3) -> Vector3:
	var to := flat(me - global_position)
	return to.normalized() if to.length() > 0.2 else Vector3.ZERO

static func flat(v: Vector3) -> Vector3: return Vector3(v.x, 0, v.z)
## Расстояние по земле от точки p до отрезка ab.
static func gap(p: Vector3, a: Vector3, b: Vector3) -> float:
	var q := Vector2(p.x, p.z)
	return Geometry2D.get_closest_point_to_segment(q, Vector2(a.x, a.z), Vector2(b.x, b.z)).distance_to(q)
