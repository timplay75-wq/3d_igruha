extends RefCounted
## Ледяная стена между магами. Враг бьёт в неё снарядами, потом фаерболом. eye=1: камера вплотную.
## end=crack: в 1,2 с герой её раскалывает; end=melt: тает сама; end=flame: враг жжёт её огнемётом; end=hide: враг стоит вплотную за ней.
var w: IceWall
func hero(s: Node, it: Intent) -> void:
	var at: Vector3 = s.duel.hero.global_position + Vector3(0.4, 0, -3.0)
	var end: String = s.arg.get("end", "")
	it.ground = at
	if s.arg.has("eye"): s.duel.camera.set_process(false); s.duel.camera.look_at_from_position(at + Vector3(2.6, 3.0, 4.2), at + Vector3(0, 0.8, 0))
	for q in Combat.fields(s): w = q as IceWall
	if w == null or w.over or s.t < 1.2: return
	if end == "crack": w.crack(s.duel.hero)
	if end == "melt": w.life = minf(w.life, w.age + 1.4)
func foe(s: Node, it: Intent) -> void:
	it.aim = s.duel.hero.chest()
	var end: String = s.arg.get("end", "")
	if end == "": it.bolt = s.t > 0.7 and s.t < 1.6; it.fireball = s.t > 1.7 and s.t < 2.6
	if end == "flame": it.flame = s.t > 0.7
	if end == "hide" or end == "flame": it.move = Vector2(0, 1)
