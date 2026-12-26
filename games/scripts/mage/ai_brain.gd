class_name AIBrain
extends Brain
## Маг-противник. Видит мир с задержкой реакции, ошибается в прицеле и упреждении, иногда зевает снаряд.
## Правила те же, что у игрока: он только нажимает те же «кнопки» в Intent.
##
## Как думает:
##   1. _observe   помнит, каким видел врага `reaction` секунд назад
##   2. _notice    замечает снаряды и метки на земле, один раз решает, успеет ли среагировать
##   3. _choose    когда свободен, оценивает планы (снаряды, фаербол, огнемёт, столб, кулаки, зелье, отдых)
##   4. _steer     выбирает, куда шагнуть: дистанция, опасность, стены, укрытие
##   5. _dodge     рывок или щит, если шагом не уйти

enum Plan { NONE, BOLTS, FIREBALL, FLAME, PILLAR, MELEE, DRINK, RECOVER }

class Seen:
	var t := 0.0
	var pos := Vector3.ZERO
	var vel := Vector3.ZERO
	var act := Mage.Act.NONE
	var act_time := 0.0
	var charge := 0.0
	var yaw := 0.0
	var mana := 100.0
	var hp := 100.0
	var shield := false
	var los := true

class Threat:
	var node: Node3D
	var notice_at := 0.0
	var react := true
	var big := false
	var dash_checked := false

const DIRS := 14
const LOG := 90

var lvl := AILevel.get_level(2)
var foe: Mage
var covers: Array[Vector3] = []   ## центры колонн, y = радиус
var stay_in_view := false         ## не уходить за нижний край экрана игрока: оттуда бить нечестно

var plan := Plan.NONE
var plan_time := 0.0
var _shots := 0
var _want_charge := 1.0
var _flame_for := 1.0
var _feinting := false
var _melee_left := 0
var _gap := 0.8
var _save_for := Plan.NONE          ## копит ману на этот план
var _boost_until := 0.0           ## окно «добивай»: враг оглушён или щит сломан

var _log: Array[Seen] = []
var _log_i := 0
var _seen: Seen                   ## враг, каким маг его знает сейчас
var _last_pos := Vector3.ZERO     ## где видел в последний раз
var _lost := 0.0                  ## сколько не видит
var _now := 0.0
var _dt := 0.0
var _threats: Dictionary = {}

var _aim := Vector3.ZERO
var _lead := 0.8
var _noise := FastNoiseLite.new()
var _move := Vector3.ZERO
var _steer_in := 0.0
var _strafe := 1.0
var _strafe_for := 1.0
var _style := {}                  ## любимые приёмы, свои на каждый бой
var _guard := 0.5                 ## насколько в этом бою полагается на щит
var _mood := 0.5                  ## 0 осторожен, 1 давит
var _mood_for := 2.0
var _quiet := 0.0                 ## сколько никто никого не бил
var _shield_need := 0.0
var _pending_dash := Vector3.ZERO
var _press_shield := false
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.randomize()
	_noise.seed = _rng.randi()
	_noise.frequency = 1.0
	for i in LOG: _log.append(Seen.new())
	_seen = _log[0]
	mage.bolt_fired.connect(func(_p: Projectile) -> void: _shots -= 1)
	mage.hurt.connect(_on_hurt)
	mage.cast_broken.connect(func(_a: int) -> void: _end_plan(_rng.randf_range(0.1, 0.35)))
	mage.died.connect(func(_h: Hit) -> void: plan = Plan.NONE)

func fight(target: Mage, level: AILevel) -> void:
	foe = target
	lvl = level
	mage.potions_max = level.potions
	if not foe.hurt.is_connected(_on_foe_hurt):
		foe.hurt.connect(_on_foe_hurt)
		foe.shield_broken.connect(func(_h: Hit) -> void: _boost_until = _now + 1.6)

