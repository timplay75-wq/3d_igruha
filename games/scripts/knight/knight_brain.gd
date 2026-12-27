class_name KnightBrain
extends Brain
## Голова рыцаря. Идёт к герою в обход камней и огня, выбирает удар, между ударами переводит дух.
## Чья сейчас очередь бить, говорит отряд (Squad).

enum Role { PRESS, FLANK, GUARD }     ## бьёт, заходит с боков, прикрывает мага
enum Mood { FIGHT, STAND, WALK }      ## на тренировке: дерётся, стоит, ходит вокруг и не бьёт

const DIRS := 16

var me: Knight
var squad: Squad
var foe: Fighter
var covers: Array[Vector3] = []       ## центры колонн, y = радиус
var view := Callable()                ## на сколько метров точка за краем экрана игрока
var mood := Mood.FIGHT
var errand := Vector3.INF             ## послан сюда: идёт и не бьёт

var role := Role.FLANK
var role_time := 0.0
var post := 0                         ## который по счёту в своей роли
var ward: Mage                        ## кого прикрывает
var slot := 0.0                       ## с какой стороны героя его место, пока заходит с боков
var ring := Squad.FAR                 ## и на каком расстоянии
var blows := 0                        ## сколько раз ударил за эту очередь
var turn_blows := 1

var _now := 0.0
var _dt := 0.0
var _wake := 0.0                      ## в начале боя трогаются не все разом
var _rest := 0.0                      ## переводит дух после удара
var _ready_at := 0.0                  ## дотянулся: бьёт не в тот же миг, а чуть погодя
var _next := Knight.Act.SWING         ## чем ударит, когда дотянется
var _combo := 0
var _lunge_in := 1.0                  ## когда снова сможет рвануть
var _open_until := 0.0                ## до этого мига герой открыт после рывка
var _stopped := 0                     ## сколько его замахов подряд сбили: дальше чаще бьёт тяжёлым
var _brave := false                   ## сейчас пойдёт прямо через огонь
var _brave_for := 0.0
var _side := 1.0
var _move := Vector3.ZERO
var _steer_in := 0.0
var _seen := {}                       ## снаряд -> [когда заметит, будет ли отходить]
var _hack: IceWall                    ## ледяная стена, которую он рубит: обойти её нельзя или дольше
var _aside := 0.0                     ## ещё столько секунд отходит вбок: ударил бы и героя, и своего рядом
var _aside_to := 1.0                  ## в какую сторону вокруг героя
var _rng := RandomNumberGenerator.new()

func take(who: Fighter) -> void:
	super(who)
	me = who as Knight
	_rng.randomize()
	me.blow_broken.connect(func(_a: Knight.Act) -> void: _stopped += 1; _after(0.25, 0.6))
	me.blow_landed.connect(func(m: Fighter, _a: Knight.Act) -> void: if me.against(m): _stopped = 0)
	me.act_started.connect(func(a: Knight.Act) -> void: if a == Knight.Act.STAGGER: _rest = maxf(_rest, _rng.randf_range(0.2, 0.5)))

func join(s: Squad) -> void:
	squad = s
	foe = s.foe
	role = Role.FLANK
	role_time = 0.0
	blows = 0
	_now = 0.0
	_wake = _rng.randf_range(0.05, 0.45)
	_rest = 0.0
	_ready_at = INF
	_lunge_in = _rng.randf_range(0.6, 2.0)
	_open_until = 0.0
	_stopped = 0
	_side = 1.0 if _rng.randf() < 0.5 else -1.0
	_move = Vector3.ZERO
	_hack = null
	_aside = 0.0
	_seen.clear()
	_pick_next()

func take_role(r: Role, n: int) -> void:
	post = n
	if r == role: return
	role = r
	role_time = 0.0
	blows = 0
	turn_blows = 1 if _rng.randf() < 0.7 else 2

