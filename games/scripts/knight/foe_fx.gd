class_name FoeFx
## Эффекты щита, лука и стрелы. Кирпичики те же, что у остальных эффектов: Fx.

const IRON := Color(1.0, 0.88, 0.66)

## Удар пришёлся в щит и отскочил.
static func guard(at: Vector3, n: Vector3) -> void:
	Fx.glow(at, IRON, 0.9, 0.12, 2.2)
	Fx.sparks(at, n, IRON, 10, 7.0, 55.0, 0.9, 0.3)

## Щит отбросило: дальше он открыт.
static func guard_open(at: Vector3, away: Vector3) -> void:
	Fx.glow(at, IRON, 2.2, 0.2, 3.0)
	Fx.sparks(at, away, IRON, 26, 10.0, 70.0, 1.2, 0.45)
	Fx.add_shake(0.3)
	Fx.hit_stop(0.05)

## Ударили щитом.
static func bash(at: Vector3, way: Vector3) -> void:
	Fx.glow(at, IRON, 1.6, 0.14, 2.2)
	Fx.sparks(at, way, IRON, 12, 7.0, 60.0, 1.0, 0.3)
	Fx.dust(at, way, 6, 3.5, 0.8, 0.4)
	Fx.add_shake(0.34)
	Fx.hit_stop(0.05)