func restart() -> void:
	plan = Plan.NONE; _gap = _rng.randf_range(0.3, 0.9); _threats.clear(); _boost_until = 0.0; _quiet = 0.0; _lost = 0.0
	_aim = foe.global_position; _last_pos = foe.global_position; _pending_dash = Vector3.ZERO; _press_shield = false; _shield_need = 0.0
	_strafe = 1.0 if _rng.randf() < 0.5 else -1.0
	for s in _log: _snap(s)
	for p: int in [Plan.BOLTS, Plan.FIREBALL, Plan.FLAME, Plan.PILLAR, Plan.MELEE]: _style[p] = _rng.randf_range(0.72, 1.35)
	_guard = clampf(lvl.shield_skill * _rng.randf_range(0.6, 1.7), 0.0, 0.95)

func _on_hurt(h: Hit, _d: float) -> void:
	if h.kind != Hit.Kind.BURN: _quiet = 0.0
func _on_foe_hurt(h: Hit, _d: float) -> void:
	if h.kind == Hit.Kind.BURN: return
	_quiet = 0.0
	if h.stagger > 0.25: _boost_until = _now + 1.1

# ================================================================ главный цикл
func think(it: Intent, dt: float) -> void:
	_now += dt
	_dt = dt
	if foe == null or not foe.alive():
		it.aim = _aim
		it.ground = _aim
		return
	_quiet += dt
	_observe(dt)
	_notice()
	_tick_mood(dt)
	plan_time += dt
	_gap -= dt
	if plan == Plan.NONE and _gap <= 0.0 and (mage.act == Mage.Act.NONE): _choose()
	_steer_in -= dt
	if _steer_in <= 0.0:
		_steer_in = 0.05
		_move = _steer()
	it.move = Vector2(_move.x, _move.z)
	_dodge(it)
	_do_plan(it)
	_take_aim(it, dt)

# ================================================================ 1. глаза
func _snap(s: Seen) -> void:
	s.t = _now; s.pos = foe.global_position; s.vel = foe.velocity; s.act = foe.act; s.act_time = foe.act_time
	s.charge = foe.charge; s.yaw = foe.yaw; s.mana = foe.mana; s.hp = foe.hp; s.shield = foe.shield
	s.los = not Combat.wall_between(mage, mage.chest(), foe.chest())

func _observe(dt: float) -> void:
	_log_i = (_log_i + 1) % LOG
	_snap(_log[_log_i])
	var ticks := clampi(roundi(lvl.reaction / dt), 1, LOG - 1)
	_seen = _log[(_log_i - ticks + LOG) % LOG]
	if _seen.los:
		_lost = 0.0
		_last_pos = _seen.pos + _seen.vel.limit_length(Balance.SPEED) * lvl.reaction * 0.7
	else:
		_lost += dt

func _foe_dist() -> float: return _flat(_last_pos - mage.global_position).length()
func _flat(v: Vector3) -> Vector3: return Vector3(v.x, 0, v.z)
## Случай, который бывает примерно столько раз в секунду. От частоты тиков не зависит.
func _chance(per_second: float) -> bool: return _rng.randf() < per_second * _dt
func _foe_busy() -> bool:
	return _seen.los and (_seen.act == Mage.Act.CHARGE or _seen.act == Mage.Act.PILLAR or _seen.act == Mage.Act.DRINK)

# ================================================================ 2. замечаем опасность
func _notice() -> void:
	for id: int in _threats.keys():
		if not is_instance_valid((_threats[id] as Threat).node): _threats.erase(id)
	for p in get_tree().get_nodes_in_group("projectiles"):
		var pr := p as Projectile
		if pr.source == mage or _threats.has(pr.get_instance_id()): continue
		if Combat.wall_between(mage, mage.chest(), pr.global_position): continue
		var t := Threat.new()
		t.node = pr
		t.big = pr.kind == Projectile.Kind.FIREBALL
		# замах фаербола маг видел заранее, поэтому к броску готов
		var k := 0.55 if t.big else 1.0
		t.notice_at = _now + lvl.reaction * k * _rng.randf_range(0.8, 1.3)
		var load := 0.08 * _threats.size() + (0.15 if mage.is_casting() else 0.0)
		t.react = _rng.randf() < (lvl.dodge_big if t.big else lvl.dodge_bolt) - load
		if not t.react: t.notice_at += _rng.randf_range(0.18, 0.4)
		_threats[pr.get_instance_id()] = t
	for p in get_tree().get_nodes_in_group("pillars"):
		if _threats.has(p.get_instance_id()): continue
		var t := Threat.new()
		t.node = p
		t.big = true
		t.notice_at = _now + (0.0 if (p as FirePillar).source == mage else lvl.reaction * _rng.randf_range(0.7, 1.25))
		if _rng.randf() > lvl.dodge_big: t.notice_at += _rng.randf_range(0.2, 0.4)
		_threats[p.get_instance_id()] = t

