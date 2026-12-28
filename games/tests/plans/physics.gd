extends RefCounted
## Физика стихий на снимках: what=ball разрез раздувает чужой шар, drill сверло прошивает его, creep порыв гонит огонь по земле, steam лёд сквозь огонь.
func start(s: Node) -> void:
	var h: Mage = s.duel.hero
	var f: Mage = s.duel.foe
	var way := Field.flat(f.global_position - h.global_position).normalized()
	s.get_tree().create_timer(0.35, false).timeout.connect(func() -> void:
		_stage(s, h, f, way))
func _stage(s: Node, h: Mage, f: Mage, way: Vector3) -> void:
	match s.arg.what:
		"ball", "drill":
			var b := Projectile.spawn(f, Projectile.Kind.FIREBALL, 0.8 if s.arg.what == "ball" else 1.0); b.vel *= 0.4; f.fireball_thrown.emit(b)
			if s.arg.what == "drill": var p := Projectile.spawn(h, Projectile.Kind.DRILL, 1.0); p.vel *= 0.4; h.blade_fired.emit(p)
		"creep", "steam":
			var z := FirePillar.spawn(h, h.global_position + way * 3.6); h.pillar_placed.emit(z); z.age = Balance.PILLAR_DELAY - 0.05
func hero(s: Node, it: Intent) -> void:
	if s.arg.what == "creep": it.set("gust", s.t > 0.5 and s.t < 0.6)
	if s.arg.what == "steam": it.set("shackles", s.t > 0.1 and s.t < 1.4)
