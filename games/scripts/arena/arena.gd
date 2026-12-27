class_name Arena
extends Place
## Круглый двор с колоннами. Модель и коллайдеры приходят из arena.glb (tools/build_arena.py),
## здесь только материал, огонь в жаровнях, преграды для частиц огня и ответы о форме карты.

const RADIUS := 13.35                 ## дальше этого от центра стоять нельзя

func _ready() -> void:
	hero_at = Vector3(0, 0, 5.2)
	foe_at = Vector3(0, 0, -4.4)
	covers = covers_of(self)
	if DisplayServer.get_name() == "headless": return
	var m := Fx.mat(SH_STONE)
	for i in find_children("*", "MeshInstance3D", true, false): (i as MeshInstance3D).material_override = m
	for f in find_children("Fire_*", "Node3D", true, false): _fire(f as Node3D)
	for c in covers: _stops_fire(Vector3(c.y * 1.75, 5.0, c.y * 1.75), Vector3(c.x, 2.5, c.z))
	var n := 16
	for i in n:
		var a := TAU * i / n
		_stops_fire(Vector3(6.2, 6.0, 2.0), Vector3(sin(a), 0, cos(a)) * (RADIUS + 1.55) + Vector3.UP * 3.0, a)
	_stops_fire(Vector3(34, 1, 34), Vector3(0, -0.5, 0))

func hold(p: Vector3, margin := 0.0) -> Vector3: return flat(p).limit_length(RADIUS - margin)
func over(p: Vector3, margin := 0.0) -> float: return maxf(0.0, flat(p).length() - (RADIUS - margin))
func edge(p: Vector3, dir: Vector3) -> Vector3: return -flat(p).normalized() if p.length() > RADIUS - 0.6 and dir.dot(p) > 0.0 else Vector3.ZERO

## Если прямой путь закрыт колонной, сначала к её краю.
func toward(from: Vector3, goal: Vector3, size: float, side: float) -> Vector3:
	var best := INF
	var out := goal
	for c in covers:
		var mid := Vector3(c.x, 0, c.z)
		var r := c.y + size + 0.35
		if goal.distance_to(mid) < r or from.distance_to(mid) < c.y: continue
		var near := Geometry3D.get_closest_point_to_segment(mid, from, goal)
		if near.distance_to(mid) >= r or from.distance_to(mid) > best: continue
		best = from.distance_to(mid)
		var off := near - mid
		if off.length() < 0.15: off = (goal - from).cross(Vector3.UP) * side
		out = mid + off.normalized() * (r + 0.3)
	return out

## От группы бегают по кругу вдоль стены, поэтому и считаем по кругу.
func ahead(p: Vector3, run: Vector3, t: float) -> Vector3:
	var r := p.length()
	if r < 4.0: return p + run * t
	var way := p / r
	return way.rotated(Vector3.UP, p.cross(run).y / (r * r) * t) * clampf(r + way.dot(run) * t, 0.0, RADIUS - 1.8)
