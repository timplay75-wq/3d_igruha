class_name IceWall
extends Field
## Ледяная стена в мире. Твёрдая, как камень: держит тела, снаряды, взрывы, струю огнемёта и меч.
## Огонь её топит, ветер почти не берёт, а вихрь отскакивает и сам леденеет. Кого она застала на своём месте, того вытолкнет.

signal struck_at(at: Vector3, school: Spells.School, lost: float) ## попали, lost: какую долю прочности сняли
signal ended(how: End, from: Vector3)  ## from: откуда пришёл последний удар

enum End { MELTED, BROKEN, BURNT, CRACKED, CRUMBLED } ## растаяла сама, разбили, сжёг огонь, раскололи, осыпалась ради новой

var along := Vector3.RIGHT             ## вдоль стены
var way := Vector3.FORWARD             ## поперёк, от хозяина
var half := 1.0                        ## половина длины
var grown := 0.0                       ## столько метров в каждую сторону уже выросло
var life := 1.0
var hp := 1.0
var hp_max := 1.0
var wet := 0.0                         ## подтаяла от огня, 0..1
var over := false

var _body := StaticBody3D.new()
var _box := BoxShape3D.new()
var _shape := CollisionShape3D.new()
var _spot := Vector3.ZERO              ## куда пришёлся жар и далеко ли он был: запоминает covers, а спрашивает сразу за ним warm
var _off := 0.0
var _fire_by: Fighter
var _fire_at := -9.0
var _fire_took := 0.0
var _out := {}                         ## кого сейчас выталкивает: в какую сторону

## Где она встанет, если целить сюда: середина, направление от мага, половина длины. Колонны и край двора обходит: сдвигается или короче.
static func fit(who: Mage, aim: Vector3, except: Array[RID] = []) -> Dictionary:
	var to := Field.flat(aim - who.global_position)
	var dir := to.normalized() if to.length() > 0.2 else who.facing()
	var at := Combat.clamp_to_arena(who.global_position + dir * clampf(to.length(), Balance.WALL_NEAR, Balance.WALL_REACH))
	var side := dir.cross(Vector3.UP)
	# середина в колонне или в лаве: ближе к магу, пока не выйдет наружу
	for i in 24:
		if not _stone(who, at, except) and Place.now.heat(at) > 0.4: break
		at -= dir * 0.12
	var long := Balance.WALL_LONG * who.size(Spells.School.ICE)
	var free := [long, long]
	for i in 2:
		for off: float in [-0.35, 0.0, 0.35]:
			var from := at + dir * off + Vector3.UP * Balance.CHEST
			var q := PhysicsRayQueryParameters3D.create(from, from + side * (long if i else -long), Combat.LAYER_WORLD, except)
			var r := who.get_world_3d().direct_space_state.intersect_ray(q)
			if not r.is_empty(): free[i] = minf(free[i], from.distance_to(r.position))
		free[i] = minf(free[i], Place.now.land(at, side if i else -side, long, true))
	var lo := -minf(free[0], maxf(long * 0.5, long - free[1]))
	var hi := minf(free[1], long + lo)
	return {at = at + side * (lo + hi) * 0.5, dir = dir, half = maxf(0.4, (hi - lo) * 0.5)}

static func _stone(who: Fighter, at: Vector3, except: Array[RID]) -> bool:
	var ball := SphereShape3D.new()
	ball.radius = 0.38
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = ball
	q.transform.origin = at + Vector3.UP * Balance.CHEST
	q.collision_mask = Combat.LAYER_WORLD
	q.exclude = except
	return not who.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()

static func raise(src: Mage, id: String, aim: Vector3) -> IceWall:
	var mine: Array[Field] = Combat.fields(src).filter(func(q: Field) -> bool: return q is IceWall and q.source == src)
	mine.sort_custom(func(a: Field, b: Field) -> bool: return a.age > b.age)
	var gone_: Array[RID] = []
	while mine.size() >= Balance.WALL_MOST:
		var old := mine.pop_front() as IceWall
		gone_.append(old._body.get_rid())
		old.end(End.CRUMBLED, old.global_position)
	var f := fit(src, aim, gone_)
	var w := IceWall.new()
	w.way = f.dir
	w.along = (f.dir as Vector3).cross(Vector3.UP)
	w.half = f.half
	w.basis = Basis.looking_at(f.dir)
	w.life = Balance.WALL_LIFE * src.lasts(Spells.School.ICE)
	w.hp_max = Balance.WALL_HP * src.power(Spells.School.ICE)
	w.hp = w.hp_max
	w.place(src, id, f.at)
	Place.now.block_way(w, w.global_position - w.along * w.half, w.global_position + w.along * w.half, Balance.WALL_THICK)
	w._shoulder(0.0)                  # кого надо вынести, решаем до того, как стена упрётся в него боком
	return w

