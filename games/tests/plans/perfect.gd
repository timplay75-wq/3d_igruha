extends RefCounted
## Щит или рывок точно вовремя: tests/shoot.sh plan=res://tests/plans/perfect.gd how=shield f=bolt at=0.4,0.5,0.7. how: shield или dash, f: чем бьёт враг.
var done := false
func hero(s: Node, it: Intent) -> void:
	var me: Mage = s.duel.hero
	if done: return
	for n in s.get_tree().get_nodes_in_group("projectiles"):
		var p := n as Projectile
		if p.source == me or p.reaches_in(me.global_position, me.hit_radius(), 0.10) == INF: continue
		done = true
		print("нажал в ", snappedf(s.t, 0.01))
		it.move = Vector2(1, 0)
		it.set(s.arg.get("how", "shield"), true)
func foe(s: Node, it: Intent) -> void: if s.t >= 0.0 and s.t < 0.1: it.set(s.arg.get("f", "bolt"), true)
