extends GoblinCamp
## Логово: большой зал с трещиной и три пещеры вокруг, ходы между ними идут по кругу. Большой лагерь.

func _init() -> void: where = Where.CAVE

func form() -> void:
	trails = []
	ground([oval(m(0, -2.6), Vector2(10.4, 8.4), 30, 0.06), oval(m(-15.4, -5.2), Vector2(6.6, 6.4), 22, 0.06), oval(m(15.4, -5.6), Vector2(6.6, 6.4), 22, 0.06), oval(m(0, -17.0), Vector2(9.6, 5.4), 26, 0.06),
		strip(way([Vector2(-8, -2.4), Vector2(-12, -3.4)]), 4.2, 0.2), strip(way([Vector2(8, -2.6), Vector2(12, -3.8)]), 4.2, 0.2), strip(way([Vector2(0, -9), Vector2(0, -14)]), 4.6, 0.2),
		strip(way([Vector2(-14.5, -9), Vector2(-12.5, -14.5), Vector2(-7, -17)]), 3.8, 0.2), strip(way([Vector2(14.5, -9), Vector2(12.5, -14.5), Vector2(7, -17)]), 3.8, 0.2), strip(way([Vector2(-0.6, 4), Vector2(1.2, 10), Vector2(0, 18)]), 4.6, 0.25)])
	hero_at = v3(m(0.2, 15.4))
	hearth(m(-4.6, -0.6), 5, 15.0); hearth(m(4.8, -1.0), 5, 50.0); hearth(m(-16.4, -4.4), 4, 30.0, false); hearth(m(16.2, -4.8), 4, 60.0, false); hearth(m(0, -16.2), 3, 30.0, false)
	hut(m(-17.2, -9.0), turn_(-25)); hut(m(17.2, -9.4), turn_(25))
	throne(m(0, -21.0))
	thrones.append(m(5.6, -17.4))
	for q: Array in [[m(0.2, -5.6), 0.7], [m(-7.6, -6.2), 0.55], [m(7.8, -6.4), 0.6], [m(-5.0, -18.6), 0.55], [m(12.2, -7.8), 0.5]]: art.trunk(q[0], q[1])
	_tent(m(-8.0, 1.6), turn_(-65)); _tent(m(8.2, 1.4), turn_(65)); _tent(m(-20.0, -5.0), turn_(-80)); _tent(m(-7.0, -14.6), turn_(-50)); _tent(m(20.0, -4.6), turn_(80))
	loot(m(7.4, -19.6), true); loot(m(13.6, -1.6)); hides(m(-13.8, -0.6)); loot(m(-3.2, -20.6))
	hedgehog(m(-2.6, 3.6), turn_(20), 1.8); skull_pole(m(-2.2, 6.6)); skull_pole(m(3.0, 6.4)); torch(m(-2.4, -10.6)); torch(m(2.5, -10.6)); torch(m(-10.6, -1.4)); torch(m(10.6, -1.8))
	for q: Array in [[m(-9.6, -4.6), 8, 1.2], [m(9.4, -5.0), 8, 1.2], [m(-12.4, -12.0), 8, 1.3], [m(12.2, -12.2), 8, 1.3], [m(3.2, 9.6), 8, 1.2], [m(-1.8, 14.0), 6, 1.0], [m(20.6, -8.2), 7, 1.1], [m(-3.0, -12.4), 6, 1.0]]: shroom_spot(q[0], q[1], q[2])
	strong = strong + way([Vector2(-1.2, -2.4), Vector2(1.6, 1.2), Vector2(-3.0, -5.4), Vector2(3.4, -5.0), Vector2(-13.0, -6.0), Vector2(13.2, -4.0), Vector2(-3.0, -18.2)])
	far = way([Vector2(-0.2, -8.2), Vector2(-7.4, -3.6), Vector2(7.6, -3.8), Vector2(-3.4, -15.0), Vector2(3.0, -14.6), Vector2(-18.6, -2.4), Vector2(18.4, -2.6), Vector2(-5.4, -7.4)])
	guards = way([Vector2(1.0, 4.6), Vector2(-5.8, 3.0), Vector2(6.0, 2.8), Vector2(-12.2, -3.0)])