## Как врагу обойти ледяные стены по дороге от from к goal: [куда идти сначала, сколько всего метров]. Путь свободен: сама goal. Не обойти: INF метров.
## На картах с ходами обход ведёт сама карта (toward), а отсюда нужны только метры.
static func route(who: Fighter, from: Vector3, goal: Vector3) -> Array:
	var a := _on_floor(from)
	var b := _on_floor(goal)
	var walls: Array[PackedVector2Array] = []      # стена вместе с местом, которое нужно телу у её краёв
	var ends := PackedVector2Array([b])            # сама цель и точки за краями стен
	var bodies: Array[RID] = []
	for q in Combat.fields(who):
		var w := q as IceWall
		if w == null: continue
		var e := w.along * (w.half + who.hit_radius() * 0.9)
		walls.append(PackedVector2Array([_on_floor(w.global_position - e), _on_floor(w.global_position + e)]))
		bodies.append(w._body.get_rid())
	var free := func(p: Vector2, q: Vector2) -> bool:
		for w in walls: if Geometry2D.segment_intersects_segment(p, q, w[0], w[1]) != null: return false
		return true
	if walls.is_empty(): return [goal, a.distance_to(b)]
	if Place.now.maze: return [goal, Place.now.steps(from, goal)]
	if free.call(a, b): return [goal, a.distance_to(b)]
	for w in walls:
		for i in 2:
			var p := w[i] + (w[i] - w[1 - i]).normalized() * (who.hit_radius() * 0.1 + 0.3)
			if Place.now.over(Vector3(p.x, 0, p.y), 0.1) <= 0.0 and not _stone(who, Vector3(p.x, 0, p.y), bodies): ends.append(p)
	# от цели назад: сколько идти от каждого края
	var far := PackedFloat32Array([0.0])
	for i in range(1, ends.size()): far.append(INF)
	for n in ends.size():
		var better := false
		for i in range(1, ends.size()): for j in ends.size():
			var d := far[j] + ends[i].distance_to(ends[j])
			if i != j and d < far[i] - 0.01 and free.call(ends[i], ends[j]): far[i] = d; better = true
		if not better: break
	var out := goal
	var least := INF
	for i in range(1, ends.size()):
		var d := far[i] + a.distance_to(ends[i])
		if d < least and free.call(a, ends[i]): least = d; out = Vector3(ends[i].x, 0, ends[i].y)
	return [out, least]

## Стена, которая первой закрывает прямую дорогу к goal, или null.
static func in_way(who: Fighter, goal: Vector3) -> IceWall:
	var r := Combat.ray(who, who.chest(), Vector3(goal.x, Balance.CHEST, goal.z))
	return (r.collider as Node).get_parent() as IceWall if not r.is_empty() and r.collider is Node else null

## Ближайшая к точке p стена, или null.
static func by(p: Vector3) -> IceWall:
	var best: IceWall
	for q in Combat.fields(Place.now): if q is IceWall and (best == null or (q as IceWall).nearest(p).distance_to(p) < best.nearest(p).distance_to(p)): best = q as IceWall
	return best

## Куда по ней бить, если стоишь в точке p.
func nearest(p: Vector3) -> Vector3:
	return global_position + along * clampf(Field.flat(p - global_position).dot(along), -half + 0.2, half - 0.2) + Vector3.UP * Balance.CHEST

func _ready() -> void:
	_box.size = Vector3(0.6, Balance.WALL_HIGH, Balance.WALL_THICK)
	_shape.shape = _box
	_shape.position.y = Balance.WALL_HIGH * 0.5
	_body.collision_layer = Combat.LAYER_WORLD
	_body.collision_mask = 0
	_body.add_child(_shape)
	add_child(_body)

func _physics_process(dt: float) -> void:
	age += dt
	if over: return
	if grown < half:
		grown = half * minf(1.0, age / Balance.WALL_GROW)
		_box.size.x = maxf(0.6, grown * 2.0)
	_shoulder(dt)
	if age >= life: end(End.MELTED, global_position)

## Сколько ещё простоит, доля 0..1.
func left() -> float: return clampf(1.0 - age / life, 0.0, 1.0)