func _tick_mood(dt: float) -> void:
	_mood_for -= dt
	if _mood_for <= 0.0:
		_mood_for = _rng.randf_range(3.0, 7.0)
		_mood = clampf(lvl.aggression + _rng.randf_range(-0.55, 0.5), 0.0, 1.0)
		if mage.hp < 35.0: _mood *= 0.6
	_strafe_for -= dt
	if _strafe_for <= 0.0:
		_strafe_for = _rng.randf_range(0.6, 2.2)
		if _rng.randf() < 0.65: _strafe = -_strafe
		if _rng.randf() < 0.12: _strafe *= 0.2
		else: _strafe = signf(_strafe)

# ================================================================ 3. что делать
## Сколько маны нужно, чтобы план имел смысл.
func _price(p: Plan) -> float:
	match p:
		Plan.FIREBALL: return 58.0
		Plan.FLAME: return 48.0
		Plan.PILLAR: return 32.0
		Plan.BOLTS: return 22.0
	return 0.0

func _choose() -> void:
	var d := _foe_dist()
	var m := mage.mana
	var los := _seen.los
	var fresh := _lost < 1.3
	var boost := 1.0 if _now < _boost_until else 0.0
	var push := _mood + clampf((_quiet - 6.0) * 0.08, 0.0, 0.6)
	var busy := 1.0 if _foe_busy() else 0.0
	var under_fire := 1.0 if _incoming() > 0 else 0.0
	var foe_dry := 1.0 if _seen.mana < 25.0 else 0.0
	var foe_slow := 1.0 if _seen.act in [Mage.Act.CHARGE, Mage.Act.DRINK, Mage.Act.FLAME, Mage.Act.PILLAR, Mage.Act.STAGGER] else 0.0
	var foe_shield := 1.0 if _seen.shield else 0.0
	var u := {}
	if los:
		u[Plan.BOLTS] = (0.34 if d < 14.0 else 0.2) + 0.12 * push + busy * 0.6 * lvl.punish + foe_dry * 0.15 - foe_shield * 0.15 + boost * 0.1
	if fresh:
		u[Plan.FIREBALL] = (0.50 if d > 4.5 else 0.12) + 0.10 * push + foe_shield * 0.30 + foe_dry * 0.22 * lvl.punish + boost * 0.40 + (0.12 if not los else 0.0) - under_fire * (0.0 if mage.shield else 0.22) - busy * 0.2
		u[Plan.PILLAR] = (0.32 if d > 2.4 and d < 12.5 else 0.05) + foe_slow * 0.32 * lvl.punish + (0.35 if not los else 0.0) + foe_shield * 0.08
		var cornered := 0.2 if _flat(_last_pos).length() > 10.8 else 0.0
		u[Plan.FLAME] = ((0.62 if d < 5.2 else 0.36) if d < 9.0 and los else 0.0) * (0.45 + 0.85 * push) + cornered + boost * 0.25 + foe_shield * 0.22
		u[Plan.MELEE] = (0.85 if d < 2.2 else (0.36 if d < 7.0 else 0.08)) * (0.4 + 0.8 * push) + busy * 0.55 * lvl.punish * (1.0 if d < 3.0 or d < 7.0 and mage.dash_charges >= 1.0 else 0.0) + (0.30 if m < 24.0 and foe_dry > 0.0 else 0.0) - (0.5 if _seen.act == Mage.Act.FLAME and d > 2.5 else 0.0)
	if mage.hp < 58.0 and mage.potions > 0:
		var safe := d > 7.5 or not los or _seen.mana < 14.0 or boost > 0.0
		u[Plan.DRINK] = (0.45 + (1.0 - mage.hp / 58.0) * 1.1) * (1.2 if safe else 0.75)
	if mage.hp < 35.0: u[Plan.RECOVER] = 0.35
	for k: int in _style:
		if u.has(k): u[k] *= _style[k]
	var best := -9.0
	var pick := Plan.RECOVER
	for k: int in u:
		var s: float = u[k] * _rng.randf_range(0.7, 1.35)
		# мало маны: большой скилл можно подождать, но чем дольше ждать, тем менее он привлекателен
		var wait := maxf(0.0, _price(k as Plan) - m) / Balance.MANA_REGEN
		s *= 1.0 - 0.11 * wait
		if s > best: best = s; pick = k as Plan
	_save_for = Plan.NONE
	if _price(pick) > m:
		_save_for = pick
		_begin(Plan.RECOVER)
	else:
		_begin(pick)

