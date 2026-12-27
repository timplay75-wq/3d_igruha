class_name Squad
extends Node
## Отряд рыцарей: кому сейчас бить, кто заходит с боков, кто прикрывает мага. Как идти и когда бить, решает KnightBrain.

const GAP := 0.32                     ## удары разных рыцарей не приходят чаще: на каждый можно успеть ответить
const TURN := 4.0                     ## дольше этого ждать удара от того, чья очередь, остальные не станут
const SIDES := [80.0, -80.0, 125.0, -125.0, 180.0]   ## места обходящих вокруг героя, градусы от тех, кто бьёт
const AHEAD := [0.0, 50.0, -50.0, 100.0, -100.0]     ## а от бегущего героя встают на пути, градусы от его бега
const FAR := 4.0                      ## и на каком расстоянии

var foe: Fighter
var mage: Mage                        ## маг на той же стороне, null если его нет
var members: Array[Knight] = []
var clock := 0.0
var tally := {}                       ## чем и сколько раз били героя: для итогов боя

var _lands := {}                      ## рыцарь -> когда придёт его удар
var _in := 0.0
var _run := Vector3.ZERO              ## куда герой бежит, без мелких шажков

func gather(who: Array[Knight], target: Fighter, caster: Mage) -> void:
	members = who
	foe = target
	mage = caster
	_lands.clear()
	clock = 0.0
	_in = 0.0
	_run = Vector3.ZERO
	for k in members: head(k).join(self)

## Где рыцарь стоит в начале боя: дугой перед героем, чтобы один фаербол не накрыл всех.
static func start_at(i: int, n: int, hero: Vector3, far: float) -> Vector3:
	var a := deg_to_rad((i - (n - 1) * 0.5) * 25.0)
	return hero + Vector3(sin(a), 0, -cos(a)) * far

static func head(k: Knight) -> KnightBrain: return k.brain as KnightBrain
func living() -> Array[Knight]: return members.filter(func(k: Knight) -> bool: return k.alive())

func _physics_process(dt: float) -> void:
	clock += dt
	_in -= dt
	if foe == null: return
	_run = _run.lerp(Vector3(foe.velocity.x, 0, foe.velocity.z), minf(1.0, dt * 4.0))
	if _in > 0.0: return
	_in = 0.15
	_share()

## Где герой окажется через t секунд. От группы бегают по кругу вдоль стены, поэтому и считаем по кругу.
func ahead(t: float) -> Vector3:
	var p := Vector3(foe.global_position.x, 0, foe.global_position.z)
	var r := p.length()
	if r < 4.0: return p + _run * t
	var way := p / r
	return way.rotated(Vector3.UP, p.cross(_run).y / (r * r) * t) * clampf(r + way.dot(_run) * t, 0.0, Combat.ARENA_RADIUS - 1.8)

func _share() -> void:
	# лучники держатся сами по себе, очередь на удар мечом не для них
	var rest := living().filter(func(k: Knight) -> bool: return not k is Archer)
	if rest.is_empty(): return
	# мага прикрывают, пока он заряжает сильное, но не всем отрядом: иначе давить некому
	var guards := mini(Balance.KNIGHT_GUARDS, rest.size() - 1) if mage and mage.alive() and _needs_cover() else 0
	if guards > 0:
		var post := guard_post(0)
		rest.sort_custom(func(a: Knight, b: Knight) -> bool: return _cost(a, post) < _cost(b, post))
		for i in guards: head(rest.pop_front()).take_role(KnightBrain.Role.GUARD, i)
	# бьют двое: кто уже ударил или слишком долго не может, уступает место тому, кто дольше ждал
	var most := mini(Balance.KNIGHTS_AT_ONCE, rest.size())
	var waiting := rest.size() > most
	rest.sort_custom(func(a: Knight, b: Knight) -> bool: return _eager(a, waiting) > _eager(b, waiting))
	for i in most: head(rest.pop_front()).take_role(KnightBrain.Role.PRESS, i)
	if rest.is_empty(): return
	var front := 0.0
	var sum := Vector3.ZERO
	for k in living(): if not k is Archer and head(k).role == KnightBrain.Role.PRESS: sum += _off(k).normalized()
	if sum.length() > 0.1: front = atan2(sum.x, sum.z)
	var runs := _run.length() > Balance.SPEED * 0.55
	if runs: front = atan2(_run.x, _run.z)
	var free: Array = AHEAD.duplicate() if runs else SIDES.duplicate()
	for k in rest:
		var off := _off(k)
		var at := rad_to_deg(wrapf(atan2(off.x, off.z) - front, -PI, PI))
		free.sort_custom(func(a: float, b: float) -> bool: return absf(wrapf(a - at, -180.0, 180.0)) < absf(wrapf(b - at, -180.0, 180.0)))
		head(k).slot = front + deg_to_rad(free.pop_front())
		head(k).take_role(KnightBrain.Role.FLANK, 0)