## Кто оказался внутри, того плавно выносит на ближнюю сторону, а если там камень, то на другую.
func _shoulder(dt: float) -> void:
	for m in Combat.fighters(self):
		var off := Field.flat(m.global_position - global_position)
		var z := off.dot(way)
		var need := Balance.WALL_THICK * 0.5 + Balance.BODY_RADIUS + 0.02
		if not _out.has(m):
			# пока растёт, уводим всех с её места заранее, иначе край погонит их вдоль стены. Потом держит уже сам коллайдер
			if not m.alive() or absf(z) > (need if grown < half else Balance.WALL_THICK * 0.5) or absf(off.dot(along)) > half + Balance.BODY_RADIUS * 0.6: continue
			var s := 1.0 if z > 0.0 else -1.0
			if _shut(m, way * s * (need - z * s + 0.3)) and not _shut(m, -way * s * (need + z * s + 0.3)): s = -s
			_out[m] = s
			_body.add_collision_exception_with(m)
		var side: float = _out[m]
		var more := need - z * side
		if more > 0.0 and m.alive() and absf(off.dot(along)) < half + Balance.BODY_RADIUS: m.global_position += way * side * minf(more, Balance.WALL_PUSH * dt)
		else:
			_out.erase(m)
			_body.remove_collision_exception_with(m)

## Некуда вынести: там камень или пропасть.
func _shut(m: Fighter, by: Vector3) -> bool: return Combat.wall_between(self, m.chest(), m.chest() + by) or Place.now.chasm(m.global_position + by)

func _exit_tree() -> void: if Place.now: Place.now.free_way(self)

# ------------------------------------------------------------ что с ней делают
func cold() -> bool: return not over
func covers(a: Vector3, b: Vector3, wide: float) -> bool:
	var e := along * half
	var p := Geometry2D.get_closest_points_between_segments(Vector2(a.x, a.z), Vector2(b.x, b.z), _on_floor(global_position - e), _on_floor(global_position + e))
	if a.distance_to(b) < 0.01: p = PackedVector2Array([_on_floor(a), Geometry2D.get_closest_point_to_segment(_on_floor(a), _on_floor(global_position - e), _on_floor(global_position + e))])
	_off = clampf((p[0].distance_to(p[1]) - Balance.WALL_THICK * 0.5 - 0.35) / maxf(wide, 0.1), 0.0, 1.0)
	_spot = Vector3(p[1].x, Balance.CHEST, p[1].y)
	return p[0].distance_to(p[1]) < wide + Balance.WALL_THICK * 0.5

static func _on_floor(v: Vector3) -> Vector2: return Vector2(v.x, v.z)

## Прямое попадание. Лёд о лёд не ломается, а крепнет.
func struck(amount: float, school: Spells.School, at: Vector3, who: Fighter) -> void:
	match school:
		Spells.School.FIRE: _lose(_once(amount * Balance.WALL_FIRE, who), school, at, who)
		Spells.School.WIND: _lose(amount * Balance.WALL_WIND, school, at, who)
		Spells.School.ICE: cool(amount / Balance.FIREBALL_DAMAGE_MAX, who as Mage); struck_at.emit(at, school, 0.04)
		_: _lose(amount, school, at, who)

## Жар рядом. Большая доля это взрыв: вплотную сносит, на краю только оплавит. Малыми долями приходит струя огнемёта и горящая земля.
func warm(k: float, who: Mage) -> void:
	if k < 0.15: _lose(k * Balance.WALL_FLAME, Spells.School.FIRE, _spot, who)
	else: _lose(_once(k * Balance.FIREBALL_DAMAGE_MAX * Balance.WALL_FIRE * lerpf(1.0, Balance.FIREBALL_SPLASH_EDGE, _off), who), Spells.School.FIRE, _spot, who)

func cool(k: float, _who: Mage) -> void:
	if over: return
	hp = minf(hp_max, hp + k * Balance.WALL_HEALS)
	wet = maxf(0.0, wet - k)

## Удар ветром на столько прочности. Горящий ветер ещё и подтапливает.
func gale(amount: float, hot: bool, at: Vector3, who: Fighter) -> void:
	if hot: _lose(amount / ((who as Mage).power(Spells.School.FIRE) if who is Mage else 1.0) * Balance.GALE_LIT, Spells.School.FIRE, at, who)
	else: _lose(amount, Spells.School.WIND, at, who)
func blow(dir: Vector3, who: Mage) -> void: struck(Balance.GUST_DAMAGE, Spells.School.WIND, global_position - dir * Balance.WALL_THICK * 0.5 + Vector3.UP * Balance.CHEST, who)

