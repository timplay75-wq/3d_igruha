extends RefCounted
## Мороз по земле. eye=1: камера вплотную сбоку; end=crack: в 1,0 с раскол; end=gust: в 1,0 с порыв; end=fire: на неё падает фаербол; walk=1: враг идёт вдоль неё.
var f: FrostStrip
var fell := false
func hero(s: Node, it: Intent) -> void:
	if s.arg.has("eye"):
		var at: Vector3 = s.duel.hero.global_position + Vector3(0.2, 0, -3.6)
		s.duel.camera.set_process(false); s.duel.camera.look_at_from_position(at + Vector3(4.6, 3.4, 3.6), at + Vector3(0, 0.3, -0.4))
	for q in Combat.fields(s): if q is FrostStrip: f = q as FrostStrip
	if s.t < 1.0: return
	var end: String = s.arg.get("end", "")
	if end == "gust": it.gust = s.t < 1.1
	if fell or f == null: return
	fell = true
	if end == "crack": f.crack(s.duel.hero)
	if end == "fire": var p := Projectile.spawn(s.duel.foe, Projectile.Kind.FIREBALL, 1.0); s.duel.foe.fireball_thrown.emit(p)
func foe(s: Node, it: Intent) -> void:
	it.aim = s.duel.hero.chest()
	if s.arg.has("walk"): it.move = Vector2(0, 1)
