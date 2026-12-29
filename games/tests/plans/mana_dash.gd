extends RefCounted
## Мана-рывок навстречу снаряду: tests/shoot.sh plan=res://tests/plans/mana_dash.gd f=bolt at=0.4,0.5,0.6. from: когда рвануть, way=own: своя клавиша.
var done := false
func hero(s: Node, it: Intent) -> void:
	if ReadyTree._taken.is_empty(): ReadyTree._read = true; ReadyTree._taken = ["mana_dash"]; ReadyTree.way = ReadyTree.Way.OWN if s.arg.get("way", "") == "own" else ReadyTree.Way.SAME
	if done or s.t < float(s.arg.get("from", "0.35")): return
	done = true
	it.move = Vector2(1, 0) if s.arg.get("side", "") != "" else Vector2(0, -1)
	it.mana_dash = true
func foe(s: Node, it: Intent) -> void: if s.t >= 0.0 and s.t < 0.1: it.set(s.arg.get("f", "bolt"), true)
