class_name Squad
extends Node
## Отряд рыцарей: кому сейчас бить, кто заходит с боков, кто прикрывает мага. Как идти и когда бить, решает KnightBrain.
## Сообща (Balance.KNIGHT_TEAM): ждущие и лучники обступают героя со всех сторон поровну, чтобы одно заклинание не накрыло многих,
## и стоят дальше, чем достают его удары по площади. Эти удары отряд узнаёт, когда герой применил их в этом бою.

const GAP := 0.32                     ## удары разных рыцарей не приходят чаще: на каждый можно успеть ответить
const TURN := 4.0                     ## дольше этого ждать удара от того, чья очередь, остальные не станут
const SIDES := [80.0, -80.0, 125.0, -125.0, 180.0]   ## места обходящих вокруг героя, градусы от тех, кто бьёт
const AHEAD := [0.0, 50.0, -50.0, 100.0, -100.0]     ## а от бегущего героя встают на пути, градусы от его бега
const FAR := 4.0                      ## и на каком расстоянии
const SECOND := [60.0, -60.0, 102.0, -102.0, 152.0, -152.0]   ## кому не хватило места, встаёт вторым рядом между ними
const ROW := 1.8                      ## ряд от ряда
const RING := Vector2(4.8, 9.2)       ## сообща ждут не ближе и не дальше этого
const NEAR := 2.4                     ## теснее этого рядом не стоят
const RAYS := 36                      ## в стольких направлениях от героя ищут свободное место

var foe: Fighter
var mages: Array[Mage] = []           ## маги на той же стороне
var members: Array[Knight] = []
var clock := 0.0
var tally := {}                       ## чем и сколько раз били героя: для итогов боя

var _lands := {}                      ## рыцарь -> когда придёт его удар
var _in := 0.0
var _run := Vector3.ZERO              ## куда герой бежит, без мелких шажков
var _tricks := {}                     ## удары героя по площади, которые отряд уже видел: [докуда достаёт, сколько стоит]
var _spread_in := 0.0

func gather(who: Array[Knight], target: Fighter, casters: Array[Mage]) -> void:
	members = who
	foe = target
	mages = casters
	_lands.clear()
	clock = 0.0
	_in = 0.0
	_run = Vector3.ZERO
	_tricks.clear()
	_spread_in = 0.0
	for k in members: head(k).join(self)

## Где рыцарь стоит в начале боя: дугой перед героем, чтобы один фаербол не накрыл всех. Большой отряд встаёт рядами по пять.
static func start_at(i: int, n: int, hero: Vector3, far: float) -> Vector3:
	var row := i / 5
	var a := deg_to_rad((i % 5 - (mini(n - row * 5, 5) - 1) * 0.5) * 25.0)
	return hero + Vector3(sin(a), 0, -cos(a)) * (far + row * ROW)

static func head(k: Knight) -> KnightBrain: return k.brain as KnightBrain
func living() -> Array[Knight]: return members.filter(func(k: Knight) -> bool: return k.alive())

func _physics_process(dt: float) -> void:
	clock += dt
	_in -= dt
	_spread_in -= dt
	if foe == null: return
	_study()
	_run = _run.lerp(Vector3(foe.velocity.x, 0, foe.velocity.z), minf(1.0, dt * 4.0))
	if _in > 0.0: return
	_in = 0.15
	_share()

## Где герой окажется через t секунд.
func ahead(t: float) -> Vector3: return Place.now.ahead(Place.flat(foe.global_position), _run, t)

