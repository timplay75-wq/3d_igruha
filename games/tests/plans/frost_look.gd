extends RefCounted
## Посмотреть холод на теле: tests/shoot.sh plan=res://tests/plans/frost_look.gd frost=chill|freeze|crack|fire|bind who=foe|hero|knight at=...
## chill: холод растёт до 0,45, потом до 0,8; freeze: замёрз в миг 0 и стоит до конца; crack: в миг 0,6 лёд разбит; fire: растоплен; bind: ноги примёрзли.
var done := {}; var who: Fighter; var by: Mage
func once(k: String, when: bool) -> bool:
	if not when or done.has(k): return false
	done[k] = true; return true
func hit(amount: float, set_up: Dictionary) -> void:
	var h := Hit.make(set_up.get("kind", Hit.Kind.ICE), amount, by, who.chest())
	for k: String in set_up: if k != "kind": h.set(k, set_up[k])
	who.take_hit(h)
func start(s: Node) -> void:
	var name_: String = s.arg.get("who", "foe")
	who = s.duel.hero if name_ == "hero" else s.duel.foe; by = s.duel.foe if name_ == "hero" else s.duel.hero
	if name_ == "knight":
		var k: Knight = s.duel.knights[0]
		k.appear(true); k.reset(s.duel.hero.global_position + Vector3(2.4, 0, -2.0), s.duel.hero.global_position); k.visual().reset(); k.set_brain(Brain.new()); k.control = true; who = k
func hero(s: Node, _it: Intent) -> void:
	match s.arg.get("frost", "freeze"):
		"chill":
			if once("a", s.t >= 0.0): hit(0.0, {chill = 0.45})
			if once("b", s.t >= 0.5): hit(0.0, {chill = 0.35})
		"bind": if once("a", s.t >= 0.0): hit(0.0, {bind = 1.4})
		var how:
			if once("a", s.t >= 0.0): hit(0.0, {chill = 1.0})
			if how == "crack" and once("b", s.t >= 0.6): hit(30.0, {kind = Hit.Kind.BLADE, push = Vector3(0, 0, -5)})
			if how == "fire" and once("b", s.t >= 0.6): hit(10.0, {kind = Hit.Kind.FIREBALL, burns = true})
func foe(s: Node, it: Intent) -> void: if s.t < 0.0: it.move = Vector2(1, 0)     # идёт вбок: видно, как замирает на ходу
