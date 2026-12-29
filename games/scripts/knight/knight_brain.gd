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
var called := Vector3.INF             ## шаман зовёт сюда, в свой круг: бросает всё и бежит (Squad.call_of)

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
var _cast_at := INF                   ## когда разглядит нынешний замах героя. INF: замаха нет или проморгал
var _cast := Mage.Act.NONE
var _cast_time := 0.0
var _own_casts := {}                  ## свой маг -> [что колдует, сколько уже, когда рыцарь это поймёт, куда ударит (FieldSense.casts), до каких пор об этом помнить]
var _waited := 0.0                    ## сколько уже стоит перед льдом, который не обойти
var _round := 0.0                     ## какой стороной обходит огонь или лёд
var _round_till := 0.0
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
	_waited = 0.0
	_round_till = 0.0
	_aside = 0.0
	_seen.clear()
	_cast_at = INF
	_cast = Mage.Act.NONE
	_own_casts.clear()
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
	var pace := Balance.RAGE_PACE if me.raging() else 1.0          # в ярости и дух переводит быстрее
	_rest = maxf(0.0, _rest - dt * pace)
	_aside -= dt
	_lunge_in -= dt * pace
	called = squad.call_of(me) if mood == Mood.FIGHT and errand == Vector3.INF else Vector3.INF
	var runs := errand != Vector3.INF or called != Vector3.INF and _flat(called - me.global_position).length() > 0.6
	# герой только что отпрыгнул: сразу снова он не успеет, самое время рвануть второму
	var m := foe as Mage
	if m and m.act == Mage.Act.DASH: _open_until = _now + 0.45; _lunge_in = minf(_lunge_in, Balance.LUNGE_EVERY * 0.35 * me.lunge_rest)
	if is_instance_valid(_hack): it.aim = _hack.nearest(me.global_position)
	else: it.aim = _aim() if not runs else me.chest() + (_move if _move.length() > 0.1 else me.facing()) * 3.0
	if not foe.alive() or _now < _wake or mood == Mood.STAND: return
	_brave_for -= dt
	if _brave_for <= 0.0:
		_brave_for = _rng.randf_range(2.0, 3.5)
		_brave = _rng.randf() < Balance.KNIGHT_THROUGH_FIRE * clampf(1.6 - 2.0 * me.wits, 0.0, 1.0)      # сильные напролом не ходят
		if _rng.randf() < 0.3: _side = -_side
	_notice()
	_steer_in -= dt
	if _steer_in <= 0.0:
		_steer_in = _rng.randf_range(0.07, 0.13)
		_move = _steer()
	it.move = Vector2(_move.x, _move.z)
	if mood == Mood.FIGHT and _hop(it): return
	if me.act == Knight.Act.NONE and mood == Mood.FIGHT and not runs: _strike(it)

func _flat(v: Vector3) -> Vector3: return Vector3(v.x, 0, v.z)
func _off() -> Vector3: return _flat(foe.global_position - me.global_position)
## Сколько от рыцаря до края тела героя.
func _gap() -> float: return _off().length() - foe.hit_radius()

## На замахе целит туда, где герой окажется к удару, если не свернёт. Поэтому от удара спасает не бег, а рывок или смена пути после блеска.
func _aim() -> Vector3:
	var left := 0.1
	if me.winding():
		left = me.blow(me.act).windup - me.act_time + 0.05
		if me.act == Knight.Act.LUNGE: left += maxf(0.0, _off().length() - 0.8) / float(me.blow(Knight.Act.LUNGE).speed)
	return foe.chest() + _flat(foe.velocity) * clampf(left, 0.0, 0.6) * 0.85

# ================================================================ удары
func _pick_next() -> void:
	var heavy := me.hard_share + 0.15 * mini(_stopped, 2)
	_next = me.hard_blow() if _rng.randf() < heavy else Knight.Act.SWING

## Чем быстрее всего сбить герою каст.
func _quick() -> Knight.Act: return Knight.Act.SWING

