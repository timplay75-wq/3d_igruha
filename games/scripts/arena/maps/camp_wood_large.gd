extends GoblinCamp
## Стан в чаще: три костра, вокруг засеки и колья между деревьями, лачуги шаманов в разных углах. Большой лагерь.

func _init() -> void: where = Where.WOOD

func form() -> void:
	trails = [way([Vector2(0.5, 22), Vector2(0.2, 14), Vector2(0, 7), Vector2(0, -11)]), way([Vector2(-27, -1), Vector2(-18, -0.4), Vector2(-9, -1.0), Vector2(0, 0.5), Vector2(9, -1.6), Vector2(18, -1), Vector2(27, 0)])]
	ground([oval(m(0, -4.0), Vector2(20.5, 14.0), 38, 0.06), strip(way([Vector2(0, 8), Vector2(0.2, 14), Vector2(0.5, 19)]), 7.0, 0.3)])
	hero_at = v3(m(0.4, 16.6))
	hearth(m(-9.0, 0.4), 5, 20.0); hearth(m(9.0, -0.6), 5, 50.0); hearth(m(0, -9.2), 4, 45.0, false)
	throne(m(0, -15.0))
	hut(m(-14.6, -9.0), turn_(-35)); hut(m(14.8, -9.4), turn_(35))
	thrones.append(m(3.2, 2.8))
	var south: Array = [[Vector2(-15.6, 5.8), Vector2(-10.0, 7.2), Vector2(-6.6, 7.4)], [Vector2(-5.4, 7.5), Vector2(-2.6, 7.0)], [Vector2(2.8, 7.0), Vector2(8.0, 7.3), Vector2(13.6, 6.2)]]
	for q: Array in [south[0], south[2]]: stakes(way(q)); _gatepost(way(q)[0]); _gatepost(way(q)[-1])
	hedgehog(m(-3.8, 9.4), turn_(15)); hedgehog(m(4.0, 9.6), turn_(-12)); hedgehog(m(-17.6, 2.4), turn_(75)); hedgehog(m(17.8, 1.6), turn_(100))
	fallen(m(-3.4, -2.6), m(-4.6, -7.2), 0.6); fallen(m(8.8, -5.6), m(3.8, -4.4), 0.6); fallen(m(-12.4, -4.2), m(-8.0, -5.8), 0.5)
	_tent(m(-14.0, 2.8), turn_(-60)); _tent(m(-8.4, -11.8), turn_(-20)); _tent(m(7.8, -12.8), turn_(20)); _tent(m(14.4, 2.6), turn_(70)); _tent(m(5.6, -14.6), turn_(12))
	loot(m(-4.6, -14.2), true); loot(m(12.8, -4.6)); _wood(m(-16.6, -2.2)); hides(m(10.6, -9.6), turn_(30)); hides(m(-9.4, 5.2))
	for q: Vector2 in way([Vector2(-2.4, -13.6), Vector2(2.4, -13.6), Vector2(-3.6, 5.6), Vector2(3.8, 5.6)]): torch(q)
	skull_pole(m(-5.8, 2.6)); skull_pole(m(5.4, 3.6)); skull_pole(m(-11.0, -9.0)); skull_pole(m(11.6, -7.2))
	tree_in(m(-6.6, -3.4), 1.1); tree_in(m(12.6, -12.4), 1.2)
	strong = strong + way([Vector2(-5.8, -1.8), Vector2(5.6, -2.0), Vector2(-3.0, -11.6), Vector2(3.2, -11.4), Vector2(-0.4, -3.6), Vector2(-11.6, -6.6), Vector2(11.8, -6.0)])
	far = way([Vector2(-6.4, -8.8), Vector2(6.2, -8.0), Vector2(-11.8, -2.0), Vector2(12.2, -1.8), Vector2(1.6, -5.8), Vector2(-5.4, -11.6), Vector2(9.8, -3.6), Vector2(-2.0, -5.6)])
	guards = way([Vector2(-1.6, 4.6), Vector2(1.8, 5.2), Vector2(-15.4, -0.4), Vector2(15.8, 0.0)])
