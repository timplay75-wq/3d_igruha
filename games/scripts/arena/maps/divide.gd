extends BuiltArena
## Перегородка: небольшой двор, поперёк которого стоит разбитая стена с двумя проходами.

func build() -> void:
	kit.look("ruin")
	outline = cut_rect(Vector2.ZERO, Vector2(24, 20), 3.0)
	hero_at = Vector3(0, 0, 7.0)
	foe_at = Vector3(0, 0, -6.6)
	show_at = Vector3(0, 0, 4.6)
	spots = [Vector3(0, 0, -6.6), Vector3(-3.4, 0, -5.8), Vector3(3.4, 0, -6.4), Vector3(-7.2, 0, -4.4), Vector3(7.6, 0, -4.4), Vector3(-1.8, 0, -8.4), Vector3(1.8, 0, -8.4)]
	rim_wall(north_high)
	# стена посередине: два прохода по бокам от среднего куска
	wall(Vector2(-3.2, 0), Vector2(3.2, 0), 1.7)
	wall(Vector2(-11.8, 0), Vector2(-7.0, 0), 1.5)
	wall(Vector2(7.0, 0), Vector2(11.8, 0), 1.5)
	pillar(Vector2(-5.2, 4.6), 0.6, 1.5)
	pillar(Vector2(5.2, -4.4), 0.6, 2.2)
	for p: Vector2 in [Vector2(-10.6, -5.4), Vector2(10.6, -5.4), Vector2(-3.2, 1.2), Vector2(3.2, -1.2)]: brazier(p)
