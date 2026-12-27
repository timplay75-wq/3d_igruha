extends RefCounted
## Скиллы льда не по врагу: tests/shoot.sh plan=res://tests/plans/ice_shots_look.gd do=ice_beam hold=2 to=stone|air|run at=...
## stone: героя ставит перед камнем, и он целит в камень; air: целит мимо всех; run: враг бежит вокруг.
var way := Vector3.ZERO
func start(s: Node) -> void:
	var h: Mage = s.duel.hero
	match s.arg.get("to", ""):
		"stone":
			var best := INF
			for i in 64:
				var d := Vector3(0, 0, -1).rotated(Vector3.UP, TAU * i / 64.0)
				var r := Combat.ray(h, h.chest(), h.chest() + d * 9.0)
				if not r.is_empty() and h.chest().distance_to(r.position) > 2.5 and h.chest().distance_to(r.position) < best: best = h.chest().distance_to(r.position); way = d
		"air": way = Vector3(1, 0, -0.35).normalized()
func hero(s: Node, it: Intent) -> void:
	if way == Vector3.ZERO: return
	var at: Vector3 = s.duel.hero.global_position + way * 7.0
	it.aim = at + Vector3.UP; it.ground = at
func foe(s: Node, it: Intent) -> void: if s.arg.get("to", "") == "run": it.move = Vector2(1, 0)
