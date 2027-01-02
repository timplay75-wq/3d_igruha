extends GoblinCamp
## Частокол на лугу: ворота с юга, сбоку пролом, лачуга шамана посередине. Средний лагерь.

func _init() -> void: where = Where.MEADOW

func form() -> void:
	trails = [way([Vector2(0.6, 20), Vector2(0.2, 12), Vector2(0, 6), Vector2(0, 0.6)]), way([Vector2(22, -8), Vector2(13, -5.4), Vector2(6.4, -2.4)])]
	ground([oval(m(0, -2.4), Vector2(17.6, 13.0), 32, 0.05), strip(way([Vector2(0, 8), Vector2(0.2, 12), Vector2(0.6, 17)]), 7.0, 0.3)])
	hero_at = v3(m(0.4, 14.6))
	ring_of_stakes(m(0, -2.6), Vector2(12.0, 9.2), [[90.0, 4.2], [-14.0 if flip > 0 else 194.0, 3.6]])
	hearth(m(0, 0.4), 4, 0.0); hearth(m(-7.0, -3.6), 4, 30.0, false)
	hut(m(0, -6.0))
	thrones.append(m(7.2, -7.4))
	_tent(m(-6.2, -8.2), turn_(-24)); _tent(m(-10.0, 0.2), turn_(-75)); _tent(m(6.4, 3.0), turn_(120))
	loot(m(4.4, -10.0), true); _wood(m(-3.3, -10.2)); hides(m(8.6, 0.4), turn_(75)); loot(m(-5.6, 3.6))
	hedgehog(m(-3.4, 9.0), turn_(8)); hedgehog(m(3.4, 9.0), turn_(-8)); hedgehog(m(14.4, -2.4), turn_(70), 1.8)
	torch(m(-2.0, -8.9)); torch(m(3.0, -3.6)); torch(m(-3.0, -3.6))
	strong = way([Vector2(4.6, -1.6), Vector2(-3.4, -1.0), Vector2(7.6, -4.2), Vector2(-3.6, -6.6), Vector2(3.4, 3.4), Vector2(-7.4, 0.4)])
	far = way([Vector2(3.6, -7.2), Vector2(-8.6, -6.4), Vector2(5.2, 0.8), Vector2(-3.4, 2.8), Vector2(8.4, -2.0)])
	guards = way([Vector2(1.4, 5.0), Vector2(10.0, -5.0)])
