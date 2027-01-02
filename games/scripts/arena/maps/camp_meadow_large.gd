extends GoblinCamp
## Стан в руинах: гоблины заняли старый храм, дыры в стенах заложили кольями. Передний двор с двумя кострами, задний с вожаком. Большой лагерь.

func _init() -> void: where = Where.MEADOW

func form() -> void:
	trails = [way([Vector2(-0.5, 23), Vector2(-0.2, 15), Vector2(0, 8), Vector2(0, -12)]), way([Vector2(28, 1), Vector2(19, 0.6), Vector2(8.4, -0.4)]), way([Vector2(-8.4, -0.4), Vector2(8.4, -0.4)])]
	ground([oval(m(0, -4.2), Vector2(21.5, 15.4), 38, 0.045), strip(way([Vector2(0, 9), Vector2(-0.2, 15), Vector2(-0.5, 20)]), 7.0, 0.3)])
	hero_at = v3(m(-0.3, 17.6))
	hearth(m(-8.6, 0.8), 5, 10.0); hearth(m(8.6, 0.4), 5, 30.0); hearth(m(0, -11.0), 4, 45.0, false)
	# внешняя стена: старая кладка и колья через раз
	wall(m(-15.6, -13.0), m(-15.8, -6.4), 1.7); stakes(way([Vector2(-15.8, -6.0), Vector2(-16.2, -1.0), Vector2(-15.2, 4.4)])); wall(m(-14.8, 5.0), m(-9.4, 7.6), 0.85); stakes(way([Vector2(-9.0, 7.7), Vector2(-5.6, 8.2), Vector2(-2.6, 8.2)]))
	stakes(way([Vector2(2.6, 8.2), Vector2(6.0, 8.0), Vector2(8.4, 7.6)])); wall(m(8.8, 7.5), m(14.6, 5.2), 0.85); stakes(way([Vector2(15.2, 4.6), Vector2(15.8, 2.6)])); stakes(way([Vector2(16.0, -2.0), Vector2(16.0, -6.0)])); wall(m(15.9, -6.4), m(15.4, -12.8), 1.7)
	for q: Vector2 in way([Vector2(-2.6, 8.2), Vector2(2.6, 8.2), Vector2(15.8, 2.6), Vector2(16.0, -2.0)]): _gatepost(q)
	# стена между дворами, в ней два прохода и пролом
	wall(m(-11.6, -6.0), m(-5.6, -5.8), 1.25); wall(m(-1.9, -5.7), m(1.9, -5.7), 1.1); wall(m(5.4, -5.8), m(11.4, -6.1), 1.25)
	for q: Array in [[Vector2(-4.0, 3.2), 1.9], [Vector2(4.0, 3.2), 0.8], [Vector2(-4.0, -1.6), 1.2], [Vector2(4.0, -1.6), 2.0], [Vector2(-5.0, -10.4), 1.9], [Vector2(5.0, -10.4), 1.5]]: pillar(way([q[0]])[0], 0.55, q[1])
	throne(m(0, -16.6))
	hut(m(-11.4, -11.6), turn_(-20)); hut(m(11.4, -11.8), turn_(20))
	thrones.append(m(0.0, -2.0))
	_tent(m(-12.6, -2.0), turn_(-70)); _tent(m(12.2, 3.4), turn_(100)); _tent(m(-7.2, 5.2), turn_(-160)); _tent(m(-5.8, -14.6), turn_(-20)); _tent(m(6.0, -15.0), turn_(20))
	loot(m(12.4, -3.2), true); loot(m(-13.0, 2.4)); hides(m(7.4, 5.4)); _wood(m(-2.9, -14.8))
	for q: Vector2 in way([Vector2(-2.3, -14.9 + 1.2), Vector2(2.3, -13.7), Vector2(-5.2, -5.0), Vector2(5.0, -5.0)]): torch(q)
	hedgehog(m(-4.0, 10.6), turn_(12)); hedgehog(m(4.0, 10.6), turn_(-12)); hedgehog(m(18.4, 2.8), turn_(80), 1.8); skull_pole(m(-7.6, -8.0)); skull_pole(m(7.6, -8.0))
	strong = strong + way([Vector2(-3.6, -8.2), Vector2(3.6, -8.2), Vector2(-6.0, -3.4), Vector2(6.2, -3.4), Vector2(1.6, 1.8), Vector2(-8.0, -12.8), Vector2(8.0, -13.0)])
	far = way([Vector2(-10.4, -3.6), Vector2(10.0, -4.0), Vector2(-12.0, -0.0 + 4.6), Vector2(-3.4, -12.4), Vector2(3.4, -12.6), Vector2(0.0, -7.6), Vector2(-7.4, -9.6), Vector2(7.6, -9.8)])
	guards = way([Vector2(-1.6, 6.0), Vector2(1.7, 6.2), Vector2(13.6, 0.4), Vector2(-0.4, 3.2)])
