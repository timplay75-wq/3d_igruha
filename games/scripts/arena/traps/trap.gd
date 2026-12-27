class_name Trap
extends Node3D
## Ловушка или помощник арены. Действует на всех одинаково: и на героя, и на врагов.

## Насколько опасно идти отсюда с такой скоростью: 0 спокойно, от 3 надо уходить. Это слушают враги.
func danger(_me: Vector3, _vel: Vector3) -> float: return 0.0
## Во сколько раз неохотнее враги выбирают путь через эту точку.
func dear(_p: Vector3) -> float: return 1.0
## Перед боем всё сначала.
func restart() -> void: pass

func _living() -> Array[Fighter]: return Combat.fighters(self).filter(func(m: Fighter) -> bool: return m.alive())
func _seen() -> bool: return DisplayServer.get_name() != "headless"