func _strike(it: Intent) -> void:
	if _friendly(_flat(me.global_position), Vector3.ZERO) > 1.2: return      # сейчас сюда ударит свой маг: не до меча
	if is_instance_valid(_hack) and not _hack.over:
		if _rest <= 0.0 and _flat(_hack.nearest(me.global_position) - me.global_position).length() < 1.5 and rad_to_deg(me.facing().angle_to(_flat(_hack.nearest(me.global_position) - me.global_position))) < 25.0 and squad.may_strike(me, _next) and _clear(_next): _go(it, _next)
		return
	var punish := squad.opening()
	if role == Role.FLANK and not punish or _rest > 0.0 or role == Role.GUARD and _gap() > 2.4: return
	var a := _next
	var m := foe as Mage
	if m and m.act == Mage.Act.CHARGE: a = _quick()                      # успеть сбить заряд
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
		if _lunge_in <= 0.0 and (role == Role.PRESS or role == Role.FLANK and punish) and _can_lunge(): _go(it, Knight.Act.LUNGE)

func _go(it: Intent, a: Knight.Act) -> void:
	it.swing = a == Knight.Act.SWING
	it.chop = a == Knight.Act.CHOP
	it.bash = a == Knight.Act.BASH
	it.lunge = a == Knight.Act.LUNGE
	it.flurry = a == Knight.Act.FLURRY
	it.spin = a == Knight.Act.SPIN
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
func ready_to_hit() -> bool: return _rest <= 0.0 and me.act == Knight.Act.NONE and (_lunge_in <= 0.2 and _gap() < _dash_far() + 0.5 or _gap() < 1.8)

## Отдых считается с конца удара.
func _after(from: float, to: float) -> void:
	_rest = _rng.randf_range(from, to) + (me.blow(me.act).time - me.act_time if me.striking() else 0.0)
	_pick_next()

## Рвётся, когда герой далеко, на экране и на пути никого. От бегущего рвётся охотнее.
func _can_lunge() -> bool:
	# где герой будет, когда рыцарь долетит
	var gap := (_off() + _flat(foe.velocity) * 0.7).length() - foe.hit_radius()
	if gap < 2.2 or gap > _dash_far() + 0.5 or view.is_valid() and float(view.call(me.global_position)) > 0.0: return false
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
	# влетит ли туда же, куда бьёт свой маг, или прямо в огонь, на лёд, в вихрь
	var lands := _flat(foe.global_position) - way * 1.0
	if me.wits > 0.3 and (_friendly(lands, Vector3.ZERO) > 0.0 or not _brave and FieldSense.bad(me, lands, 0.2)): return false
	return squad.may_strike(me, Knight.Act.LUNGE)

func _dash_far() -> float: return me.blow(Knight.Act.LUNGE).far

## Нет ли своих там, где пройдёт меч.
func _clear(a: Knight.Act) -> bool:
	if not Balance.KNIGHT_HITS_OWN: return true
	return not Combat.fighters(me).any(func(q: Fighter) -> bool: return q != me and q.alive() and not me.against(q) and me.reaches(q, a, lerpf(0.0, -0.35, me.wits)))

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

## Горящее и ледяное обходит. Обойти нельзя: ждёт, пока догорит, а по льду, постояв, всё же идёт.
func _past_zones(at: Vector3, way: Vector3, far: float) -> Vector3:
	var dir := FieldSense.detour(me, way, far, _round if _now < _round_till else 0.0)
	if dir != Vector3.ZERO and dir.dot(way) < 0.99: _round = signf(way.signed_angle_to(dir, Vector3.UP)); _round_till = _now + 1.2
	if dir != Vector3.ZERO: _waited = maxf(0.0, _waited - 0.05); return dir
	_waited += 0.1
	return way if _waited > lerpf(0.4, 2.0, me.wits) and FieldSense.clear(me, at, way, minf(far, 3.0), me.hit_radius() * 0.7, true) else Vector3.ZERO

