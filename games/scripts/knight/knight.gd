class_name Knight
extends Fighter
## Рыцарь с мечом. Маны у него нет, каждый удар выдаёт замах: быстрый взмах, тяжёлый сверху и рывок с выпадом издалека.
## Быстрый и рывок сбивает любое попадание, тяжёлый только сильное. Картинка и звук отдельно: KnightVisual и KnightSound.

enum Act { NONE, SWING, CHOP, LUNGE, STAGGER, DEAD }

signal act_started(a: Act)
signal blow_fell(a: Act)              ## замах кончился, меч пошёл
signal blow_landed(m: Fighter, a: Act)
signal blow_broken(a: Act)            ## замах сбили

var act := Act.NONE
var backhand := false                 ## взмах слева направо: удары подряд идут с разных сторон

var _blow := {}                       ## числа этого удара из Balance.BLOWS
var _fell := false
var _got: Array[Fighter] = []         ## кого этот удар уже задел
var _way := Vector3.FORWARD           ## куда несёт рывок
var _left := 0.0                      ## и сколько метров ему осталось

func _ready() -> void:
	super()
	hp_max = Balance.KNIGHT_HP
	drawn = Balance.KNIGHT_DRAWN

func reset(at: Vector3, look: Vector3) -> void:
	hp_max = Balance.KNIGHT_HP
	swift = Balance.KNIGHT_SWIFT
	_set_act(Act.NONE)
	super(at, look)

# ------------------------------------------------------------ полезное снаружи
func visual() -> KnightVisual: return get_node_or_null("Visual") as KnightVisual
static func numbers(a: Act) -> Dictionary: return Balance.BLOWS[{Act.SWING: "swing", Act.CHOP: "chop", Act.LUNGE: "lunge"}[a]]
func striking() -> bool: return act == Act.SWING or act == Act.CHOP or act == Act.LUNGE
## Меч ещё не прошёл: удар можно сбить, а от него уйти.
func winding() -> bool: return striking() and not _fell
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
	match act:
		Act.SWING, Act.CHOP, Act.LUNGE: _strike()
		Act.STAGGER: if act_time >= _stagger: _set_act(Act.NONE)
	if act == Act.NONE and control: _start()

func _turn(dt: float) -> void:
	if not control or act == Act.STAGGER or locked(): return
	var to := intent.aim - global_position
	to.y = 0
	if to.length() > 0.25: yaw = rotate_toward(yaw, atan2(to.x, to.z), (_blow.turn if striking() else Balance.KNIGHT_TURN) * dt)

func _set_act(a: Act) -> void:
	act = a
	act_time = 0.0
	_blow = numbers(a) if striking() else {}
	_fell = false
	_got.clear()
	if a != Act.NONE: act_started.emit(a)

func _start() -> void:
	if intent.chop: _set_act(Act.CHOP)
	elif intent.lunge: _set_act(Act.LUNGE)
	elif intent.swing: backhand = not backhand; _set_act(Act.SWING)

func _strike() -> void:
	if not _fell:
		if act_time < _blow.windup: return
		_fell = true
		_way = facing()
		_push += _way * _blow.step
		var to := intent.aim - global_position
		to.y = 0
		_left = clampf(to.length() - 0.75, 1.6, Balance.LUNGE_FAR)
		Combat.strike(self, chest(), _way, _blow.reach + 0.3, _blow.damage, Spells.School.MANA)   # меч рубит и поставленную магом стену
		blow_fell.emit(act)
	if act_time < _blow.windup + _blow.lasts: _cut()
	elif act_time >= _blow.time: _set_act(Act.NONE)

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
		blow_landed.emit(m, act)
		m.take_hit(h)
		# выпад кончается на первом, в кого воткнулся
		if act == Act.LUNGE: act_time = _blow.windup + _blow.lasts; return

## Дошёл ли до него клинок: взмах идёт от плеча к плечу, удар сверху сначала опускается.
func _swept(m: Fighter) -> bool:
	var done := clampf((act_time - _blow.windup) / _blow.lasts, 0.0, 1.0)
	if act == Act.CHOP: return done > 0.5
	if act == Act.LUNGE: return true
	var to := m.global_position - global_position
	to.y = 0
	# справа налево угол растёт, поэтому обратный взмах считаем с другой стороны
	return rad_to_deg(facing().signed_angle_to(to, Vector3.UP)) * (-1.0 if backhand else 1.0) <= lerpf(-_blow.angle, _blow.angle + 30.0, done)

## Достанет ли его этот удар, если меч пойдёт сейчас. spare: с каким запасом.
func reaches(m: Fighter, a: Act, spare := 0.0) -> bool:
	var b := numbers(a)
	var to := m.global_position - global_position
	to.y = 0
	var d := to.length()
	if d - m.hit_radius() > b.reach - spare: return false
	var slack := rad_to_deg(asin(clampf(m.hit_radius() / maxf(d, 0.01), 0.0, 1.0)))
	return rad_to_deg(facing().angle_to(to)) <= b.angle + slack and not Combat.wall_between(self, chest(), m.chest())

# ------------------------------------------------------------ получить удар
func _flinch(h: Hit) -> void:
	if winding() and (h.breaks_cast or h.stagger > 0.0):
		if act == Act.CHOP and (Balance.KNIGHT_STEADY == 2 or Balance.KNIGHT_STEADY == 1 and not strong(h)): return
		var was := act
		_stagger = maxf(h.stagger, Balance.KNIGHT_FLINCH)
		_push += (h.push.normalized() if h.push.length() > 0.1 else -facing()) * Balance.KNIGHT_REEL / heft
		_set_act(Act.STAGGER)
		blow_broken.emit(was)
	elif h.stagger > 0.0 and (act != Act.CHOP or strong(h)):
		_stagger = h.stagger
		_set_act(Act.STAGGER)

func _fall() -> void: _set_act(Act.DEAD)
func _stiffen(sec: float) -> void: _stagger = sec; _set_act(Act.STAGGER)
func _loosen() -> void: if act == Act.STAGGER: _set_act(Act.NONE)

# ------------------------------------------------------------ ходьба
func move_mult() -> float:
	var k := 1.0
	if act == Act.STAGGER or act == Act.DEAD: k = 0.0
	elif striking(): k = _blow.walk if not _fell else 0.12
	return k * super()

func _darting() -> bool: return act == Act.LUNGE and _fell and _left > 0.0 and act_time < _blow.windup + _blow.lasts
func _dart() -> Vector3:
	var v := Balance.LUNGE_SPEED * lerpf(1.25, 0.75, (act_time - _blow.windup) / _blow.lasts)
	_left -= v * get_physics_process_delta_time()
	return _way * v
