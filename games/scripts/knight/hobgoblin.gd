class_name Hobgoblin
extends HeavyKnight
## Хобгоблин: большой, здоровый и тёмный гоблин с тяжёлой дубиной. Обычные взмахи и удар сверху, удар на бегу ломает мана-щит.
## Раскрутка: несколько оборотов на ходу, каждый задевает всех вокруг. Потом стоит с кружащейся головой, тут его и бить.
## Слабые попадания сбивают только обычный взмах.

signal whirled(n: int)                 ## дубина прошла очередную треть круга

var _thirds := -1
var _when := {}                        ## кого и когда задел этот раскрут

func sort() -> String: return "hobgoblin"

func _measure() -> void:
	super()
	hp_max = Balance.HOB_HP
	swift = Balance.KNIGHT_SWIFT * Balance.HOB_SWIFT
	lunge_rest = Balance.HOB_LUNGES
	heft = Balance.HOB_HEFT
	hard_share = 0.32
	mercy = Balance.HOB_OWN
	wits = 0.6

func hit_radius() -> float: return Balance.HOB_RADIUS
func tall() -> float: return Balance.HOB_TALL
func _shrugs(h: Hit) -> bool: return act in [Act.CHOP, Act.LUNGE, Act.SPIN] and not strong(h)

func _set_act(a: Act) -> void:
	_thirds = -1
	_when.clear()
	super(a)

## Крутится прямо сейчас.
func sweeping() -> bool: return act == Act.SPIN and _fell and act_time < _blow.windup + _blow.lasts
## Отдыхает после раскрутки: не бьёт и почти не идёт.
func dizzy() -> bool: return act == Act.SPIN and act_time >= _blow.windup + _blow.lasts
## На сколько градусов уже повернулся.
func turned() -> float: return 360.0 * _blow.turns * clampf((act_time - _blow.windup) / _blow.lasts, 0.0, 1.0) if act == Act.SPIN and _fell else 0.0

func move_mult() -> float:
	var k := super()
	return k * _blow.drift / 0.12 if sweeping() else 0.0 if dizzy() else k

func _cut() -> void:
	if act == Act.SPIN:
		var n := int(turned() / 120.0)
		if n != _thirds and turned() < 360.0 * _blow.turns: _thirds = n; whirled.emit(n)
		# следующий оборот бьёт заново
		for m: Fighter in _when.keys(): if act_time - _when[m] > _blow.lasts / _blow.turns * 0.7: _got.erase(m); _when.erase(m)
	super()

## Дубина начинает справа и идёт против часовой стрелки.
func _swept(m: Fighter) -> bool:
	if act != Act.SPIN: return super(m)
	var at := rad_to_deg(facing().signed_angle_to(Place.flat(m.global_position - global_position), Vector3.UP))
	return fposmod(turned() - 90.0 - at, 360.0) <= minf(60.0, turned())

func _edge(h: Hit, m: Fighter) -> void:
	if act == Act.LUNGE: h.heavy = true
	if act != Act.SPIN: return
	_when[m] = act_time
	h.push = Place.flat(m.global_position - global_position).normalized() * _blow.push
