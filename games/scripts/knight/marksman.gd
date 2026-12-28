class_name Marksman
extends Archer
## Сильный лучник. Три выстрела: быстрый, веер из трёх стрел и тяжёлая стрела, которую долго тянет.
## Тяжёлая прошибает мана-снаряд и ломает щит, но фаербол и порыв её останавливают. От подошедшего отскакивает и сразу стреляет.

func sort() -> String: return "marksman"

func _measure() -> void:
	super()
	hp_max = Balance.MARKSMAN_HP
	hop_every = Balance.MARKSMAN_HOP
	wits = 0.9

func hard_blow() -> Act: return Act.PIERCE

func _loose() -> void:
	if act != Act.FAN: super(); return
	var twins := {}                                                  # кого задел веер, считаем один раз, хоть стрел и три
	for i in [-1, 0, 1]:
		var p := Arrow.loose(self, _blow, i * _blow.spread)
		p.twins = twins
		loosed.emit(p)
