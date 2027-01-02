class_name Knight
extends Fighter
## Рыцарь с мечом. Маны у него нет, каждый удар выдаёт замах: быстрый взмах, тяжёлый сверху и рывок с выпадом издалека.
## Быстрый и рывок сбивает любое попадание, тяжёлый только сильное. Картинка и звук отдельно: KnightVisual и KnightSound.
## Остальные враги без магии его наследники: сильный рыцарь (HeavyKnight), молотобоец (HammerKnight), рыцарь со щитом (ShieldKnight),
## копейщик (SpearKnight), лучник (Archer), сильный лучник (Marksman), вор (Thief), гоблин (Goblin), гоблин с камнями (StoneGoblin), с луком (GoblinArcher), с кинжалом (DaggerGoblin), хобгоблин (Hobgoblin), орк (Orc). Список видов: Foes.

enum Act { NONE, SWING, CHOP, LUNGE, STAGGER, DEAD, BASH, SHOT, HOP, FAN, PIERCE, THROW, SMOKE, FLURRY, SPIN, STONE, CUTS }

signal act_started(a: Act)
signal blow_fell(a: Act)              ## замах кончился, меч пошёл
signal blow_landed(m: Fighter, a: Act)
signal blow_broken(a: Act)            ## замах сбили
signal enraged                         ## шаман привёл его в ярость

var act := Act.NONE
var backhand := false                 ## взмах слева направо: удары подряд идут с разных сторон

var lunge_rest := 1.0                 ## во сколько раз дольше обычного отдыхает между рывками
var hard_share := 0.28                ## какую долю ударов вблизи бьёт самым сильным

var hops := true                      ## умеет ли отскакивать: тяжёлому и тому, кто за щитом, это ни к чему
var wits := 0.45                      ## как читает поле: 0 ничего не видит, 1 сразу понимает, что колдуют герой и свой маг (FieldSense)
var hop_in := 0.0                     ## через сколько снова сможет
var hop_every := Balance.HOP_EVERY
var hop_far := Balance.HOP_FAR         ## на сколько метров и за сколько секунд
var hop_time := Balance.HOP_TIME

var _blow := {}                       ## числа этого удара из Balance.BLOWS
var _fell := false
var _got: Array[Fighter] = []         ## кого этот удар уже задел
var _way := Vector3.FORWARD           ## куда несёт рывок
var _left := 0.0                      ## и сколько метров ему осталось

var rage_left := 0.0                   ## в ярости: бьёт больнее и чаще, бегает быстрее (enrage)
var _wild := {}                       ## числа ударов в ярости
var _blows := {}                      ## числа всех его ударов: общие и то, чем отличается этот вид

func _ready() -> void:
	super()
	_measure()

## Который он из Foes.LIST.
func sort() -> String: return "sword"

## Числа могли поменять в правилах, поэтому перед каждым боем заново.
func _measure() -> void:
	hp_max = Balance.KNIGHT_HP
	swift = Balance.KNIGHT_SWIFT
	drawn = Balance.KNIGHT_DRAWN
	_blows = Balance.BLOWS.duplicate(true)
	var own: Dictionary = Balance.BLOWS_OF.get(sort(), {})
	for n: String in own: _blows[n] = (_blows.get(n, {}) as Dictionary).merged(own[n], true)

func reset(at: Vector3, look: Vector3) -> void:
	_measure()
	_set_act(Act.NONE)
	hop_in = 0.0
	rage_left = 0.0
	super(at, look)

# ------------------------------------------------------------ полезное снаружи
func visual() -> KnightVisual: return get_node_or_null("Visual") as KnightVisual
const BLOW := {Act.SWING: "swing", Act.CHOP: "chop", Act.LUNGE: "lunge", Act.BASH: "bash", Act.SHOT: "shot", Act.FAN: "fan", Act.PIERCE: "pierce", Act.THROW: "throw", Act.FLURRY: "flurry", Act.SPIN: "spin", Act.STONE: "stone", Act.CUTS: "cuts"}
const SHOTS := [Act.SHOT, Act.FAN, Act.PIERCE, Act.THROW, Act.STONE, Act.CUTS]
## Числа удара: у каждого вида врагов они свои. Начатый удар идёт по тем числам, с какими начался, даже если ярость пришла или прошла.
func blow(a: Act) -> Dictionary: return _blow if a == act and not _blow.is_empty() else _numbers(a)
func _numbers(a: Act) -> Dictionary: return (_wild if raging() else _blows)[BLOW[a]]

func raging() -> bool: return rage_left > 0.0
## Ярость на sec секунд.
func enrage(sec: float) -> void:
	if not alive() or sec <= 0.0: return
	_wild.clear()
	for n: String in _blows:
		var b: Dictionary = (_blows[n] as Dictionary).duplicate()
		for t: String in ["windup", "lock", "lasts", "time", "hit_to", "gap"]: if b.has(t): b[t] /= Balance.RAGE_PACE
		if b.has("damage"): b.damage *= Balance.RAGE_DAMAGE
		if n == "lunge": b.speed *= Balance.RAGE_PACE                 # прыгает так же далеко, но быстрее
		_wild[n] = b
	rage_left = maxf(rage_left, sec)
	enraged.emit()
