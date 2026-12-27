extends RefCounted
## Сцены для съёмки огня. what=side: враг сбоку, полоса идёт вдоль взгляда камеры. what=gust: стена в трёх метрах, потом по ней порыв.
## what=blade: сквозь стену летит разрез. what=crowd: героя обступили рыцари и машут мечами. at_gust: когда нажать порыв или разрез.
var from := Vector3.ZERO
func start(s: Node) -> void:
	var h: Mage = s.duel.hero; var f: Mage = s.duel.foe
	match s.arg.get("what", ""):
		"side": f.global_position = h.global_position + Vector3(float(s.arg.near), 0, -0.6)
		"gust", "blade": f.global_position = h.global_position + Vector3(0.6, 0, -6.2)
		"crowd":
			for i in 4:
				var k: Knight = s.duel.knights[i]; var a := 0.5 + TAU * i / 4.0; var at: Vector3 = h.global_position + Vector3(sin(a), 0, cos(a)) * [1.7, 2.1, 1.8, 2.6][i]
				var b: Brain = s.Hands.new(); b.does = func(it: Intent) -> void: it.aim = h.chest(); if s.t > 0.05 and s.t < 0.15: it.set("swing", true)
				k.appear(true); k.reset(at, h.global_position); k.control = true; k.set_brain(b)
	f.reset_physics_interpolation(); from = h.global_position
func hero(s: Node, it: Intent) -> void:
	var what: String = s.arg.get("what", "")
	if what != "gust" and what != "blade": return
	it.ground = from + Vector3(0.2, 0, -3.0)
	if s.t > float(s.arg.get("at_gust", "1.7")) and s.t < float(s.arg.get("at_gust", "1.7")) + 0.1: it.set(what, true)