func _steer() -> Vector3:
	var at := _flat(me.global_position)
	var g := [errand, 0.2] if errand != Vector3.INF else [called, 0.4] if called != Vector3.INF else _goal()
	var past := _past_ice(at, g[0])
	var next := Place.now.toward(at, past, me.hit_radius(), _side)
	# стену, которую рубит, видно прямо: к ней вплотную, по карте там уже не пройти
	if is_instance_valid(_hack) and IceWall.in_way(me, past) == _hack: next = past
	var way := next - at
	var there: bool = past == g[0] and next == past and _flat(g[0]).distance_to(at) <= g[1] or is_instance_valid(_hack) and next == past and way.length() < 1.0
	# сюда сейчас ударит свой маг: бросает всё и уходит из круга
	var leave := _friendly(at, Vector3.ZERO) > 0.4 and errand == Vector3.INF
	var want := Vector3.ZERO if there or leave else way.normalized()
	if want != Vector3.ZERO and not _brave and not is_instance_valid(_hack): want = _past_zones(at, want, way.length())
	var speed := Balance.SPEED * me.swift * maxf(me.move_mult(), 0.3)
	var best := -1e9
	var out := Vector3.ZERO
	for i in DIRS + 1:
		var dir := Vector3.ZERO
		if i < DIRS:
			var a := TAU * i / DIRS
			dir = Vector3(sin(a), 0, cos(a))
		var s := dir.dot(want) * 1.7 + dir.dot(_move) * 0.3 + _rng.randf() * 0.1
		if there and not leave and i < DIRS: s -= 0.7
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
			if k and k.striking() and (k.winding() or k._darting() or k.sweeping()) and _under(k, p): s -= 2.2
		for m in squad.mages:
			# возле своего огненного мага взрывается чаще всего
			if role == Role.GUARD or not m.alive() or not FieldSense.fiery(m): continue
			var near := _flat(m.global_position).distance_to(p)
			if near < 2.0 + 2.5 * me.wits: s -= (2.0 + 2.5 * me.wits - near) * 0.5
		s -= _danger(dir * speed)
		if s > best: best = s; out = dir
	return out

func _under(k: Knight, p: Vector3) -> bool:
	if k.aiming():
		var bow := _flat(k.global_position)
		return Geometry3D.get_closest_point_to_segment(p, bow, bow + k.facing() * Balance.ARROW_RANGE).distance_to(p) < 0.9
	if k.act == Knight.Act.LUNGE:
		var from := _flat(k.global_position)
		return Geometry3D.get_closest_point_to_segment(p, from, from + k.facing() * (float(k._blow.far) + 1.0)).distance_to(p) < 1.2
	var b := k.blow(k.act)
	var to := p - _flat(k.global_position)
	return to.length() < b.reach + 0.6 and rad_to_deg(k.facing().angle_to(to)) < b.angle + 12.0