func think(it: Intent, dt: float) -> void:
	if foe == null or squad == null: return
	_now += dt
	_dt = dt
	role_time += dt
	_rest = maxf(0.0, _rest - dt)
	_aside -= dt
	_lunge_in -= dt
	# герой только что отпрыгнул: сразу снова он не успеет, самое время рвануть второму
	var m := foe as Mage
	if m and m.act == Mage.Act.DASH: _open_until = _now + 0.45; _lunge_in = minf(_lunge_in, Balance.LUNGE_EVERY * 0.35 * me.lunge_rest)
	if is_instance_valid(_hack): it.aim = _hack.nearest(me.global_position)
	else: it.aim = _aim() if errand == Vector3.INF else me.chest() + (_move if _move.length() > 0.1 else me.facing()) * 3.0
	if not foe.alive() or _now < _wake or mood == Mood.STAND: return
	_brave_for -= dt
	if _brave_for <= 0.0:
		_brave_for = _rng.randf_range(2.0, 3.5)
		_brave = _rng.randf() < Balance.KNIGHT_THROUGH_FIRE
		if _rng.randf() < 0.3: _side = -_side
	_notice()
	_steer_in -= dt
	if _steer_in <= 0.0:
		_steer_in = _rng.randf_range(0.07, 0.13)
		_move = _steer()
	it.move = Vector2(_move.x, _move.z)
	if me.act == Knight.Act.NONE and mood == Mood.FIGHT and errand == Vector3.INF: _strike(it)

func _flat(v: Vector3) -> Vector3: return Vector3(v.x, 0, v.z)
func _off() -> Vector3: return _flat(foe.global_position - me.global_position)
## Сколько от рыцаря до края тела героя.
func _gap() -> float: return _off().length() - foe.hit_radius()

## На замахе целит туда, где герой окажется к удару, если не свернёт. Поэтому от удара спасает не бег, а рывок или смена пути после блеска.
func _aim() -> Vector3:
	var left := 0.1
	if me.winding():
		left = me.blow(me.act).windup - me.act_time + 0.05
		if me.act == Knight.Act.LUNGE: left += maxf(0.0, _off().length() - 0.8) / Balance.LUNGE_SPEED
	return foe.chest() + _flat(foe.velocity) * clampf(left, 0.0, 0.6) * 0.85

# ================================================================ удары
func _pick_next() -> void:
	var heavy := me.hard_share + 0.15 * mini(_stopped, 2)
	_next = me.hard_blow() if _rng.randf() < heavy else Knight.Act.SWING

func _strike(it: Intent) -> void:
	if is_instance_valid(_hack) and not _hack.over:
		if _rest <= 0.0 and _flat(_hack.nearest(me.global_position) - me.global_position).length() < 1.5 and rad_to_deg(me.facing().angle_to(_flat(_hack.nearest(me.global_position) - me.global_position))) < 25.0 and squad.may_strike(me, _next) and _clear(_next): _go(it, _next)
		return
	if role == Role.FLANK or _rest > 0.0 or role == Role.GUARD and _gap() > 2.4: return
	var a := _next
	var m := foe as Mage
	if m and m.act == Mage.Act.CHARGE: a = Knight.Act.SWING           # успеть сбить заряд
	elif foe.shielded() and me.hard_blow() == Knight.Act.CHOP: a = Knight.Act.CHOP   # мана-щит быстрым ударом не возьмёшь
	# от бегущего меч отстаёт, такого достанет только выпад
	var flees := _flat(foe.velocity).dot(_off().normalized()) > 2.0
	if me.reaches(foe, a, 0.25) and not (flees and _gap() > 1.05):
		if _ready_at == INF: _ready_at = _now + _rng.randf_range(0.02, 0.22)
		if _now < _ready_at or not squad.may_strike(me, a): return
		if _clear(a): _go(it, a)
		elif _aside <= 0.0: _step_aside()
	else:
		_ready_at = INF
		if _lunge_in <= 0.0 and role == Role.PRESS and _can_lunge(): _go(it, Knight.Act.LUNGE)

