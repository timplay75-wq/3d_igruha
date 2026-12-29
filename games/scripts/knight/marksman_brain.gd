class_name MarksmanBrain
extends ArcherBrain
## Голова сильного лучника: чаще всего копит тяжёлую стрелу, а от подошедшего уходит кувырком и стреляет с места. Зажат в угол: деться некуда.

var _want := Knight.Act.SHOT
var _breaks := false                  ## увидит щит: возьмёт тяжёлую стрелу
var _snap := false                    ## только что отскочил: стреляет быстрой и сразу

func join(s: Squad) -> void:
	super(s)
	_snap = false
	_choose()

func _choose() -> void:
	var k := _rng.randf()
	_want = Knight.Act.PIERCE if k < Balance.MARKSMAN_HEAVY else Knight.Act.FAN if k < Balance.MARKSMAN_HEAVY + 0.25 else Knight.Act.SHOT
	_breaks = _rng.randf() < 0.7

func _shot() -> Knight.Act:
	if _snap: return Knight.Act.SHOT
	return Knight.Act.PIERCE if _breaks and foe.shielded() else _want

func _loose(it: Intent, a: Knight.Act) -> void:
	it.shot = a == Knight.Act.SHOT
	it.fan = a == Knight.Act.FAN
	it.pierce = a == Knight.Act.PIERCE
	_snap = false
	_choose()

func think(it: Intent, dt: float) -> void:
	super(it, dt)
	if foe == null or squad == null or not foe.alive() or mood != Mood.FIGHT or errand != Vector3.INF or _now < _wake: return
	if it.hop or _off().length() > Balance.ARCHER_NEAR or not me.can_hop(): return
	var out := _back()
	if out == Vector3.ZERO: return
	it.shot = false; it.fan = false; it.pierce = false
	it.aim = foe.chest()
	it.move = Vector2(out.x, out.z)
	it.hop = true
	_snap = true
	_rest = 0.0
	_flee = 0.0
	_calm = BRAVES

## Куда отскочить: прямо от героя или чуть вбок. Ноль: сзади стена или обрыв.
func _back() -> Vector3:
	var away := -_off().normalized()
	for a: float in [0.0, 0.45, -0.45, 0.9, -0.9, 1.35, -1.35]:
		var dir := away.rotated(Vector3.UP, a * _side)
		if Place.now.room(me, dir, me.hop_far + 0.4) >= me.hop_far + 0.2 and Place.now.over(_flat(me.global_position) + dir * me.hop_far, 0.4) <= 0.0 and not FieldSense.bad(me, _flat(me.global_position) + dir * me.hop_far, 0.2): return dir
	return Vector3.ZERO

## Веер шире одной стрелы: своих проверяет на всех трёх путях.
func _clear(a: Knight.Act) -> bool:
	if a != Knight.Act.FAN: return super(a)
	var from := _flat(me.global_position)
	for i in [-1, 0, 1]:
		if not _free_line(from, from + _off().rotated(Vector3.UP, deg_to_rad(me.blow(a).spread * i)) * 1.15): return false
	return true
