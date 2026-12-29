class_name MarksmanBrain
extends ArcherBrain
## Голова сильного лучника. Стреляет быстрой стрелой и веером, каждый четвёртый выстрел тяжёлый. По тому, кто уворачивается, чаще веер,
## по тому, кто стоит, тяжёлая вне очереди, сквозь огонь тоже она. От подошедшего уходит кувырком и стреляет с места. Зажат в угол: деться некуда.

var _dice := 0.5                      ## жребий на следующий выстрел
var _since := 0                       ## сколько выстрелов прошло после тяжёлой
var _lively := 1.0                    ## как герой двигался последние пару секунд: 0 стоит, 1 бегает
var _breaks := false                  ## увидит щит: возьмёт тяжёлую стрелу
var _snap := false                    ## только что отскочил: стреляет быстрой и сразу

func join(s: Squad) -> void:
	super(s)
	_snap = false
	_since = 0
	_lively = 1.0
	_choose()

func _choose() -> void:
	_dice = _rng.randf()
	_breaks = _rng.randf() < 0.4

func _shot() -> Knight.Act:
	if _snap: return Knight.Act.SHOT
	if _since + 1 >= Balance.MARKSMAN_EVERY or _breaks and foe.shielded() or _burning(): return Knight.Act.PIERCE
	if _lively < Balance.MARKSMAN_STILL: return Knight.Act.PIERCE if _dice < Balance.MARKSMAN_PUNISHES else Knight.Act.SHOT
	return Knight.Act.FAN if _dice < lerpf(0.35, 0.65, minf(_lively, 1.0)) else Knight.Act.SHOT

## Между ними горит земля: обычная стрела сгорит, а тяжёлая пролетит и загорится.
func _burning() -> bool: return Combat.fire_on_way(me, me.global_position, foe.global_position) >= Balance.ARROW_BURNS

func _sees() -> bool: return not Combat.wall_between(me, me.chest(), foe.chest())

func _loose(it: Intent, a: Knight.Act) -> void:
	it.shot = a == Knight.Act.SHOT
	it.fan = a == Knight.Act.FAN
	it.pierce = a == Knight.Act.PIERCE
	_since = 0 if it.pierce else _since + 1
	_snap = false
	_choose()

func think(it: Intent, dt: float) -> void:
	if foe: _lively = lerpf(_lively, _flat(foe.velocity).length() / Balance.SPEED, minf(1.0, dt / 0.8))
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
