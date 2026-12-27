extends BuiltArena
## Всё сразу: для проверки кирпичиков и ловушек, в список арен не входит.

func build() -> void:
	kit.look("forge")
	outline = cut_rect(Vector2.ZERO, Vector2(30, 24), 4.0)
	hero_at = Vector3(0, 0, 8)
	foe_at = Vector3(0, 0, -8)
	show_at = Vector3(0, 0, 8)
	spots = [Vector3(0, 0, -8), Vector3(-5, 0, -8), Vector3(5, 0, -8)]
	pit(oval(Vector2(-7, 0), Vector2(3.2, 4.2), 18, 0.08))
	lava(oval(Vector2(7.5, 0), Vector2(3.0, 4.0), 20, 0.08))
	rim_wall(north_high)
	wall(Vector2(-2, -3), Vector2(3, -3), 1.6)
	parapet(Vector2(-2, 5), Vector2(1.5, 5))
	pillar(Vector2(3.4, 5.6))
	boulder(Vector2(-11, 7), 1.0)
	spikes(Vector2(0, 0), Vector2(2.4, 2.4))
	saw(Vector2(-3, 9.6), Vector2(4, 9.6))
	geyser([Vector2(2.8, 1.5), Vector2(-2.6, 2.4)])
	spring(Vector2(11.5, 7.5))
	brazier(Vector2(-12, -7)); brazier(Vector2(12, -7))
	kit.crystal(Vector3(9.5, 0, 8.6), 1.3, Color(0.25, 0.6, 1.0), 1.5)
	kit.banner(Vector2(-4, -11.2)); kit.banner(Vector2(4, -11.2))