func striking() -> bool: return BLOW.has(act)
## Стреляет или бросает: удар полетит сам, рядом с ним стоять не страшно.
func aiming() -> bool: return act in SHOTS
## Чем он бьёт сильнее всего вблизи.
func hard_blow() -> Act: return Act.CHOP
## Удержит ли он сейчас то, что летит оттуда.
func holds(_from: Vector3) -> bool: return false
## Меч ещё не прошёл: удар можно сбить, а от него уйти.
func winding() -> bool: return striking() and not _fell
## Может ли отскочить прямо сейчас. Начатый удар мечом уже не бросить, а недотянутый лук можно.
func can_hop() -> bool: return Balance.KNIGHT_HOPS and hops and hop_in <= 0.0 and bound_left <= 0.0 and (act == Act.NONE or act == Act.SHOT and winding() and not locked())
## Долгий удар, который ещё идёт: к такому не подходят.
func sweeping() -> bool: return false
## Замахнулся и уже не доворачивает.
func locked() -> bool: return striking() and act_time > _blow.windup - _blow.lock
## Сильный удар, от которого не устоять: фаербол, столб, порыв, о камень, сверло и большие разрезы.
static func strong(h: Hit) -> bool:
	return h.heavy or h.kind in [Hit.Kind.FIREBALL, Hit.Kind.PILLAR, Hit.Kind.GUST, Hit.Kind.SLAM] or h.amount >= 20.0

# ------------------------------------------------------------ тик
func _live(dt: float) -> void:
	_turn(dt)
	_upkeep(dt)
	if not alive(): return
	hop_in = maxf(0.0, hop_in - dt)
	rage_left = maxf(0.0, rage_left - dt)
	if control and intent.hop and can_hop(): _hop()
	match act:
		Act.SWING, Act.CHOP, Act.LUNGE, Act.BASH, Act.SHOT, Act.FAN, Act.PIERCE, Act.THROW, Act.FLURRY, Act.SPIN, Act.STONE, Act.CUTS: _strike()
		Act.HOP: if act_time >= hop_time + Balance.HOP_RECOVER: _set_act(Act.NONE)
		Act.STAGGER: if act_time >= _stagger: _set_act(Act.NONE)
	if act == Act.NONE and control: _start()

func _turn(dt: float) -> void:
	if not control or act == Act.STAGGER or locked(): return
	var to := intent.aim - global_position
	to.y = 0
	if to.length() > 0.25: yaw = rotate_toward(yaw, atan2(to.x, to.z), (_blow.turn if striking() else _turn_rate()) * dt)

func _turn_rate() -> float: return Balance.KNIGHT_TURN

func _set_act(a: Act) -> void:
	act = a
	act_time = 0.0
	_blow = _numbers(a) if striking() else {}
	_fell = false
	_got.clear()
	if a != Act.NONE: act_started.emit(a)

func _start() -> void:
	if intent.chop: _set_act(Act.CHOP)
	elif intent.lunge: _set_act(Act.LUNGE)
	elif intent.bash: _set_act(Act.BASH)
	elif intent.shot: _set_act(Act.SHOT)
	elif intent.fan: _set_act(Act.FAN)
	elif intent.pierce: _set_act(Act.PIERCE)
	elif intent.throw: _set_act(Act.THROW)
	elif intent.flurry: _set_act(Act.FLURRY)
	elif intent.spin: _set_act(Act.SPIN)
	elif intent.stone: _set_act(Act.STONE)
	elif intent.cuts: _set_act(Act.CUTS)
	elif intent.swing: backhand = not backhand; _set_act(Act.SWING)

func _hop() -> void:
	var to := Vector3(intent.move.x, 0, intent.move.y)
	_way = to.normalized() if to.length() > 0.1 else -facing()
	hop_in = hop_every
	_push = Vector3.ZERO
	_set_act(Act.HOP)

func _strike() -> void:
	if not _fell:
		if act_time < _blow.windup: return
		_fell = true
		_way = facing()
		_push += _way * _blow.step
		var to := intent.aim - global_position
		to.y = 0
		_left = _blow.get("far", 0.0) if _blow.get("through", false) else clampf(to.length() - 0.75, 1.6, _blow.get("far", 0.0))
		Combat.strike(self, chest(), _way, _blow.reach + 0.3, _blow.damage, Spells.School.MANA)   # меч рубит и поставленную магом стену
		blow_fell.emit(act)
	if act_time < _blow.windup + _blow.lasts: _cut()
	elif act_time >= _blow.time: _set_act(Act.NONE)

## Через сколько секунд его меч придёт туда, где сейчас стоит m. INF: не бьёт или не достанет. Выстрел не в счёт: стрела полетит сама.
func strikes_in(m: Fighter) -> float:
	if not striking() or aiming() or act_time > _blow.windup + _blow.lasts or _got.has(m): return INF
	var left := maxf(0.0, _blow.windup - act_time)
	if act != Act.LUNGE: return left + _blow.lasts * 0.5 if reaches(m, act) else INF
	var to := m.global_position - global_position
	to.y = 0
	var far := maxf(0.0, to.length() - m.hit_radius() - _blow.reach)
	if far > _blow.far or facing().angle_to(to) > 0.35 or Combat.wall_between(self, chest(), m.chest()): return INF
	return left + far / _blow.speed