func _begin(p: Plan) -> void:
	plan = p
	plan_time = 0.0
	_lead = clampf(lvl.lead + _rng.randf_range(-0.35, 0.2), 0.0, 1.1)
	match p:
		Plan.BOLTS: _shots = _rng.randi_range(1, 3) + int(_mood * 2.0) + (1 if _foe_busy() else 0)
		Plan.FIREBALL:
			var most := clampf((mage.mana - 12.0) / 42.0, 0.3, 1.0)
			_want_charge = most if (_seen.shield or _now < _boost_until + 0.5) else minf(most, _rng.randf_range(0.55, 1.15))
			_feinting = _rng.randf() < lvl.feint and mage.dash_charges >= 2.0
			# под щитом заряжать спокойнее: слабые удары не собьют каст
			if mage.mana > 62.0 and _seen.los and _foe_dist() < 12.0 and _rng.randf() < _guard * 0.85: _raise_shield(_rng.randf_range(1.6, 2.4))
		Plan.FLAME:
			_flame_for = _rng.randf_range(0.7, 1.6)
			if mage.mana > 70.0 and _foe_dist() > 4.5 and _rng.randf() < _guard * 0.6: _raise_shield(_rng.randf_range(0.8, 1.5))
		Plan.MELEE:
			_melee_left = 3 if _rng.randf() < 0.75 else 2
			if mage.mana > 38.0 and _foe_dist() > 3.5 and _rng.randf() < _guard * 0.7: _raise_shield(_rng.randf_range(0.8, 1.4))
		Plan.DRINK:
			# глоток длинный, под щитом его не собьют
			if mage.mana > 30.0 and _seen.los and _rng.randf() < _guard: _raise_shield(1.9)
		Plan.RECOVER: _flame_for = _rng.randf_range(0.7, 1.6)

func _raise_shield(sec: float) -> void:
	_shield_need = maxf(_shield_need, _now + sec)
	_press_shield = true

func _end_plan(gap := -1.0) -> void:
	plan = Plan.NONE
	_gap = gap if gap >= 0.0 else lvl.gap * _rng.randf_range(0.4, 1.4) * lerpf(1.3, 0.6, _mood)
	if _now < _boost_until: _gap *= 0.3

