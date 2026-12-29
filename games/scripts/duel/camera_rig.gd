class_name CameraRig
extends Camera3D
## Камера под наклоном, намертво привязана к игроку: ни запаздывания, ни сдвига к курсору.

const OFFSET := Vector3(0, 13.6, 9.2)

@export var offset := OFFSET
@export var look_height := 0.9
@export var ahead := 1.0              ## герой чуть выше середины экрана: снизу видно меньше, и там же панель скиллов
@export var view := 42.0

var target: Node3D
var zoom := 1.0                       ## колесо мыши
var cinema := false                   ## заставка: медленный облёт двора
var show_at := Vector3.ZERO           ## вокруг чего летает на заставке
var hold := 0.0                       ## сцена ведёт камеру сама: 1 стоит в shot, 0 обычная игра, между ними плавно
var shot := Transform3D()
var shot_fov := 40.0
var _t := 0.0

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	process_priority = 100
	process_mode = Node.PROCESS_MODE_ALWAYS

func _process(dt: float) -> void:
	if target == null: return
	_t += dt
	fov = 40.0 if cinema else view * (1.0 - 0.07 * smoothstep(0.0, 1.0, Fx.closer))
	if cinema:
		var a := 0.28 + sin(_t * 0.09) * 0.10
		look_at_from_position(show_at + Vector3(sin(a) * 8.6, 2.9 + sin(_t * 0.13) * 0.35, cos(a) * 8.6), show_at + Vector3(0.55, 1.35, 0))
		return
	var at := target.get_global_transform_interpolated().origin
	at.y = look_height
	at.z += ahead * zoom
	var k: float = Fx.shake * Fx.shake * Settings.shake
	var sh := Vector3(sin(_t * 71.0) + sin(_t * 43.0), sin(_t * 59.0 + 1.0), sin(_t * 67.0 + 2.0) + sin(_t * 37.0)) * 0.13 * k
	look_at_from_position(at + offset * zoom, at)
	position += sh
	if hold <= 0.0: return
	global_transform = global_transform.interpolate_with(shot, hold)
	fov = lerpf(fov, shot_fov, hold)

## На сколько метров точка вышла за край экрана игрока. 0 = её видно. Панель внизу тоже считаем краем.
func outside(p: Vector3) -> float:
	var win := get_viewport().get_visible_rect().size
	return beyond(target.global_position, p, zoom, win.x / win.y, view)

## То же без самой камеры: где стоит игрок, куда смотрим, приближение, пропорции экрана.
static func beyond(who: Vector3, p: Vector3, near := 1.0, aspect := 16.0 / 9.0, deg := 42.0) -> float:
	var back := OFFSET * near
	var fwd := -back.normalized()
	var v := p + Vector3.UP - (Vector3(who.x, 0.9, who.z + near) + back)
	var half := v.dot(fwd) * tan(deg_to_rad(deg * 0.5))             # половина высоты экрана на этой глубине
	var x := absf(v.x) - half * aspect * 0.97
	var y := v.dot(Vector3.RIGHT.cross(fwd))
	return maxf(0.0, maxf(x, maxf(y - half * 0.97, -y - half * 0.88)))

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP: zoom = maxf(0.7, zoom - 0.05)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN: zoom = minf(1.3, zoom + 0.05)
