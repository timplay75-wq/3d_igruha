extends BuiltArena
## Временная заготовка: пустое место, пока нет пещеры.
func build() -> void:
	outline = rect(Vector2.ZERO, Vector2(20, 20))
	hero_at = Vector3(0, 0, 5)
	foe_at = Vector3.ZERO
	rim_wall(north_high)