func _do_plan(it: Intent) -> void:
	var d := _foe_dist()
	var los := _seen.los
	match plan:
		Plan.BOLTS:
			if _shots <= 0 or mage.mana < Balance.BOLT_COST or plan_time > 3.5: _end_plan()
			elif _lost > 0.35: _end_plan(0.15)
			elif d < 1.9 and _chance(6.0): _begin(Plan.MELEE)
			else: it.bolt = los and _aim_ok(9.0)
		Plan.FIREBALL:
			if mage.act != Mage.Act.CHARGE and plan_time > 0.35: _end_plan(); return
			it.fireball = true
			var c := mage.charge
			if _feinting and c > 0.22:
				_pending_dash = _side_dash()
				_feinting = false
				_end_plan(0.05)
				return
			if d < 2.6 and c > 0.1: it.fireball = false                      # подошёл вплотную: бросаем что есть
			elif c >= _want_charge and los and _aim_ok(6.0 + (plan_time - 1.5) * 4.0): it.fireball = false
			elif c >= _want_charge and plan_time > 3.4: it.fireball = false
			elif _seen.act == Mage.Act.STAGGER and c > 0.45 and los: it.fireball = false
			if not it.fireball and mage.act_time >= Balance.FIREBALL_MIN: _end_plan()
		Plan.FLAME:
			if d > Balance.FLAME_RANGE + 0.8 and plan_time > 0.5 or plan_time > _flame_for + 0.3 or mage.mana < 5.0 or _lost > 0.25: _end_plan()
			elif mage.act != Mage.Act.FLAME and plan_time > 0.7: _end_plan()
			else: it.flame = mage.act == Mage.Act.FLAME or (d < Balance.FLAME_RANGE - 0.4 and _aim_ok(20.0))
			if plan == Plan.FLAME and _seen.los and d < Balance.FLAME_RANGE - 0.5 and mage.mana > 25.0 and plan_time > _flame_for and _chance(1.2): _flame_for += 0.4
		Plan.PILLAR:
			if plan_time < 0.1: it.pillar = true
			elif mage.act != Mage.Act.PILLAR and plan_time > 0.2: _boost_until = maxf(_boost_until, _now + 0.5); _end_plan(0.08)
		Plan.MELEE:
			if d < 1.75:
				it.punch = mage.act != Mage.Act.PUNCH or mage.act_time > 0.16
				if mage.act == Mage.Act.PUNCH and mage.punch_index == 2 or _melee_left <= 0: _end_plan(0.12)
			elif d > 3.0 and d < 6.5 and mage.dash_charges >= 1.0 and los and (_foe_busy() or _chance(0.5 + _mood)):
				_pending_dash = _flat(_last_pos - mage.global_position).normalized()
			if plan_time > 1.9 or _lost > 0.5: _end_plan()
		Plan.DRINK:
			var safe := (d > 6.5 or not los or _seen.mana < 14.0 or _seen.act == Mage.Act.STAGGER) and _incoming() == 0
			if mage.act == Mage.Act.DRINK: pass
			elif plan_time > 2.6 or mage.potions <= 0: _end_plan(0.1)
			elif safe or plan_time > 1.4: it.potion = true
			if mage.act == Mage.Act.NONE and plan_time > 0.4 and mage.hp > 75.0: _end_plan(0.1)
		Plan.RECOVER:
			if _save_for != Plan.NONE and mage.mana >= _price(_save_for):
				var next := _save_for
				_save_for = Plan.NONE
				if _lost < 0.6 or next == Plan.PILLAR: _begin(next)
				else: _end_plan(0.05)
			elif mage.mana > 72.0 or plan_time > _flame_for + 3.2: _end_plan(0.05)
			elif _foe_busy() and mage.mana > 18.0 and _chance(lvl.punish * 3.0): _begin(Plan.BOLTS)
			elif d < 2.0 and _chance(3.6): _begin(Plan.MELEE)
	# щит: держим, пока по нам стреляют
	var want := _shield_need > _now
	var volley := _incoming()
	if volley > 0 and not want and mage.mana > 34.0 and _chance(_guard * (7.0 if mage.act == Mage.Act.CHARGE or mage.act == Mage.Act.DRINK else 4.0) * volley):
		_shield_need = _now + _rng.randf_range(1.0, 2.2)
		want = true
	if mage.shield and volley > 0 and mage.mana > 22.0: _shield_need = maxf(_shield_need, _now + 0.5); want = true
	if mage.mana < 16.0: want = false
	if _press_shield or (mage.shield and not want):
		if mage.shield != want: it.shield = true
		_press_shield = false
	elif want and not mage.shield and mage.mana > 26.0: it.shield = true

