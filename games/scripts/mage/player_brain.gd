class_name PlayerBrain
extends Brain
## Клавиши и мышь превращаются в намерения мага.

var camera: Camera3D
var _dash := false
var _mana_dash := false
var _shield := false
var _potion := false

func _unhandled_input(e: InputEvent) -> void:
	if not mage.control: return
	var way := ReadyTree.dash()
	if Kit.dashes() and (e.is_action_pressed("dash") or _on_place("dash", e)): _dash = true; _mana_dash = _mana_dash or way == ReadyTree.Way.SAME
	if way == ReadyTree.Way.OWN and e.is_action_pressed("mana_dash"): _mana_dash = true
	if _on_place("shield", e): _shield = true
	if e.is_action_pressed("potion"): _potion = true

## Нажали клавишу места, на котором стоит этот скилл.
func _on_place(id: String, e: InputEvent) -> bool:
	var i := Kit.slots.find(id)
	return i >= 0 and e.is_action_pressed(Kit.KEYS[i])

func think(it: Intent, _dt: float) -> void:
	it.move = Input.get_vector("left", "right", "up", "down")
	for i in Kit.KEYS.size():
		if not Kit.slots[i] in ["", "shield", "dash"]: it.set(Kit.slots[i], Input.is_action_pressed(Kit.KEYS[i]))
	it.punch = Input.is_action_pressed("punch")
	it.dash = _dash; it.mana_dash = _mana_dash; it.shield = _shield; it.potion = _potion
	_dash = false; _mana_dash = false; _shield = false; _potion = false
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
