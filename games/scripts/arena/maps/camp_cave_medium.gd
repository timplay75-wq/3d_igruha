extends GoblinCamp
## За расщелиной: передний зал, через трещину два дощатых моста, на той стороне лачуга шамана. Средний лагерь.

func _init() -> void: where = Where.CAVE

func form() -> void:
	trails = []
	ground([oval(m(0, -3.6), Vector2(14.0, 11.6), 34, 0.06), strip(way([Vector2(1.0, 5), Vector2(-1.0, 10), Vector2(0.4, 18)]), 4.4, 0.25)])
	hero_at = v3(m(0.0, 15.2))
	rift(way([Vector2(-17, -4.2), Vector2(-11, -5.6), Vector2(-6, -5.0), Vector2(0, -5.9), Vector2(6, -5.2), Vector2(11, -6.0), Vector2(17, -5.0)]), 2.9, [[m(-6.6, -5.1), 2.6], [m(6.4, -5.3), 2.6]])
	hearth(m(-5.2, 0.8), 4, 35.0); hearth(m(6.0, 0.6), 4, 60.0, false); hearth(m(-4.6, -10.4), 3, 10.0, false)
	hut(m(2.0, -13.2))
	thrones.append(m(8.2, -10.6))
	art.trunk(m(0.4, -1.6), 0.6); art.trunk(m(-10.8, -1.8), 0.6); art.trunk(m(10.9, -2.4), 0.55)
	_tent(m(-10.0, 2.6), turn_(-65)); _tent(m(9.9, 3.4), turn_(75)); loot(m(6.0, -12.6), true); hides(m(-8.4, -11.6), turn_(-30))
	hedgehog(m(-2.2, 4.6), turn_(20), 1.8); skull_pole(m(3.8, 6.0)); skull_pole(m(-2.0, 6.9)); torch(m(-4.6, -7.6)); torch(m(4.5, -7.9))
	for q: Array in [[m(-12.8, -1.0), 9, 1.4], [m(12.6, 0.4), 8, 1.3], [m(-11.4, -8.6), 8, 1.3], [m(11.2, -9.4), 9, 1.3], [m(-2.6, 11.2), 7, 1.1], [m(2.0, 14.4), 7, 1.0]]: shroom_spot(q[0], q[1], q[2])
	strong = way([Vector2(6.4, -2.4), Vector2(-6.6, -2.4), Vector2(2.6, 1.8), Vector2(5.0, -9.2), Vector2(-7.4, -8.4), Vector2(-1.4, 1.6)])
	far = way([Vector2(-1.4, -8.4), Vector2(-8.8, -7.9), Vector2(1.6, -8.6), Vector2(9.0, -7.9), Vector2(3.2, -3.0)])
	guards = way([Vector2(1.6, 5.0), Vector2(-7.8, 4.6)])