# ================================================================ 4. куда шагнуть
func _want_dist() -> float:
	match plan:
		Plan.MELEE: return 0.9
		Plan.FLAME: return 3.4
		Plan.FIREBALL: return 9.0
		Plan.PILLAR: return 8.0
		Plan.BOLTS: return lerpf(10.0, 6.2, _mood)
		Plan.DRINK: return 12.0
		Plan.RECOVER: return 11.5 if mage.hp < 40.0 or _save_for == Plan.NONE else (5.5 if _save_for == Plan.FLAME else lerpf(10.0, 7.0, _mood))
	return lerpf(10.0, 5.0, _mood)

func _steer() -> Vector3:
	var me := mage.global_position
	var foe_at := _last_pos
	var to := _flat(foe_at - me)
	var d := maxf(to.length(), 0.01)
	var fwd := to / d
	var tan := Vector3(-fwd.z, 0, fwd.x) * _strafe
	var want := _want_dist()
	var speed := Balance.SPEED * maxf(mage.move_mult(), 0.2)
	var hide: bool = (plan == Plan.DRINK or plan == Plan.RECOVER and mage.hp < 45.0) or (_seen.act == Mage.Act.CHARGE and _seen.charge > 0.35 and lvl.cover > 0.3 and plan != Plan.MELEE)
	var hide_at := _cover_spot() if hide and _rng.randf() < 0.3 + lvl.cover else Vector3.INF
	var w_strafe := 0.9
	if plan == Plan.MELEE: w_strafe = 0.15 + (0.5 if d > 3.0 else 0.0)
	elif plan == Plan.FLAME: w_strafe = 0.35
	elif plan == Plan.RECOVER: w_strafe = 0.6
	var best := -1e9
	var out := Vector3.ZERO
	for i in DIRS + 1:
		var dir := Vector3.ZERO
		if i < DIRS:
			var a := TAU * i / DIRS
			dir = Vector3(sin(a), 0, cos(a))
		var p := me + dir * speed * 0.6
		var s := 0.0
		# дистанция до врага
		var dist := _flat(foe_at - p).length()
		s -= maxf(0.0, absf(dist - want) - (0.2 if plan == Plan.MELEE else 0.9)) * (1.6 if plan == Plan.MELEE else 0.75)
		s += dir.dot(tan) * w_strafe
		s += dir.dot(_move) * 0.35
		if i == DIRS: s -= 0.35                                       # стоять на месте человеку скучно
		# стены и край
		if i < DIRS:
			var free := Combat.free_distance(mage, mage.chest(), dir, 1.7)
			if free < 1.7: s -= (1.7 - free) * 1.8
		s -= maxf(0.0, _flat(p).length() - 11.6) * 1.4
		if stay_in_view: s -= maxf(0.0, p.z - foe_at.z - 5.6) * 1.5
		# укрытие
		if hide_at != Vector3.INF:
			s -= _flat(hide_at - p).length() * 0.9
		elif plan == Plan.BOLTS or plan == Plan.FIREBALL and mage.charge > _want_charge * 0.75 or _lost > 0.8:
			if Combat.wall_between(mage, p + Vector3.UP, foe_at + Vector3.UP): s -= 1.1
		s -= _danger(p, dir * speed) * 1.0
		s += _rng.randf() * 0.12
		if s > best: best = s; out = dir
	return out

## Насколько опасно идти с такой скоростью: снаряды, метки, струя огня.
func _danger(p: Vector3, vel: Vector3) -> float:
	var me := mage.global_position
	var sum := 0.0
	for id: int in _threats:
		var t: Threat = _threats[id]
		if _now < t.notice_at or not is_instance_valid(t.node): continue
		if t.node is Projectile:
			sum += _projectile_danger(t.node as Projectile, me, vel)
		else:
			var z := t.node as FirePillar
			if z.fired and not z.burning(): continue
			var when := clampf(z.time_to_burst(), 0.15, 0.7)
			var at := me + vel * when
			var r := Balance.PILLAR_RADIUS + 0.65
			var dist := _flat(at - z.global_position).length()
			if dist < r: sum += (3.0 if z.fired else 6.0) * (1.0 - dist / r) + 1.0
	if _seen.los and _seen.act == Mage.Act.FLAME:
		var off := _flat(p - _seen.pos)
		if off.length() < Balance.FLAME_RANGE + 1.0:
			var ang := rad_to_deg(Vector3(sin(_seen.yaw), 0, cos(_seen.yaw)).angle_to(off))
			if ang < 34.0: sum += (1.0 - ang / 34.0) * 3.0 + maxf(0.0, Balance.FLAME_RANGE + 1.0 - off.length()) * 0.25
	return sum

