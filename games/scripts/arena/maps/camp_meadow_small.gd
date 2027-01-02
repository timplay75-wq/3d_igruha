extends GoblinCamp
## Стоянка на лугу: валуны кольцом, между ними три прохода, рядом разграбленная телега. Малый лагерь.

func _init() -> void: where = Where.MEADOW

func form() -> void:
	trails = [way([Vector2(-1, 18), Vector2(-0.6, 11), Vector2(0.6, 5), Vector2(0, -2.5)]), way([Vector2(-16, -4), Vector2(-9, -4.4), Vector2(0, -2.5)])]
	ground([oval(m(0, -2.0), Vector2(13.5, 10.4), 28, 0.05), strip(way([Vector2(0, 5), Vector2(-0.6, 10), Vector2(-1, 15)]), 6.4, 0.3)])
	hero_at = v3(m(-0.8, 12.8))
	hearth(m(0, -2.6), 4, 20.0)
	for q: Array in [[-62, 1.35], [-88, 1.1], [-112, 1.45], [-138, 1.0], [-35, 1.0], [-8, 1.3], [16, 0.9], [122, 1.15], [145, 0.9], [44, 0.85]]:
		boulder(m(0, -2.6) + Vector2.from_angle(deg_to_rad(q[0])) * Vector2(7.1 * flip, 6.1) * rng.randf_range(0.96, 1.05), q[1])
	_tent(m(-3.4, -6.2), turn_(-18)); loot(m(3.6, -6.0))
	_cart(m(9.6, 1.6), turn_(-24)); skull_pole(m(2.9, 4.6)); skull_pole(m(-2.2, 4.3)); hides(m(-10.2, 0.6), turn_(60))
	strong = way([Vector2(0.4, -5.8), Vector2(3.6, -3.4)])
	far = way([Vector2(4.4, -1.2), Vector2(-4.2, -3.6), Vector2(-3.9, -0.4)])
	guards = way([Vector2(0.9, 2.2)])