## at: откуда идти, если не от себя: так он примеряет, где окажется после прыжка.
func _danger(vel: Vector3, at := me.global_position) -> float:
	var care := lerpf(0.65, 0.95, me.wits)
	var fear := 0.12 if _brave else care
	var sum := 0.0
	for n in get_tree().get_nodes_in_group("pillars"):
		var z := n as FirePillar
		# метку под ногами он тоже замечает не сразу
		if z.fired or z.time_to_burst() < Balance.PILLAR_DELAY - 0.3: sum += Danger.fire(z, at, vel, 1.0) * (fear if z.fired else 0.8)      # через огонь иногда проскакивает, а на лёд и в вихрь сам не лезет
	for v in Combat.vortexes(me): sum += Danger.vortex(v, at, vel, care) * 1.4
	for q in Combat.fields(me): if q.age > 0.3: sum += q.danger(at, vel, me.hit_radius()) * (fear if q.hot() else care)      # новое под ногами тоже замечает не сразу
	for n in get_tree().get_nodes_in_group("rifts"): sum += Danger.rift(n as Rift, Balance.RIFT_THICK + me.hit_radius() + 0.3, at, vel) * 0.7
	for id: int in _seen:
		var s: Array = _seen[id]
		if _now < s[0] or not s[1]: continue
		var p := instance_from_id(id) as Projectile
		if p and not p.dead and not (p.kind == Projectile.Kind.BOLT and me.holds(p.global_position)): sum += Danger.projectile(p, me.hit_radius(), at, vel, 0.4, true)
	if _now >= _cast_at and not me.holds(foe.global_position): sum += Danger.cast(foe as Mage, me.hit_radius(), at, vel) * (0.35 if role == Role.PRESS and _rest <= 0.0 and _gap() < 2.5 else 1.0)   # вплотную выгоднее бить, чем уходить
	# из струи огнемёта выходит вбок и подбирается сбоку
	var m := foe as Mage
	if m and m.act == Mage.Act.FLAME and not me.holds(m.global_position) and _off().length() < m.flame_range() + 1.0:
		var off := _flat(at + vel * 0.4 - m.global_position)
		var ang := rad_to_deg(m.facing().angle_to(off))
		if ang < 30.0: sum += (1.0 - ang / 30.0) * 2.0 * (0.3 if _brave else 1.0)
	return sum + _friendly(at, vel) * 1.6 + _aimed(at, vel) + Place.now.danger(at, vel)

## Куда сейчас ударит свой маг. Это видно по замаху, но поймёт рыцарь не сразу и не всякий раз.
func _friendly(at: Vector3, vel: Vector3) -> float:
	var sum := 0.0
	for m in squad.mages:
		var s: Array = _own_casts.get(m, [])
		if not m.alive() or s.is_empty() or _now < s[2] or _now > s[4]: continue
		sum = maxf(sum, FieldSense.worry(s[3], me.hit_radius(), at, vel))
	return sum

## Куда целит герой: шар накроет всех вокруг, метеор ляжет под прицел. Простой рыцарь видит только метку на земле, а сильный и куда он смотрит.
func _aimed(at: Vector3, vel: Vector3) -> float:
	var m := foe as Mage
	if m == null or me.wits < 0.6 or _now < _cast_at or not (m.act == Mage.Act.CHARGE or m.act == Mage.Act.SPELL or m.act == Mage.Act.PILLAR): return 0.0
	return FieldSense.worry(FieldSense.casts(m, me.global_position, true), me.hit_radius(), at, vel) * me.wits * (0.3 if role == Role.PRESS and _gap() < 2.5 and m.act == Mage.Act.CHARGE else 0.8)

## Снаряд рыцарь замечает не сразу, и отходит не от каждого. Замах тоже, но если разглядел его, то готов и к тому, что вылетит.
func _notice() -> void:
	_watch()
	for id: int in _seen.keys(): if not is_instance_id_valid(id): _seen.erase(id)
	for n in get_tree().get_nodes_in_group("projectiles"):
		var p := n as Projectile
		var id := p.get_instance_id()
		if not _seen.has(id) and p.source == foe and p.kind != Projectile.Kind.BOLT and _now >= _cast_at: _seen[id] = [_now, true]
		elif not _seen.has(id): _seen[id] = [_now + _rng.randf_range(0.14, 0.30) * _slow(), _rng.randf() < _slow_miss(Balance.KNIGHT_DODGES if p.kind == Projectile.Kind.BOLT or p.kind == Projectile.Kind.BLADE else 0.85)]

