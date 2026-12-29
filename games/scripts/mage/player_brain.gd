class_name PlayerBrain
extends Brain
## Клавиши и мышь превращаются в намерения мага.

var camera: Camera3D
var _dash := false
var _shield := false
var _potion := false

func _unhandled_input(e: InputEvent) -> void:
	if not mage.control: return
	if e.is_action_pressed("dash"): _dash = true
	var i := Kit.slots.find("shield")
	if i >= 0 and e.is_action_pressed(Kit.KEYS[i]): _shield = true
	if e.is_action_pressed("potion"): _potion = true

func think(it: Intent, _dt: float) -> void:
	it.move = Input.get_vector("left", "right", "up", "down")
	for i in Kit.KEYS.size():
		if not Kit.slots[i] in ["", "shield"]: it.set(Kit.slots[i], Input.is_action_pressed(Kit.KEYS[i]))
	it.punch = Input.is_action_pressed("punch")
	it.dash = _dash; it.shield = _shield; it.potion = _potion
	_dash = false; _shield = false; _potion = false
	if camera:
		it.aim = _mouse_on(Balance.CHEST, it.aim)
		it.ground = _mouse_on(0.0, it.ground)

## Точка под курсором на заданной высоте. Для снарядов берём высоту груди: куда навёл, туда и летит.
func _mouse_on(y: float, was: Vector3) -> Vector3:
	var m := camera.get_viewport().get_mouse_position()
	var from := camera.project_ray_origin(m)
	var dir := camera.project_ray_normal(m)
	if dir.y > -0.01: return was
	return from + dir * ((y - from.y) / dir.y)