func _projectile_danger(pr: Projectile, me: Vector3, vel: Vector3) -> float:
	var rel := _flat(me - pr.global_position)
	var w := vel - _flat(pr.vel)
	var t := clampf(-rel.dot(w) / maxf(w.length_squared(), 0.01), 0.0, 1.3)
	if rel.dot(_flat(pr.vel)) < -0.5: return 0.0                      # уже пролетел
	var dist := (rel + w * t).length()
	if pr.kind == Projectile.Kind.BOLT:
		var r := pr.radius + mage.hit_radius() + 0.30
		return 2.6 * (1.0 - dist / r) + 0.4 if dist < r else 0.0
	var blast := Balance.fireball_blast(pr.charge) * 0.8 + 0.5
	return (3.0 + 6.0 * pr.charge) * (1.0 - dist / blast) + 0.6 if dist < blast else 0.0

func _incoming() -> int:
	var n := 0
	for id: int in _threats:
		var t: Threat = _threats[id]
		if _now >= t.notice_at and is_instance_valid(t.node) and t.node is Projectile:
			if _projectile_danger(t.node as Projectile, mage.global_position, Vector3.ZERO) > 0.0: n += 1
	return n

func _cover_spot() -> Vector3:
	var best := Vector3.INF
	var bd := 7.5
	for c in covers:
		var at := Vector3(c.x, 0, c.z)
		var away := _flat(at - _last_pos).normalized()
		var spot := at + away * (c.y + 0.95)
		if _flat(spot).length() > 12.6: continue
		var dist := _flat(spot - mage.global_position).length()
		if _flat(spot - _last_pos).length() < 4.0: continue
		if dist < bd: bd = dist; best = spot
	return best

# ================================================================ 5. увернуться
func _dodge(it: Intent) -> void:
	if _pending_dash != Vector3.ZERO:
		it.move = Vector2(_pending_dash.x, _pending_dash.z)
		it.dash = true
		_pending_dash = Vector3.ZERO
		return
	if mage.act == Mage.Act.STAGGER or mage.act == Mage.Act.DASH: return
	var speed := Balance.SPEED * maxf(mage.move_mult(), 0.2)
	for id: int in _threats:
		var t: Threat = _threats[id]
		if t.dash_checked or _now < t.notice_at or not is_instance_valid(t.node): continue
		if t.node is Projectile:
			var pr := t.node as Projectile
			var eta := _flat(pr.global_position - mage.global_position).length() / pr.vel.length()
			if eta > (0.62 if t.big else 0.36): continue
			t.dash_checked = true
			if _projectile_danger(pr, mage.global_position, _move * speed) <= 0.0: continue   # шагом уйдём
			if not t.react: continue
			var can_shield := mage.mana > 34.0 and not mage.shield
			if mage.shield and not t.big: _shield_need = _now + 0.9; continue
			if not t.big and can_shield and _rng.randf() < _guard:
				_shield_need = _now + _rng.randf_range(1.0, 2.0)
				_press_shield = true
				continue
			# слабый снаряд во время большого каста терпеть нельзя, но и каст бросать жалко
			if mage.dash_charges >= (1.0 if t.big or mage.hp < 45.0 else 2.0):
				var c := pr.charge if t.big else 0.0
				if mage.act == Mage.Act.CHARGE and mage.charge > 0.6 and c < 0.4: continue
				_dash_from(it, pr)
				return
			elif t.big and can_shield and pr.charge < 0.55: _shield_need = _now + 0.6; _press_shield = true
		else:
			var z := t.node as FirePillar
			if z.fired: t.dash_checked = true; continue
			var left := z.time_to_burst()
			if left > 0.34: continue
			t.dash_checked = true
			var at := mage.global_position + _move * speed * left
			if _flat(at - z.global_position).length() < Balance.PILLAR_RADIUS + 0.35 and mage.dash_charges >= 1.0:
				var out := _flat(mage.global_position - z.global_position)
				if out.length() < 0.2: out = _side_dash()
				_go_dash(it, _open_dir(out.normalized()))
				return
	# струя огня вблизи
	if _seen.los and _seen.act == Mage.Act.FLAME and mage.act != Mage.Act.FLAME and mage.dash_charges >= 1.0 and _chance(3.0 * lvl.dodge_big):
		if _danger(mage.global_position, _move * speed) > 1.4 and _foe_dist() < Balance.FLAME_RANGE: _go_dash(it, _side_dash())

