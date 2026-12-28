class_name Steam
extends Field
## Облако пара там, где огонь встретил лёд. Никого не ранит, но маги и лучники сквозь него промахиваются.
## Ветер и взрыв его разгоняют, а новая встреча рядом подпитывает.

signal grew
signal ended

var radius := 1.0
var life := 1.0                        ## сколько ещё висит
var _look := 0.0

## Огонь и лёд сошлись в точке at, k: сила слабейшего из них. n: кто угодно с поля боя.
static func puff(n: Node3D, at: Vector3, k: float) -> void:
	if Balance.STEAM <= 0.0 or k < Balance.STEAM_LEAST or not n.is_inside_tree(): return
	at = flat(at)
	var size := lerpf(Balance.STEAM_SIZE.x, Balance.STEAM_SIZE.y, clampf(k, 0.0, 1.0))
	var all: Array[Steam] = []
	for q in Combat.fields(n): if q is Steam: all.append(q as Steam)
	for s in all:
		if s.global_position.distance_to(at) > s.radius: continue
		s.radius = clampf(s.radius + size * 0.15, size, Balance.STEAM_MOST)
		s.life = Balance.STEAM
		s.grew.emit()
		return
	if all.size() >= Balance.STEAM_CLOUDS: all[0].life = minf(all[0].life, 0.2)
	var s := Steam.new()
	s.radius = size
	s.life = Balance.STEAM
	s.position = at
	n.get_parent().add_child(s)
	s.add_to_group("fields")
	s.reset_physics_interpolation()
	IceGroundFx.cloud(s)

## Насколько пар закрывает прямой путь от a до b: 0 совсем нет, 1 густой.
static func on_way(n: Node, a: Vector3, b: Vector3) -> float:
	var worst := 0.0
	for q in Combat.fields(n): if q is Steam and q.covers(a, b, -(q as Steam).radius * 0.25): worst = maxf(worst, clampf((q as Steam).life / 0.6, 0.0, 1.0))
	return worst

func covers(a: Vector3, b: Vector3, wide: float) -> bool: return gap(global_position, a, b) < radius + wide

## Ветер: облако сносит, и оно сразу редеет.
func blow(dir: Vector3, _who: Mage) -> void:
	life = minf(life, 0.35)
	create_tween().tween_property(self, "global_position", global_position + dir * 1.5, 0.35)

func _physics_process(dt: float) -> void:
	if not is_in_group("fields"): return
	age += dt
	life -= dt
	_look -= dt
	if _look <= 0.0:
		_look = 0.2
		if Combat.vortexes(self).any(func(v: Vortex) -> bool: return covers(v.global_position, v.global_position, v.radius())): life = minf(life, 0.35)
	if life <= 0.0: ended.emit(); gone(1.3)