func _go(it: Intent, a: Knight.Act) -> void:
	it.swing = a == Knight.Act.SWING
	it.chop = a == Knight.Act.CHOP
	it.bash = a == Knight.Act.BASH
	it.lunge = a == Knight.Act.LUNGE
	squad.strikes(me, a)
	_ready_at = INF
	blows += 1
	if a == Knight.Act.LUNGE: _lunge_in = _rng.randf_range(Balance.LUNGE_EVERY, Balance.LUNGE_EVERY * 1.8) * me.lunge_rest
	# быстрые удары идут по два и по три подряд, после тяжёлого дух переводит дольше
	if a == Knight.Act.SWING and _combo < 2 and _rng.randf() < 0.5: _combo += 1; _pick_next(); return
	_combo = 0
	# после выпада он вплотную к герою и часто бьёт ещё раз
	if a == Knight.Act.LUNGE and _rng.randf() < 0.65: _next = Knight.Act.SWING; return
	_after(0.4, 0.9) if a != me.hard_blow() else _after(0.7, 1.2)

## Готов ударить прямо сейчас: такому отряд уступает очередь охотнее.
func ready_to_hit() -> bool: return _rest <= 0.0 and me.act == Knight.Act.NONE and (_lunge_in <= 0.2 and _gap() < Balance.LUNGE_FAR + 0.5 or _gap() < 1.8)

## Отдых считается с конца удара.
func _after(from: float, to: float) -> void:
	_rest = _rng.randf_range(from, to) + (me.blow(me.act).time - me.act_time if me.striking() else 0.0)
	_pick_next()

## Рвётся, когда герой далеко, на экране и на пути никого. От бегущего рвётся охотнее.
func _can_lunge() -> bool:
	# где герой будет, когда рыцарь долетит
	var gap := (_off() + _flat(foe.velocity) * 0.7).length() - foe.hit_radius()
	if gap < 2.2 or gap > Balance.LUNGE_FAR + 0.5 or view.is_valid() and float(view.call(me.global_position)) > 0.0: return false
	var way := _off().normalized()
	if rad_to_deg(me.facing().angle_to(way)) > 20.0: return false
	var m := foe as Mage
	var eager := 1.6
	if _flat(foe.velocity).dot(way) > 2.0: eager = 5.0
	if _now < _open_until: eager = 14.0
	if m and (m.act == Mage.Act.CHARGE or m.act == Mage.Act.DRILL) and m.act_time > 0.3: eager = 5.0
	if _rng.randf() > eager * _dt: return false
	if Combat.wall_between(me, me.chest(), foe.chest()): return false
	if not _brave and Combat.fire_on_way(me, me.global_position, foe.global_position) > 0.0: return false
	for q in Combat.fighters(me):
		if q == me or q == foe or not q.alive(): continue
		var near := Geometry3D.get_closest_point_to_segment(q.global_position, me.global_position, foe.global_position + _flat(foe.velocity) * 0.5 + way * 1.2)
		if near.distance_to(q.global_position) < 1.0: return false
	return squad.may_strike(me, Knight.Act.LUNGE)

## Нет ли своих там, где пройдёт меч.
func _clear(a: Knight.Act) -> bool:
	if not Balance.KNIGHT_HITS_OWN: return true
	return not Combat.fighters(me).any(func(q: Fighter) -> bool: return q != me and q.alive() and not me.against(q) and me.reaches(q, a, -0.15))

## Двое встали рядом, и меч каждого задел бы соседа: так они простояли бы весь бой. Расходятся вокруг героя в разные стороны.
func _step_aside() -> void:
	var off := -_off()
	var best := INF
	for q in Combat.fighters(me):
		if q == me or not q.alive() or me.against(q): continue
		var d := q.global_position.distance_to(me.global_position)
		if d < best: best = d; _aside_to = 1.0 if _flat(q.global_position - foe.global_position).signed_angle_to(off, Vector3.UP) >= 0.0 else -1.0
	_aside = 0.35