# ------------------------------------------------------------ счёт для итогов боя
const NAMES := {Knight.Act.SWING: "взмах", Knight.Act.CHOP: "сверху", Knight.Act.LUNGE: "рывок", Knight.Act.BASH: "щитом", Knight.Act.SHOT: "стрела"}

func count(k: Knight) -> void:
	k.act_started.connect(func(a: Knight.Act) -> void: if NAMES.has(a): _add(NAMES[a]))
	k.blow_landed.connect(func(m: Fighter, a: Knight.Act) -> void: _add(NAMES[a] + " попал" if k.against(m) else "по своим"))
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
func _cost(k: Knight, post: Vector3) -> float:
	return k.global_position.distance_to(post) - (2.0 if head(k).role == KnightBrain.Role.GUARD else 0.0) - (4.0 if k is ShieldKnight else 0.0)

func _eager(k: Knight, waiting: bool) -> float:
	var h := head(k)
	var e := -_off(k).length() * 0.7
	if k.striking(): return 99.0                                      # начатый удар не отбирают
	if h.ready_to_hit(): e += 2.5
	if h.role != KnightBrain.Role.PRESS: return e + minf(h.role_time, 6.0) * 0.5
	if waiting and (h.blows >= h.turn_blows or h.role_time > TURN): return e - 4.0
	return e + 3.0

func _needs_cover() -> bool: return mage.act == Mage.Act.CHARGE or mage.act == Mage.Act.DRILL

## Где встать, чтобы закрыть мага собой. Когда заряд почти готов, рыцарь отходит с дороги.
func guard_post(i: int) -> Vector3:
	var to := foe.global_position - mage.global_position
	to.y = 0
	var way := to.normalized()
	var side := way.cross(Vector3.UP) * (1.0 if i % 2 == 0 else -1.0)
	var step := (0.15 if i < 2 else 0.9) if mage.charge < 0.8 else 1.5
	if Balance.KNIGHT_GUARDS > 1 and mage.charge < 0.8: step = 0.6
	return mage.global_position + way * minf(1.7, to.length() * 0.5) + side * step

## Можно ли сейчас начать удар: не вместе с чужим и не третьим.
func may_strike(k: Knight, a: Knight.Act) -> bool:
	var at := _lands_at(k, a)
	var busy := 0
	for q in members:
		if q == k or not q.alive() or not q.winding(): continue
		# мечи считаем отдельно, луки отдельно, но прилетать вместе не должно ничего
		if q is Archer == k is Archer: busy += 1
		if absf(float(_lands.get(q, -9.0)) - at) < GAP: return false
	return busy < (Balance.ARCHERS_AT_ONCE if k is Archer else Balance.KNIGHTS_AT_ONCE)

func strikes(k: Knight, a: Knight.Act) -> void: _lands[k] = _lands_at(k, a)

## Когда удар дойдёт до героя. Стреле ещё лететь.
func _lands_at(k: Knight, a: Knight.Act) -> float:
	return clock + k.blow(a).windup + (_off(k).length() / Balance.ARROW_SPEED if a == Knight.Act.SHOT else 0.0)