func _dash_from(it: Intent, pr: Projectile) -> void:
	var side := Vector3(-pr.vel.z, 0, pr.vel.x).normalized()
	if side.dot(_flat(mage.global_position - pr.global_position)) < 0.0: side = -side
	if absf(side.dot(_flat(mage.global_position - pr.global_position))) < 0.15 and _rng.randf() < 0.5: side = -side
	_go_dash(it, _open_dir((side + _move * 0.35).normalized()))

func _go_dash(it: Intent, dir: Vector3) -> void:
	if plan == Plan.FIREBALL or plan == Plan.PILLAR or plan == Plan.DRINK: _end_plan(0.1)
	it.move = Vector2(dir.x, dir.z)
	it.dash = true

func _side_dash() -> Vector3:
	var f := _flat(_last_pos - mage.global_position).normalized()
	return _open_dir(Vector3(-f.z, 0, f.x) * (1.0 if _rng.randf() < 0.5 else -1.0))

## Если туда нельзя (стена), берём ближайшее свободное направление.
func _open_dir(dir: Vector3) -> Vector3:
	for a: float in [0.0, 0.5, -0.5, 1.0, -1.0, PI, 2.0, -2.0]:
		var v := dir.rotated(Vector3.UP, a)
		if Combat.free_distance(mage, mage.chest(), v, 3.4) > 3.0 and _flat(mage.global_position + v * 3.6).length() < 12.9: return v
	return dir

# ================================================================ прицел
func _take_aim(it: Intent, dt: float) -> void:
	var d := _foe_dist()
	var vel := _flat(_seen.vel).limit_length(Balance.SPEED) if _seen.los else Vector3.ZERO
	var fly := 0.0
	match plan:
		Plan.BOLTS: fly = d / Balance.BOLT_SPEED + Balance.BOLT_WINDUP
		Plan.FIREBALL: fly = d / Balance.fireball_speed(mage.charge)
		Plan.PILLAR: fly = Balance.PILLAR_DELAY + maxf(0.0, Balance.PILLAR_CAST - mage.act_time) * 0.8
	var target := _last_pos + vel * fly * _lead
	if plan == Plan.PILLAR and vel.length() > 2.0: target = _last_pos + vel * fly * minf(_lead, 0.85)
	target = Combat.clamp_to_arena(target)
	_aim = _aim.lerp(target, 1.0 - exp(-lvl.aim_speed * dt))
	var err := deg_to_rad(lvl.aim_error) * _noise.get_noise_1d(_now * 1.7) * 2.2 * (0.6 + 0.4 * vel.length() / Balance.SPEED)
	var from := mage.global_position
	var aimed := from + (_aim - from).rotated(Vector3.UP, err)
	it.aim = aimed + Vector3.UP * Balance.CHEST
	it.ground = aimed

func _aim_ok(deg: float) -> bool:
	var to := _flat(_aim - mage.global_position)
	return to.length() < 0.3 or rad_to_deg(mage.facing().angle_to(to)) < deg

func _ramp(x: float, a: float, b: float) -> float:
	return clampf((x - a) / (b - a), 0.0, 1.0)