## Этот удар его уже не заденет: увернулся вовремя.
func miss(m: Fighter) -> void: if not _got.has(m): _got.append(m)

## Меч в движении: каждого задевает один раз.
func _cut() -> void:
	for m in Combat.fighters(self):
		if m == self or not m.alive() or _got.has(m) or not Balance.KNIGHT_HITS_OWN and not against(m) or not reaches(m, act) or not _swept(m): continue
		_got.append(m)
		var to := m.global_position - global_position
		to.y = 0
		var h := Hit.make(Hit.Kind.SWORD, _blow.damage, self, m.chest() - to.normalized() * m.hit_radius())
		h.push = (to.normalized() + _way).normalized() * _blow.push
		h.stagger = _blow.stagger
		h.heavy = act == Act.CHOP
		_edge(h, m)
		blow_landed.emit(m, act)
		m.take_hit(h)
		# выпад кончается на первом, в кого воткнулся
		if act == Act.LUNGE: act_time = _blow.get("hit_to", _blow.windup + _blow.lasts); return

## Чем ещё опасен клинок этого вида.
func _edge(_h: Hit, _m: Fighter) -> void: pass

## Дошёл ли до него клинок: взмах идёт от плеча к плечу, удар сверху сначала опускается.
func _swept(m: Fighter) -> bool:
	var done := clampf((act_time - _blow.windup) / _blow.lasts, 0.0, 1.0)
	if act == Act.CHOP: return done > 0.5
	if act == Act.LUNGE or act == Act.BASH or act == Act.FLURRY: return true
	var to := m.global_position - global_position
	to.y = 0
	# справа налево угол растёт, поэтому обратный взмах считаем с другой стороны
	return rad_to_deg(facing().signed_angle_to(to, Vector3.UP)) * (-1.0 if backhand else 1.0) <= lerpf(-_blow.angle, _blow.angle + 30.0, done)

## Достанет ли его этот удар, если меч пойдёт сейчас. spare: с каким запасом.
func reaches(m: Fighter, a: Act, spare := 0.0) -> bool:
	var b := blow(a)
	var to := m.global_position - global_position
	to.y = 0
	var d := to.length()
	if d - m.hit_radius() > b.reach - spare: return false
	var slack := rad_to_deg(asin(clampf(m.hit_radius() / maxf(d, 0.01), 0.0, 1.0)))
	# мана-щит шире тела: кто вплотную, тот уже внутри него, и расстояние до края меньше нуля
	if b.has("near") and d - m.hit_radius() < b.near: return false
	return rad_to_deg(facing().angle_to(to)) <= b.angle + slack and not Combat.wall_between(self, chest(), m.chest())

# ------------------------------------------------------------ получить удар
## Попадание, которое ему сейчас нипочём: ни замаха не собьёт, ни оглушит. У рыцаря с мечом такое бывает только на тяжёлом ударе.
func _shrugs(h: Hit) -> bool:
	if act != Act.CHOP: return false
	return Balance.KNIGHT_STEADY == 2 or Balance.KNIGHT_STEADY == 1 and not strong(h) if winding() else not strong(h)

func _flinch(h: Hit) -> void:
	if _shrugs(h): return
	if winding() and (h.breaks_cast or h.stagger > 0.0):
		var was := act
		_stagger = maxf(h.stagger, Balance.KNIGHT_FLINCH)
		_push += (h.push.normalized() if h.push.length() > 0.1 else -facing()) * Balance.KNIGHT_REEL / heft
		_set_act(Act.STAGGER)
		blow_broken.emit(was)
	elif h.stagger > 0.0:
		_stagger = h.stagger
		_set_act(Act.STAGGER)

func _fall() -> void: rage_left = 0.0; _set_act(Act.DEAD)
func _stiffen(sec: float) -> void: _stagger = sec; _set_act(Act.STAGGER)
func _loosen() -> void: if act == Act.STAGGER: _set_act(Act.NONE)

# ------------------------------------------------------------ ходьба
func move_mult() -> float:
	var k := 1.0
	if act == Act.STAGGER or act == Act.DEAD or act == Act.HOP: k = 0.0
	elif striking(): k = _blow.walk if not _fell else 0.12
	if raging(): k *= Balance.RAGE_SWIFT
	return k * super()

func _darting() -> bool: return act == Act.HOP and act_time < hop_time or act == Act.LUNGE and _fell and _left > 0.0 and act_time < _blow.windup + _blow.lasts
func _dart() -> Vector3:
	if act == Act.HOP: return _way * (hop_far / hop_time) * lerpf(1.4, 0.6, act_time / hop_time)
	var v: float = _blow.speed * lerpf(1.25, 0.75, (act_time - _blow.windup) / _blow.lasts)
	_left -= v * get_physics_process_delta_time()
	return _way * v
