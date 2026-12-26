extends Brain
## Маг по сценарию: что делать, каждый шаг решает функция does.
var does: Callable
func think(it: Intent, _dt: float) -> void: does.call(it)
