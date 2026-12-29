class_name Marksman
extends Archer
## Сильный лучник. Три выстрела: быстрый, веер из трёх стрел и тяжёлая стрела, которую долго тянет.
## Тяжёлая светится, прошибает мана-снаряд и ломает щит, но фаербол и порыв её останавливают.
## От подошедшего уходит кувырком, даже бросив начатый выстрел, и тут же стреляет.

var _nocked_until := 0.0

func sort() -> String: return "marksman"

func _measure() -> void:
	super()
	hp_max = Balance.MARKSMAN_HP
	hop_every = Balance.MARKSMAN_HOP
	hop_far = Balance.ROLL_FAR
	hop_time = Balance.ROLL_TIME
	wits = 0.9

func can_hop() -> bool: return hop_in <= 0.0 and bound_left <= 0.0 and (act == Act.NONE or aiming() and winding() and not locked())

func _set_act(a: Act) -> void:
	var rolled := act == Act.HOP
	super(a)
	# из кувырка встаёт уже со стрелой на тетиве
	if rolled and a == Act.NONE: _nocked_until = clock + 0.15
	if a == Act.SHOT and clock < _nocked_until: act_time = Balance.ROLL_NOCKED

func hard_blow() -> Act: return Act.PIERCE

func _loose() -> void:
	if act != Act.FAN: super(); return
	var twins := {}                                                  # кого задел веер, считаем один раз, хоть стрел и три
	for i in [-1, 0, 1]:
		var p := Arrow.loose(self, _blow, i * _blow.spread)
		p.twins = twins
		loosed.emit(p)
