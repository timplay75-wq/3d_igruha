class_name HammerBrain
extends KnightBrain
## Голова молотобойца: идёт напролом и на своих рядом оглядывается только через раз, поэтому его можно подманить к толпе.

var _careless := false

func _pick_next() -> void:
	super()
	_careless = _rng.randf() < 0.5

func _can_lunge() -> bool: return false
func _clear(a: Knight.Act) -> bool: return _careless or super(a)