## Герой начал новый каст: разглядит не сразу, а иногда проморгает.
func _watch() -> void:
	for w in squad.mages:
		var s: Array = _own_casts.get_or_add(w, [Mage.Act.NONE, 0.0, INF, [], -1.0])
		if w.act != Mage.Act.NONE and (w.act != s[0] or w.act_time < s[1]):
			s[2] = _now + _rng.randf_range(0.05, 0.25) * _slow() if _rng.randf() < lerpf(0.55, 1.0, me.wits) else INF
		s[0] = w.act
		s[1] = w.act_time
		if w.act == Mage.Act.NONE: continue
		# бросил, и оно ещё летит: место помнит, пока не долетело
		s[3] = FieldSense.casts(w, foe.global_position, me.wits > 0.6)
		s[4] = _now + 0.15 + (_flat(foe.global_position - w.global_position).length() / Balance.FIREBALL_SPEED_MAX if w.act == Mage.Act.CHARGE else 0.0)
	var m := foe as Mage
	if m == null or not Balance.KNIGHT_READS: return
	if m.act != Mage.Act.NONE and (m.act != _cast or m.act_time < _cast_time):
		_cast_at = INF if _rng.randf() < Balance.KNIGHT_MISSES * _slow() else _now + _rng.randf_range(0.10, 0.22) * _slow()
	# бросок уже сделан, но пока он летит, помнит, что видел его
	if m.act != Mage.Act.NONE: _cast = m.act
	_cast_time = m.act_time

## Простой рыцарь 1, сильный видит вдвое быстрее и вдвое реже зевает.
func _slow() -> float: return clampf(1.45 - me.wits, 0.4, 1.4)
func _slow_miss(chance: float) -> float: return 1.0 - (1.0 - chance) * _slow()

# ================================================================ отскочить
## Сейчас ударит сильное, шагом не уйти, а прыжком можно. Слабый мана-снаряд прыжка не стоит.
func _hop(it: Intent) -> bool:
	if not me.can_hop() or not _strikes_now(): return false
	var at := _flat(me.global_position)
	var stay := _danger(_move * Balance.SPEED * me.swift)
	if stay < 0.8: return false
	var best := stay * 0.6
	var out := Vector3.ZERO
	for i in DIRS:
		var dir := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / DIRS)
		var to := at + dir * me.hop_far
		if Place.now.room(me, dir, me.hop_far + 0.4) < me.hop_far + 0.2 or Place.now.over(to, 0.4) > 0.0: continue
		var s := _danger(Vector3.ZERO, to) + (0.3 if _off().dot(dir) > 0.0 and me is Archer else 0.0)
		for q in Combat.fighters(me): if q != me and q.alive() and _flat(q.global_position).distance_to(to) < 0.9: s += 1.0
		if s < best: best = s; out = dir
	if out == Vector3.ZERO: return false
	it.move = Vector2(out.x, out.z)
	it.hop = true
	return true

## Прыгает и от слабого мана-снаряда.
func _nimble() -> bool: return false

## Есть ли замеченный сильный удар, который дойдёт вот-вот: раньше прыгать рано, герой успеет перецелиться.
func _strikes_now() -> bool:
	var at := me.global_position
	var m := foe as Mage
	if m and _now >= _cast_at:
		var z := m.zone()
		if not z.is_empty() and (z.left < 0.12 and z.left >= 0.0 or m.act == Mage.Act.DRILL and m.charge > 0.8) and m.act != Mage.Act.CHARGE and Danger.cast(m, me.hit_radius(), at, Vector3.ZERO) > 0.0: return true
	for id: int in _seen:
		var s: Array = _seen[id]
		if _now < s[0] or not s[1]: continue
		var p := instance_from_id(id) as Projectile
		if p == null or p.dead or p.source == me or p.kind == Projectile.Kind.BOLT and not _nimble() or p.kind == Projectile.Kind.FIREBALL and p.charge < 0.35: continue
		if _flat(p.global_position - at).length() / p.vel.length() < 0.32 and Danger.projectile(p, me.hit_radius(), at, Vector3.ZERO, 0.0, true) > 0.0: return true
	for n in get_tree().get_nodes_in_group("pillars"):
		var z := n as FirePillar
		if not z.fired and z.time_to_burst() < 0.3 and _flat(z.global_position - at).length() < z.radius + me.hit_radius(): return true
	return Combat.fields(me).any(func(q: Field) -> bool: return q.age > 0.25 and q.strikes_in() < 0.3 and q.danger(at, Vector3.ZERO, me.hit_radius()) > 0.0)