func _share() -> void:
	if Balance.KNIGHT_TEAM and _spread_in <= 0.0: _spread_in = 0.3; _spread.call_deferred()
	# лучники держатся сами по себе, очередь на удар мечом не для них
	var rest := living().filter(func(k: Knight) -> bool: return not k is Archer)
	if rest.is_empty(): return
	# магов прикрывают, но не всем отрядом: иначе давить некому. Осторожным охрана в первую очередь
	for m: Mage in mages.filter(_careful) + mages.filter(func(q: Mage) -> bool: return not _careful(q)):
		for i in _guards(m):
			if rest.size() < 2: break
			var post := guard_post(m, i)
			rest.sort_custom(func(a: Knight, b: Knight) -> bool: return _cost(a, post, m) < _cost(b, post, m))
			var k: Knight = rest.pop_front()
			head(k).ward = m
			head(k).take_role(KnightBrain.Role.GUARD, i)
	# бьют двое: кто уже ударил или слишком долго не может, уступает место тому, кто дольше ждал
	var most := mini(at_once(), rest.size())
	var waiting := rest.size() > most
	rest.sort_custom(func(a: Knight, b: Knight) -> bool: return _eager(a, waiting) > _eager(b, waiting))
	for i in most: head(rest.pop_front()).take_role(KnightBrain.Role.PRESS, i)
	if rest.is_empty(): return
	if Balance.KNIGHT_TEAM:
		for k in rest: head(k).take_role(KnightBrain.Role.FLANK, 0)
		return
	var front := 0.0
	var sum := Vector3.ZERO
	for k in living(): if not k is Archer and head(k).role == KnightBrain.Role.PRESS: sum += _off(k).normalized()
	if sum.length() > 0.1: front = atan2(sum.x, sum.z)
	var runs := _run.length() > Balance.SPEED * 0.55
	if runs: front = atan2(_run.x, _run.z)
	var free := _places(rest.size(), AHEAD if runs else SIDES)
	for k in rest:
		var off := _off(k)
		var at := rad_to_deg(wrapf(atan2(off.x, off.z) - front, -PI, PI))
		free.sort_custom(func(a: Vector2, b: Vector2) -> bool: return absf(wrapf(a.x - at, -180.0, 180.0)) + a.y * 60.0 < absf(wrapf(b.x - at, -180.0, 180.0)) + b.y * 60.0)
		var place: Vector2 = free.pop_front()
		head(k).slot = front + deg_to_rad(place.x)
		head(k).ring = FAR + place.y * ROW
		head(k).take_role(KnightBrain.Role.FLANK, 0)

# ------------------------------------------------------------ сообща
## Запоминает, чем герой бьёт по площади.
func _study() -> void:
	var m := foe as Mage
	if m == null: return
	if m.act == Mage.Act.FLAME: _tricks[Mage.Act.FLAME] = [m.flame_range(), Balance.FLAME_START * 2.0]; return
	# что бьёт вокруг него самого, запоминают, увидев один раз
	if m.casting and FieldSense.AROUND.has(m.casting.id): _tricks[m.casting.id] = [float(FieldSense.AROUND[m.casting.id]), m.casting.cost()]; return
	if m.chilling(): _tricks["chill"] = [Balance.CHILL_RADIUS, 0.0]
	else: _tricks.erase("chill")
	if m.act == Mage.Act.VORTEX: _tricks[Mage.Act.VORTEX] = [Balance.VORTEX_RADIUS + 3.6, Balance.VORTEX_COST]; return
	var z := m.zone()
	if z.is_empty() or not z.has("angle") and z.wide < 1.0: return
	_tricks[m.casting.id if m.casting else m.act] = [z.far, z.cost]

## Докуда герой достанет ударом по площади прямо сейчас, пока ему хватает маны. Мана кончилась: можно подойти.
func reach() -> float:
	var far := 0.0
	for t: Array in _tricks.values(): if (foe as Mage).mana + Balance.MANA_REGEN * 0.6 >= t[1]: far = maxf(far, t[0])
	return far

## Чем больше отряд, тем дальше стоят ждущие. Маленькому далеко отходить нельзя: пока двое меняются, герой успевает отдышаться.
func ring() -> float: return clampf(reach() + 0.9, RING.x, lerpf(RING.x, RING.y, clampf((living().size() - 4) / 4.0, 0.0, 1.0)))