# ================================================================ куда идти
## Куда он хочет и на каком расстоянии от этого места остановится.
func _goal() -> Array:
	var off := -_off()
	var at := squad.ahead(clampf((off.length() - 1.2) / (Balance.SPEED * me.swift) * 0.7, 0.0, 1.3))
	var way := off.normalized() if off.length() > 0.05 else Vector3.BACK
	if role == Role.GUARD: return [Place.now.hold(squad.guard_post(ward, post)), 0.25]
	if role == Role.FLANK: return [Place.now.around(at, Vector3(sin(slot), 0, cos(slot)), ring), 0.5]
	if mood == Mood.WALK: return [Place.now.around(at, way.rotated(Vector3.UP, 0.5 * _side), 3.2), 0.4]
	if _rest > 0.25: return [Place.now.around(at, way.rotated(Vector3.UP, 0.45 * _side), 2.7), 0.3]
	if _aside > 0.0: return [Place.now.around(at, way.rotated(Vector3.UP, 0.7 * _aside_to), 0.7 + me.hit_radius() + foe.hit_radius()), 0.1]
	# двое подходят с разных сторон, а не плечом к плечу
	if off.length() > 2.2:
		for q in squad.members:
			if q == me or not q.alive() or Squad.head(q).role != Role.PRESS: continue
			var his := _flat(q.global_position - foe.global_position)
			var apart := rad_to_deg(his.signed_angle_to(off, Vector3.UP))
			if his.length() < off.length() + 1.0 and absf(apart) < 70.0:
				return [Place.now.hold(at + way.rotated(Vector3.UP, deg_to_rad(70.0 - absf(apart)) * (1.0 if apart >= 0.0 else -1.0)) * 1.9), 0.3]
	return [at, 0.75 + me.hit_radius() + foe.hit_radius()]

## Ледяную стену обходит с ближнего края. Если обойти нельзя или разбить быстрее, рубит.
func _past_ice(at: Vector3, goal: Vector3) -> Vector3:
	_hack = null
	var way := IceWall.route(me, at, goal)
	var longer := float(way[1]) - at.distance_to(goal)
	if longer < 0.1: return way[0]
	var w := IceWall.in_way(me, goal)
	if w == null and way[1] == INF: w = IceWall.by(at)                  # за углом: её отсюда не видно
	if w == null or longer / (Balance.SPEED * me.swift) < w.hp / Balance.KNIGHT_HACKS: return way[0]
	_hack = w
	return _flat(w.nearest(at))

func _steer() -> Vector3:
	var at := _flat(me.global_position)
	var g := _goal() if errand == Vector3.INF else [errand, 0.2]
	var past := _past_ice(at, g[0])
	var next := Place.now.toward(at, past, me.hit_radius(), _side)
	# стену, которую рубит, видно прямо: к ней вплотную, по карте там уже не пройти
	if is_instance_valid(_hack) and IceWall.in_way(me, past) == _hack: next = past
	var way := next - at
	var there: bool = past == g[0] and next == past and _flat(g[0]).distance_to(at) <= g[1] or is_instance_valid(_hack) and next == past and way.length() < 1.0
	var want := Vector3.ZERO if there else way.normalized()
	var speed := Balance.SPEED * me.swift * maxf(me.move_mult(), 0.3)
	var best := -1e9
	var out := Vector3.ZERO
	for i in DIRS + 1:
		var dir := Vector3.ZERO
		if i < DIRS:
			var a := TAU * i / DIRS
			dir = Vector3(sin(a), 0, cos(a))
		var s := dir.dot(want) * 1.7 + dir.dot(_move) * 0.3 + _rng.randf() * 0.1
		if there and i < DIRS: s -= 0.7
		var p := at + dir * speed * 0.45
		if i < DIRS:
			var free := Place.now.room(me, dir, 1.3)
			if free < 1.3: s -= (1.3 - free) * 2.2
		s -= Place.now.over(p, 0.6) * 2.0
		for q in Combat.fighters(me):
			if q == me or not q.alive() or me.against(q): continue
			var near := _flat(q.global_position).distance_to(p)
			if near < 1.3: s -= (1.3 - near) * 2.0
			# и не лезть под чужой меч
			var k := q as Knight
			if k and (k.winding() or k._darting()) and _under(k, p): s -= 2.2
		s -= _danger(dir * speed)
		if s > best: best = s; out = dir
	return out

