extends GoblinCamp
## Нора: одна пещера, костёр посередине, вход с юга узкий, сбоку закуток с добычей. Малый лагерь.

func _init() -> void: where = Where.CAVE

func form() -> void:
	trails = []
	ground([oval(m(0, -3.0), Vector2(9.0, 7.2), 26, 0.07), oval(m(8.6, -7.0), Vector2(3.6, 3.0), 14, 0.06), strip(way([Vector2(-0.6, 2), Vector2(1.6, 7.5), Vector2(0.4, 15)]), 3.9, 0.25)])
	hero_at = v3(m(0.7, 12.4))
	hearth(m(-0.4, -3.2), 4, 40.0)
	art.trunk(m(4.6, -1.2), 0.55); art.trunk(m(-5.4, -5.6), 0.6)
	loot(m(9.0, -7.6)); _tent(m(-5.0, -1.4), turn_(-70)); hides(m(-1.0, -9.0))
	skull_pole(m(2.9, 3.0)); skull_pole(m(-2.3, 2.9))
	for q: Array in [[m(-7.9, -3.2), 9, 1.4], [m(3.6, -9.2), 8, 1.2], [m(7.6, -1.6), 7, 1.1], [m(3.3, 8.6), 8, 1.2], [m(-0.9, 12.6), 6, 1.0]]: shroom_spot(q[0], q[1], q[2])
	strong = way([Vector2(0.2, -6.4), Vector2(3.6, -4.8)])
	far = way([Vector2(6.4, -5.6), Vector2(-3.4, -6.2), Vector2(2.9, -7.4)])
	guards = way([Vector2(0.6, 1.6)])