## Герой пьёт зелье, копит сильный удар, скован, заморожен или оглушён, хоть бы и своим магом: сейчас его можно наказать, и ждущие своей очереди больше не ждут.
func opening() -> bool:
	var m := foe as Mage
	return Balance.KNIGHT_TEAM and m != null and (m.act == Mage.Act.DRINK or m.act == Mage.Act.STAGGER and m.act_time < 0.2 or m.frozen() or m.bound_left > 0.3 or (m.act == Mage.Act.CHARGE or m.act == Mage.Act.DRILL) and m.charge > 0.25)

## Раздаёт ждущим и лучникам направления вокруг героя поровну. Порядок по кругу не меняется, поэтому никто никому не перебегает дорогу.
func _spread() -> void:
	if foe == null: return
	var who := living().filter(func(k: Knight) -> bool: return k is Archer or head(k).role == KnightBrain.Role.FLANK)
	if who.is_empty(): return
	var open := _open(who.size())
	if open.is_empty(): return
	var turn := func(k: Knight) -> float: var v := _off(k); return atan2(v.x, v.z)
	who.sort_custom(func(a: Knight, b: Knight) -> bool: return turn.call(a) < turn.call(b))
	var now := who.map(turn)
	var n := who.size()
	var best := INF
	var places: Array[float] = []
	for s in n * 3:                                                   # на сколько мест повернуть весь круг, с шагом в треть места
		var sum := 0.0
		var out: Array[float] = []
		for i in n:
			var a: float = open[int(fposmod(i + s / 3.0, n) / n * open.size())]
			sum += absf(wrapf(a - now[i], -PI, PI))
			out.append(a)
		if sum < best: best = sum; places = out
	# герой прижался к стене, и места вокруг мало: встают в два ряда через одного
	var tight := open.size() * TAU / RAYS * ring() / n < NEAR
	for i in n:
		head(who[i]).slot = places[i]
		head(who[i]).ring = ring() + (ROW * 1.2 if tight and i % 2 else 0.0)

## Направления от героя, где есть куда встать и откуда его видно, по кругу. Где уже бьют свои, место оставляем им, если хватает остальных.
func _open(need: int) -> Array[float]:
	var at := Place.flat(foe.global_position)
	var far := ring() * 0.8
	var all: Array[float] = []
	var free: Array[float] = []
	var busy := living().filter(func(k: Knight) -> bool: return not k is Archer and head(k).role == KnightBrain.Role.PRESS)
	for i in RAYS:
		var a := -PI + TAU * i / RAYS
		var dir := Vector3(sin(a), 0, cos(a))
		if Place.now.over(at + dir * far, 0.7) > 0.0 or Combat.free_distance(foe, foe.chest(), dir, far) < far: continue
		if FieldSense.bad(foe, at + dir * ring(), 0.4): continue          # там горит или лёд
		all.append(a)
		if not busy.any(func(k: Knight) -> bool: return _off(k).angle_to(dir) < 0.3): free.append(a)
	return free if free.size() >= need * 2 else all

## Места для n обходящих: угол в градусах и ряд.
static func _places(n: int, first: Array) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for a: float in first: out.append(Vector2(a, 0))
	var row := 1
	while out.size() < n:
		for a: float in SECOND: out.append(Vector2(a, row))
		row += 1
	return out

# ------------------------------------------------------------ счёт для итогов боя
const NAMES := {Knight.Act.SWING: "взмах", Knight.Act.CHOP: "сверху", Knight.Act.LUNGE: "рывок", Knight.Act.BASH: "щитом", Knight.Act.SHOT: "стрела", Knight.Act.FAN: "веер", Knight.Act.PIERCE: "тяжёлая стрела", Knight.Act.THROW: "бросок", Knight.Act.FLURRY: "серия", Knight.Act.SPIN: "раскрутка", Knight.Act.STONE: "камень", Knight.Act.CUTS: "разрезы"}

