extends RefCounted
## Холод вокруг. eye=1: камера вплотную; walk=1: маг ходит дугой; end=off: в 2,0 выключает; end=fire: в него летит фаербол.
var fell := false
func hero(s: Node, it: Intent) -> void:
	var h: Mage = s.duel.hero
	if s.arg.has("eye"):
		var at := h.global_position
		s.duel.camera.set_process(false); s.duel.camera.look_at_from_position(at + Vector3(3.2, 3.0, 4.6), at + Vector3(0, 0.5, -0.4))
	if s.arg.has("walk"): it.move = Vector2(sin(s.t * 2.0), -cos(s.t * 2.0)) * 0.8
	if s.t < 1.6 or fell: return
	fell = true
	if s.arg.get("end", "") == "off": h.spell("chill").press()
	if s.arg.get("end", "") == "fire": var p := Projectile.spawn(s.duel.foe, Projectile.Kind.FIREBALL, 0.8); s.duel.foe.fireball_thrown.emit(p)
func foe(s: Node, it: Intent) -> void: it.aim = s.duel.hero.chest()