## Один и тот же огонь может прийти и ударом, и взрывом: берём то, что больше, а не сумму.
func _once(bite: float, who: Fighter) -> float:
	if who != _fire_by or age - _fire_at > 0.05: _fire_by = who; _fire_at = age; _fire_took = 0.0
	var more := maxf(0.0, bite - _fire_took)
	_fire_took += more
	return more

func _lose(amount: float, school: Spells.School, at: Vector3, who: Fighter) -> void:
	if over or amount <= 0.0: return
	if who is Mage: amount *= (who as Mage).power(school)
	hp -= amount
	if school == Spells.School.FIRE: wet = minf(1.0, wet + amount / hp_max * 1.3)
	struck_at.emit(at, school, amount / hp_max)
	if hp <= 0.0 and school == Spells.School.FIRE: Steam.puff(self, global_position, 0.8)
	if hp <= 0.0: end(End.BURNT if school == Spells.School.FIRE else End.BROKEN, who.global_position if who else at)

## Раскол: стена взрывается. Вплотную бьёт сильно и ломает щит, а осколки летят веером от того, кто расколол.
func crack(who: Mage) -> void:
	if over: return
	var out := way if Field.flat(global_position - who.global_position).dot(way) >= 0.0 else -way
	var fan := deg_to_rad(Balance.WALL_FAN) * signf(out.cross(along).y)
	var scored := [false]                                 # в счёт идёт только первый осколок, попавший во врага
	for i in Balance.WALL_SHARDS:
		var u := 2.0 * i / (Balance.WALL_SHARDS - 1) - 1.0
		var from := global_position + along * u * half * 0.7 + out * Balance.WALL_THICK * 0.5 + Vector3.UP * (Balance.CHEST + 0.25 * sin(i * 2.4))
		var p := Projectile.shard(who, skill, {
			vel = out.rotated(Vector3.UP, fan * (u + randf_range(-0.06, 0.06))) * Balance.WALL_SHARD_SPEED * randf_range(0.92, 1.08),
			life = Balance.WALL_SHARD_FAR / Balance.WALL_SHARD_SPEED, radius = 0.16, force = Balance.CHIP_MIGHT, school = Spells.School.ICE,
			damage = Balance.WALL_SHARD_DAMAGE, chill = Balance.WALL_SHARD_CHILL, push = 1.5, trace = Balance.CHIP_TRACE}, from)
		p.burst.connect(func(_at: Vector3, _n: Vector3, m: Fighter) -> void:
			if m and scored[0]: p.skill = ""
			elif m and who.against(m): scored[0] = true)
		IceGroundFx.shard(p)
	for m in Combat.fighters(self):
		var k := _blast(m)
		if m == who or not m.alive() or k <= 0.0: continue
		var h := Hit.make(Hit.Kind.ICE, k * Shatter.share(m), who, m.chest() - flat(m.global_position - global_position).normalized() * m.hit_radius())
		h.heavy = true
		h.chill = Balance.WALL_SHARD_CHILL
		h.push = (way if flat(m.global_position - global_position).dot(way) >= 0.0 else -way) * 6.0
		if who.against(m) and not scored[0]: scored[0] = true; h.skill = skill
		m.take_hit(h)
	end(End.CRACKED, who.global_position)

## Сколько достанется от самого взрыва: вплотную всё, у края меньше.
func _blast(m: Fighter) -> float:
	var near := nearest(m.global_position)
	var d := maxf(0.0, flat(m.global_position - near).length() - Balance.WALL_THICK * 0.5 - m.hit_radius())
	var far := Balance.WALL_BLAST_FAR * (Balance.SHATTER_DEEP if source.deep() else 1.0)
	return Balance.WALL_BLAST * lerpf(1.0, Balance.SHATTER_EDGE, d / far) if d <= far else 0.0
## Взрыв и пара осколков веера, если боец с той стороны, куда они полетят.
func crack_worth(m: Fighter) -> float:
	var to := flat(m.global_position - global_position)
	var away := to.dot(way) * flat(global_position - source.global_position).dot(way) > 0.0
	return _blast(m) + (Balance.WALL_SHARD_DAMAGE * (1.5 if absf(to.dot(along)) < half else 0.5) if away and to.length() < Balance.WALL_SHARD_FAR else 0.0)

## Больше её нет. Камнем перестаёт быть только со следующего шага: взрыв, который её снёс, она успевает удержать.
func end(how: End, from: Vector3) -> void:
	if over: return
	over = true
	for m: Fighter in _out: _body.remove_collision_exception_with(m)
	_out.clear()
	_shape.set_deferred("disabled", true)
	Place.now.free_way(self)
	ended.emit(how, from)
	gone(1.8)
