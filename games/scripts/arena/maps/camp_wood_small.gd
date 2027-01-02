extends GoblinCamp
## Поляна в лесу: костёр, два шатра, с юга тропа. Малый лагерь.

func _init() -> void: where = Where.WOOD

func form() -> void:
	trails = [way([Vector2(0.5, 17), Vector2(1.2, 10), Vector2(0.2, 4), Vector2(0, -3)])]
	ground([oval(m(0, -2.5), Vector2(10.5, 8.4), 26, 0.07), strip(way([Vector2(0, 3), Vector2(1.2, 9), Vector2(0.5, 15)]), 5.6, 0.3)])
	hero_at = v3(m(0.7, 12.6))
	hearth(m(0, -3.0), 4, 35.0)
	_tent(m(-5.6, -6.6), turn_(-28)); _tent(m(5.2, -7.4), turn_(22))
	loot(m(7.0, -3.2)); _wood(m(-7.6, -2.4)); hides(m(0.2, -8.9))
	fallen(m(-7.6, 2.2), m(-3.4, 3.6), 0.45)
	skull_pole(m(3.6, 4.2)); skull_pole(m(-2.0, 4.9))
	tree_in(m(6.2, 1.8), 1.0)
	strong = way([Vector2(0, -6.2), Vector2(2.9, -5.6)])
	far = way([Vector2(-3.2, -6.2), Vector2(4.0, -4.0), Vector2(-4.6, -3.2)])
	guards = way([Vector2(1.8, 2.6)])
