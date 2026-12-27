extends RefCounted
## Сцены для съёмки огня. what=side: враг сбоку, полоса идёт вдоль взгляда камеры. what=gust: стена в трёх метрах, потом по ней порыв.
## what=blade: сквозь стену летит разрез. what=crowd: героя обступили. at_gust: когда нажать порыв или разрез.
var from := Vector3.ZERO
func start(s: Node) -> void:
	var h: Mage = s.duel.hero; var f: Mage = s.duel.foe
	match s.arg.get("what", ""):
		"side": f.global_position = h.global_position + Vector3(float(s.arg.near), 0, -0.6)
		"gust", "blade": f.global_position = h.global_position + Vector3(0.6, 0, -6.2)
	f.reset_physics_interpolation(); from = h.global_position
func hero(s: Node, it: Intent) -> void:
	var what: String = s.arg.get("what", "")
	if what != "gust" and what != "blade": return
	it.ground = from + Vector3(0.2, 0, -3.0)
	if s.t > float(s.arg.get("at_gust", "1.7")) and s.t < float(s.arg.get("at_gust", "1.7")) + 0.1: it.set(what, true)
