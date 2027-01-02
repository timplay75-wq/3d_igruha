extends GoblinCamp
## Бурелом: упавшие стволы делят поляну на части, прямо к шаману не пройти. Средний лагерь.

func _init() -> void: where = Where.WOOD

func form() -> void:
	trails = [way([Vector2(-4.5, 19), Vector2(-4.2, 11), Vector2(-3.0, 5), Vector2(-5.5, -2.5)]), way([Vector2(-5.5, -2.5), Vector2(0.4, -6.4), Vector2(7.8, -3.6)]), way([Vector2(22, 3), Vector2(14, 1.4), Vector2(7.8, -3.6)])]
	ground([oval(m(0, -3.2), Vector2(15.6, 11.2), 32, 0.06), strip(way([Vector2(-3, 5), Vector2(-4.2, 11), Vector2(-4.5, 16.5)]), 6.0, 0.3)])
	hero_at = v3(m(-4.4, 14.2))
	hearth(m(-6.2, -2.8), 4, 30.0); hearth(m(8.0, -3.6), 4, 10.0, false)
	fallen(m(-13.4, 2.0), m(-6.6, 4.4), 0.6); fallen(m(8.8, 5.6), m(0.0, 3.2), 0.65); fallen(m(1.4, -4.6), m(2.6, 0.6), 0.6); fallen(m(-3.6, -10.0), m(-9.4, -7.4), 0.5)
	hedgehog(m(-4.9, 5.9), turn_(-20), 1.8); hedgehog(m(12.4, 2.0), turn_(60)); hedgehog(m(3.4, 1.9), turn_(15), 1.6)
	hut(m(1.6, -11.0))
	thrones.append(m(8.4, -8.4))
	_tent(m(-11.8, -4.2), turn_(-70)); _tent(m(12.6, -5.8), turn_(60)); _tent(m(-7.0, -10.6), turn_(-20))
	loot(m(5.6, -10.8), true); _wood(m(-12.0, -0.6)); hides(m(11.2, -9.2), turn_(35))
	skull_pole(m(-0.9, 5.2)); skull_pole(m(-6.2, 6.4)); torch(m(-1.6, -8.4)); torch(m(4.7, -8.2))
	strong = way([Vector2(-0.6, -5.6), Vector2(4.6, -5.6), Vector2(-2.4, -1.0), Vector2(6.6, -0.2), Vector2(-9.0, -5.6), Vector2(10.6, -1.0)])
	far = way([Vector2(-3.4, -7.4), Vector2(5.0, -2.6), Vector2(-9.8, -2.6), Vector2(11.0, -6.8), Vector2(-5.6, -6.2)])
	guards = way([Vector2(-3.6, 3.0), Vector2(10.4, 1.0)])