func _under(k: Knight, p: Vector3) -> bool:
	if k.act == Knight.Act.SHOT:
		var bow := _flat(k.global_position)
		return Geometry3D.get_closest_point_to_segment(p, bow, bow + k.facing() * Balance.ARROW_RANGE).distance_to(p) < 0.9
	if k.act == Knight.Act.LUNGE:
		var from := _flat(k.global_position)
		return Geometry3D.get_closest_point_to_segment(p, from, from + k.facing() * (Balance.LUNGE_FAR + 1.0)).distance_to(p) < 1.2
	var b := k.blow(k.act)
	var to := p - _flat(k.global_position)
	return to.length() < b.reach + 0.6 and rad_to_deg(k.facing().angle_to(to)) < b.angle + 12.0

func _danger(vel: Vector3) -> float:
	var at := me.global_position
	var fear := 0.12 if _brave else 0.75
	var sum := 0.0
	for n in get_tree().get_nodes_in_group("pillars"):
		var z := n as FirePillar
		# метку под ногами он тоже замечает не сразу
		if z.fired or z.time_to_burst() < Balance.PILLAR_DELAY - 0.3: sum += Danger.fire(z, at, vel, 1.0) * (fear if z.fired else 0.8)
	for v in Combat.vortexes(me): sum += Danger.vortex(v, at, vel, fear)
	for q in Combat.fields(me): if q.age > 0.3: sum += q.danger(at, vel, me.hit_radius()) * fear      # новое под ногами тоже замечает не сразу
	for n in get_tree().get_nodes_in_group("rifts"): sum += Danger.rift(n as Rift, Balance.RIFT_THICK + me.hit_radius() + 0.3, at, vel) * 0.7
	for id: int in _seen:
		var s: Array = _seen[id]
		if _now < s[0] or not s[1]: continue
		var p := instance_from_id(id) as Projectile
		if p and not p.dead and not (p.kind == Projectile.Kind.BOLT and me.holds(p.global_position)): sum += Danger.projectile(p, me.hit_radius(), at, vel, 0.4)
	# из струи огнемёта выходит вбок и подбирается сбоку
	var m := foe as Mage
	if m and m.act == Mage.Act.FLAME and not me.holds(m.global_position) and _off().length() < m.flame_range() + 1.0:
		var off := _flat(at + vel * 0.4 - m.global_position)
		var ang := rad_to_deg(m.facing().angle_to(off))
		if ang < 30.0: sum += (1.0 - ang / 30.0) * 2.0 * (0.3 if _brave else 1.0)
	return sum + Place.now.danger(at, vel)

## Снаряд рыцарь замечает не сразу, и отходит не от каждого.
func _notice() -> void:
	for id: int in _seen.keys(): if not is_instance_id_valid(id): _seen.erase(id)
	for n in get_tree().get_nodes_in_group("projectiles"):
		var p := n as Projectile
		var id := p.get_instance_id()
		if not _seen.has(id): _seen[id] = [_now + _rng.randf_range(0.14, 0.30), _rng.randf() < (Balance.KNIGHT_DODGES if p.kind == Projectile.Kind.BOLT or p.kind == Projectile.Kind.BLADE else 0.85)]