func count(k: Knight) -> void:
	k.act_started.connect(func(a: Knight.Act) -> void: if NAMES.has(a): _add(NAMES[a]))
	var landed := func(m: Fighter, a: Knight.Act) -> void: _add(NAMES[a] + " попал" if k.against(m) else "по своим")
	k.blow_landed.connect(landed)
	# стрела долетает сама и позже, а развёрнутая порывом уже не его
	if k.has_signal("loosed"): k.connect("loosed", func(p: Arrow) -> void: p.burst.connect(func(_at: Vector3, _n: Vector3, m: Fighter) -> void: if m and p.source == k and not p.twins.has(m): p.twins[m] = 1; landed.call(m, p.act)))
	k.blow_broken.connect(func(_a: Knight.Act) -> void: _add("сбито"))

func forget() -> void: tally.clear()
func _add(what: String) -> void: tally[what] = tally.get(what, 0) + 1

func line() -> String:
	var out := PackedStringArray()
	for n: String in NAMES.values(): if tally.has(n): out.append("%s %d из %d" % [n, tally.get(n + " попал", 0), tally[n]])
	for n: String in ["сбито", "по своим"]: if tally.has(n): out.append("%s %d" % [n, tally[n]])
	return ", ".join(out) if out.size() > 0 else "не ударили ни разу"

func _off(k: Knight) -> Vector3:
	var v := k.global_position - foe.global_position
	return Vector3(v.x, 0, v.z)

## Кто уже стоит на посту, того не меняют на соседа, который на шаг ближе. А со щитом прикрывать лучше всего.
## Кто в ярости, того с поста у шамана отпускают первым.
func _cost(k: Knight, post: Vector3, m: Mage) -> float:
	return (2.0 if m is GoblinShaman and k.raging() else 0.0) + k.global_position.distance_to(post) - (2.0 if head(k).role == KnightBrain.Role.GUARD else 0.0) - (4.0 if k is ShieldKnight else 0.0)

func _eager(k: Knight, waiting: bool) -> float:
	var h := head(k)
	var e := -_off(k).length() * 0.7
	if k.striking(): return 99.0                                      # начатый удар не отбирают
	# раненого подменяет тот, кто целее
	if waiting and Balance.KNIGHT_TEAM and k.hp < k.hp_max * 0.35: e -= 3.0
	if h.called != Vector3.INF: e -= 8.0                              # ушёл лечиться: его место в драке займёт другой
	if h.ready_to_hit(): e += 2.5
	if k.raging(): e += 3.0
	if h.role != KnightBrain.Role.PRESS: return e + minf(h.role_time, 6.0) * 0.5
	if waiting and (h.blows >= h.turn_blows or h.role_time > TURN): return e - 4.0
	return e + 3.0

## Сколько рыцарей нужно этому магу сейчас: пока заряжает сильное, а осторожному двое всегда. Шамана закрывает половина отряда, а пока гоблины в ярости, на одного меньше: он нужен в драке.
func _guards(m: Mage) -> int:
	if not m.alive() or Balance.KNIGHT_GUARDS == 0: return 0
	if m is GoblinShaman: return clampi((living().filter(func(k: Knight) -> bool: return not k is Archer).size() + 1) / 2 - (Balance.RAGE_MORE if _rage() else 0), 1, Balance.SHAMAN_GUARDS)
	if _careful(m): return maxi(2, Balance.KNIGHT_GUARDS)
	return Balance.KNIGHT_GUARDS if _charges(m) else 0

func _charges(m: Mage) -> bool: return m.act == Mage.Act.CHARGE or m.act == Mage.Act.DRILL
func _careful(m: Mage) -> bool: return m.brain is AIBrain and (m.brain as AIBrain).lvl.temper == AILevel.Temper.CAREFUL

