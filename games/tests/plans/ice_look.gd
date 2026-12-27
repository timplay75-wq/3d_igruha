extends RefCounted
## Посмотреть кирпичики льда: кристаллы, осколки, пар.
func start(s: Node) -> void:
	for i in 6:
		var k := MeshInstance3D.new(); k.mesh = IceFx.crystal(i); k.material_override = IceFx.ice(Fx.ICE, {cracks = i / 5.0}); k.scale = Vector3.ONE * 1.8; s.duel.add_child(k); k.global_position = s.duel.hero.global_position + Vector3(-3.5 + i * 1.3, 0, -2.6)
	s.get_tree().create_timer(0.4, false).timeout.connect(func() -> void:
		var at: Vector3 = s.duel.hero.global_position + Vector3(3.5, 1, 0)
		IceFx.shards(at, Vector3.UP); IceFx.mist(at + Vector3.DOWN * 0.7, 1.0)
		IceFx.thicket(s.duel.hero.global_position + Vector3(-3.5, 0, 0), 1.4, 12))
