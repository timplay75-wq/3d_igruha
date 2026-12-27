extends RefCounted
## Ледяной ветер. eye=1: камера вплотную сбоку от пути; wet=1: между магами лежит наледь, ветер леденеет на лету;
## heat=1: в 1,2 с в вихрь влетает огонь; ember=1: на пути горит земля.
var laid := false
var fed := false
func start(s: Node) -> void:
	var h: Mage = s.duel.hero
	if s.arg.has("eye"):
		var at := h.global_position + Vector3(0.4, 0, -3.0)
		s.duel.camera.set_process(false); s.duel.camera.look_at_from_position(at + Vector3(4.4, 2.6, 2.6), at + Vector3(0, 0.6, -0.6))
func hero(s: Node, _it: Intent) -> void:
	var h: Mage = s.duel.hero
	if not laid:
		laid = true
		if s.arg.has("wet"): FrostStrip.run(h, "frost"); IceGroundFx.frost(Combat.fields(s)[0] as FrostStrip)
		if s.arg.has("ember"): var z := FirePillar.spawn(h, h.global_position + Vector3(0.3, 0, -3.6)); Fx.pillar(z); z.age = Balance.PILLAR_DELAY - 0.05
	if s.arg.has("heat") and s.t > 1.2 and not fed:
		fed = true
		for v in Combat.vortexes(s): v.feed(0.9)
func foe(s: Node, it: Intent) -> void: it.aim = s.duel.hero.chest()