## Где встать, чтобы закрыть мага собой. Когда заряд почти готов или колдовать мешают спины, рыцарь отходит с дороги.
func guard_post(m: Mage, i: int) -> Vector3:
	var to := foe.global_position - m.global_position
	to.y = 0
	var way := to.normalized()
	var side := way.cross(Vector3.UP) * (1.0 if i % 2 == 0 else -1.0)
	var step := 1.5
	if m is GoblinShaman: return _close_in(m as GoblinShaman, i, way, side, to.length())
	# у мага вокруг свой холод: охрана стоит за его краем
	if m.chilling(): return m.global_position + way * minf(Balance.CHILL_RADIUS + 0.9, to.length() * 0.6) + side * step
	if not _charges(m): step = 1.15
	elif m.charge < 0.8: step = 0.15 if _guards(m) < 2 else 0.6 if i < 2 else 1.4
	return m.global_position + way * minf(1.7, to.length() * 0.5) + side * step

## Шаман собирает круг и ждёт в него этого гоблина: куда встать. INF: не зовёт. Кто уже внутри, стоит где стоял.
func call_of(k: Knight) -> Vector3:
	if k.striking() or head(k).role == KnightBrain.Role.GUARD and head(k).ward is GoblinShaman: return Vector3.INF
	for m in mages:
		if not m is GoblinShaman or not m.alive() or not (m as GoblinShaman).calls(k, head(k).role == KnightBrain.Role.PRESS and not k is Archer): continue
		var off := Place.flat(k.global_position - m.global_position)
		return Place.now.hold(Place.flat(m.global_position) + off.limit_length(Balance.SHAMAN_CIRCLE * 0.65))
	return Vector3.INF

## Гоблины вокруг шамана стоят плотно, плечом к плечу между ним и героем. Огонь вот-вот вылетит: расступаются, но не убегают.
func _close_in(m: GoblinShaman, i: int, way: Vector3, side: Vector3, far: float) -> Vector3:
	var off := (0.45 + 0.9 * (i / 2)) + (1.15 if m.about_to_fire() else 0.0)
	return m.global_position + way * minf(1.6 - 0.25 * (i / 2), far * 0.5) + side * off

## Есть ли с мечом или дубиной кто-то в ярости.
func _rage() -> bool: return members.any(func(k: Knight) -> bool: return k.raging() and not k is Archer)

## Сколько бьют разом. Гоблины слабые и берут числом: стаей лезут на одного больше. Гоблин в ярости влезает сверх этого.
func at_once() -> int: return _calm_at_once() + (Balance.RAGE_MORE if _rage() else 0)
func _calm_at_once() -> int:
	var pack := members.filter(func(k: Knight) -> bool: return k.alive() and k is Goblin).size()
	return Balance.KNIGHTS_AT_ONCE + (Balance.GOBLIN_PACK if pack >= 3 else 0)

## Можно ли сейчас начать удар: не вместе с чужим и не третьим.
func may_strike(k: Knight, a: Knight.Act) -> bool:
	var at := _lands_at(k, a)
	var busy := 0
	for q in members:
		if q == k or not q.alive() or not q.winding(): continue
		# мечи считаем отдельно, луки отдельно, но прилетать вместе не должно ничего
		if q is Archer == k is Archer: busy += 1
		if absf(float(_lands.get(q, -9.0)) - at) < GAP: return false
	return busy < (Balance.ARCHERS_AT_ONCE if k is Archer else _calm_at_once()) + (Balance.RAGE_MORE if k.raging() else 0)      # лишнее место только для того, кто в ярости

func strikes(k: Knight, a: Knight.Act) -> void: _lands[k] = _lands_at(k, a)

## Когда удар дойдёт до героя. Стреле ещё лететь.
func _lands_at(k: Knight, a: Knight.Act) -> float:
	return clock + k.blow(a).windup + (_off(k).length() / Arrow.speed_of(k.blow(a)) if a in Knight.SHOTS else 0.0)
