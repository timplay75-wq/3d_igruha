class_name Mage
extends CharacterBody3D
## Маг: тело, мана, касты, рывок, кулаки, зелья, щит. Одинаковый для игрока и врага.
## Картинка и звук живут отдельно (MageVisual) и только слушают сигналы.

enum Act { NONE, BOLT, CHARGE, FLAME, PILLAR, PUNCH, DRINK, DASH, STAGGER, DEAD, BLADE, GUST, VORTEX, SWEEP, RIFT, WAVE, DRILL }
enum Skill { BOLT, FIREBALL, FLAME, PILLAR, SHIELD, BLADE, GUST, VORTEX, SWEEP, RIFT, WAVE, DRILL }

signal act_started(a: Act)
signal cast_broken(a: Act)            ## каст сбили ударом
signal hurt(hit: Hit, dealt: float)
signal shield_raised
signal shield_dropped
signal shield_hit(hit: Hit)
signal shield_broken(hit: Hit)
signal bolt_fired(p: Projectile)
signal fireball_thrown(p: Projectile)
signal pillar_placed(p: FirePillar)
signal blade_fired(p: Projectile)       ## и разрез, и волна, и сверло
signal swept(got: Array[Mage], lit: bool) ## взмах прошёл
signal rift_placed(r: Rift)
signal gusted(waves: Array[Vector3])  ## откуда порыв погнал волну огня
signal vortex_placed(v: Vortex)
signal punch_swung(index: int)
signal punch_landed(target: Mage, index: int)
signal dashed(dir: Vector3)
signal slammed(at: Vector3, n: Vector3)   ## отбросило в камень
signal stood(dir: Vector3)             ## упёрся, и порыв его не швырнул
signal healed(amount: float)
signal died(hit: Hit)
signal no_mana(skill: Skill)
signal slowed                        ## три снаряда подряд, ноги вязнут
signal backfired(power: float)       ## сбитый заряд взорвался в руках

@export var is_player := false

var brain: Brain
var control := false                  ## false: стоит и ждёт (до начала боя, на паузе между боями)
var intent := Intent.new()
var endless_hp := false               ## тренировка: не умирает и быстро лечится сам
var endless_mana := false

var hp := Balance.HP
var mana := Balance.MANA
var potions := Balance.POTIONS
var potions_max := Balance.POTIONS
var dash_charges := float(Balance.DASH_CHARGES)
var swift := 1.0                      ## во сколько раз быстрее ходит
var dash_back := 1.0                  ## и во сколько раз быстрее возвращается рывок
var shield := false
var burn_left := 0.0
var slow_left := 0.0

var act := Act.NONE
var act_time := 0.0
var charge := 0.0                     ## заряд фаербола или раскрутка сверла, 0..1
var flaming := false                  ## струя огнемёта сейчас бьёт
var flame_reach := 0.0                ## докуда струя достаёт (стена может быть ближе)
var pillar_point := Vector3.ZERO
var rift_point := Vector3.ZERO
var punch_index := 0
var yaw := 0.0                        ## куда смотрит, радианы; 0 = к камере (+Z)
var clock := 0.0

var _walk := Vector3.ZERO
var _push := Vector3.ZERO
var _pushed_by: Mage                  ## кто сейчас швырнул: удар о стену на его счету
var _braced_until := 0.0              ## после удара о камень упирается
var _dash_dir := Vector3.ZERO
var _stagger := 0.0
var _bolt_ready := 0.0                ## и снаряд, и разрез: быстрые броски идут в одном темпе
var _struck := false                  ## порыв или взмах уже ударил
var _blown: Array[Node] = []          ## что этот порыв уже подхватил
var _hands_free_at := 0.0
var _punch_chain := 0.0
var _punch_done := false
var _healed := false
var _flame_tick := 0.0
var _burn_tick := 0.0
var _burn_src: Mage
var _no_mana_at := -9.0
var _bolts_in := 0                    ## сколько снарядов подряд поймал
var _bolts_until := 0.0
var _hurt_at := -9.0
var _held := {bolt = false, fireball = false, flame = false, pillar = false, punch = false, blade = false, gust = false, vortex = false, sweep = false, rift = false, wave = false, drill = false}
var _buf := {bolt = 0.0, fireball = 0.0, flame = 0.0, pillar = 0.0, punch = 0.0, blade = 0.0, gust = 0.0, vortex = 0.0, sweep = 0.0, rift = 0.0, wave = 0.0, drill = 0.0, dash = 0.0, shield = 0.0, potion = 0.0}

func _ready() -> void:
	add_to_group("mages")
	collision_layer = Combat.LAYER_MAGE
	collision_mask = Combat.LAYER_WORLD | Combat.LAYER_MAGE
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING

func set_brain(b: Brain) -> void:
	if brain: brain.queue_free()
	brain = b
	b.mage = self
	add_child(b)

func reset(at: Vector3, look: Vector3) -> void:
	hp = Balance.HP; mana = Balance.MANA; potions = potions_max
	dash_charges = Balance.DASH_CHARGES; burn_left = 0.0; charge = 0.0; slow_left = 0.0; _bolts_in = 0
	_walk = Vector3.ZERO; _push = Vector3.ZERO; velocity = Vector3.ZERO; _braced_until = 0.0; _bolt_ready = 0.0; _hands_free_at = 0.0; _punch_chain = 0.0
	for k: String in _buf: _buf[k] = 0.0
	if shield: _drop_shield()
	flaming = false
	global_position = at
	yaw = atan2(look.x - at.x, look.z - at.z)
	_set_act(Act.NONE)
	reset_physics_interpolation()

# ------------------------------------------------------------ полезное снаружи
func alive() -> bool: return act != Act.DEAD
func visual() -> MageVisual: return get_node_or_null("Visual") as MageVisual
func facing() -> Vector3: return Vector3(sin(yaw), 0, cos(yaw))
func chest() -> Vector3: return global_position + Vector3.UP * Balance.CHEST
func muzzle() -> Vector3: return chest() + facing() * 0.62
func hit_radius() -> float: return Balance.SHIELD_RADIUS if shield else Balance.BODY_RADIUS
func is_casting() -> bool:
	return act == Act.CHARGE or act == Act.PILLAR or act == Act.FLAME or act == Act.DRINK or act == Act.BOLT or act == Act.BLADE or act >= Act.GUST
func skill_cost(s: Skill) -> float:
	match s:
		Skill.BOLT: return Balance.BOLT_COST
		Skill.FIREBALL: return Balance.FIREBALL_COST_START
		Skill.FLAME: return Balance.FLAME_START
		Skill.PILLAR: return Balance.PILLAR_COST
		Skill.BLADE: return Balance.BLADE_COST
		Skill.GUST: return Balance.GUST_COST
		Skill.VORTEX: return Balance.VORTEX_COST
		Skill.SWEEP: return Balance.SWEEP_COST
		Skill.RIFT: return Balance.RIFT_COST
		Skill.WAVE: return Balance.WAVE_COST
		Skill.DRILL: return Balance.DRILL_COST_START
	return Balance.SHIELD_RAISE

# ------------------------------------------------------------ тик
func _physics_process(dt: float) -> void:
	clock += dt
	if act == Act.DEAD:
		_walk = Vector3.ZERO
		_slide(dt)
		return
	intent.clear()
	if control and brain: brain.think(intent, dt)
	_read_presses(dt)
	_turn(dt)
	_upkeep(dt)
	if act == Act.DEAD: return
	act_time += dt
	_run_act(dt)
	_try_start()
	_slide(dt)

func _read_presses(dt: float) -> void:
	for k: String in _buf: _buf[k] = maxf(0.0, _buf[k] - dt)
	for k: String in _held:
		var now: bool = intent.get(k)
		if now and not _held[k]: _buf[k] = Balance.INPUT_BUFFER
		_held[k] = now
	if intent.dash: _buf.dash = Balance.INPUT_BUFFER
	if intent.shield: _buf.shield = Balance.INPUT_BUFFER
	if intent.potion: _buf.potion = Balance.INPUT_BUFFER

func _turn(dt: float) -> void:
	if not control or act == Act.STAGGER or act == Act.DASH: return
	var to := intent.aim - global_position
	to.y = 0
	if to.length() < 0.25: return
	var want := atan2(to.x, to.z)
	if act == Act.FLAME:
		yaw = rotate_toward(yaw, want, deg_to_rad(Balance.FLAME_TURN) * dt)
	else:
		yaw = rotate_toward(yaw, want, 22.0 * dt)

func _upkeep(dt: float) -> void:
	mana = Balance.MANA if endless_mana else minf(Balance.MANA, mana + Balance.MANA_REGEN * dt)
	if endless_hp and clock - _hurt_at > 1.5: hp = minf(Balance.HP, hp + 80.0 * dt)
	slow_left = maxf(0.0, slow_left - dt)
	dash_charges = minf(Balance.DASH_CHARGES, dash_charges + dt * dash_back / (Balance.DASH_RECHARGE if is_player else Balance.DASH_RECHARGE_FOE))
	_punch_chain = maxf(0.0, _punch_chain - dt)
	if shield:
		mana -= Balance.SHIELD_DRAIN * dt
		if mana <= 0.0: mana = 0.0; _drop_shield()
	if burn_left > 0.0:
		burn_left -= dt
		_burn_tick -= dt
		if _burn_tick <= 0.0:
			_burn_tick = 0.25
			var h := Hit.make(Hit.Kind.BURN, Balance.BURN_DPS * 0.25, _burn_src, chest())
			h.breaks_cast = false
			take_hit(h)

# ------------------------------------------------------------ действия
func _set_act(a: Act) -> void:
	if act == Act.FLAME and a != Act.FLAME: flaming = false
	act = a
	act_time = 0.0
	if a != Act.CHARGE and a != Act.DRILL: charge = 0.0
	if a != Act.NONE: act_started.emit(a)

func _try_start() -> void:
	if _buf.dash > 0.0 and act != Act.DASH and act != Act.STAGGER and dash_charges >= 1.0:
		_buf.dash = 0.0
		_start_dash()
		return
	if _buf.shield > 0.0 and act != Act.STAGGER and act != Act.DASH:
		_buf.shield = 0.0
		if shield: _drop_shield()
		elif mana >= Balance.SHIELD_RAISE + 2.0:
			mana -= Balance.SHIELD_RAISE
			shield = true
			shield_raised.emit()
		else: _lack(Skill.SHIELD)
	if act != Act.NONE or clock < _hands_free_at: return
	if _wants("punch"): _start_punch()
	elif _buf.potion > 0.0:
		_buf.potion = 0.0
		if potions > 0 and hp < Balance.HP: _healed = false; _set_act(Act.DRINK)
	elif _wants("pillar"):
		if _pay(Skill.PILLAR): _set_act(Act.PILLAR); _aim_pillar()
	elif _wants("fireball"):
		if _pay(Skill.FIREBALL): _set_act(Act.CHARGE)
	elif _wants("flame"):
		if mana >= Balance.FLAME_START * 2.0:
			mana -= Balance.FLAME_START
			_flame_tick = 0.0
			_set_act(Act.FLAME)
		else: _buf.flame = 0.0; _lack(Skill.FLAME)
	elif _wants("gust"):
		if _pay(Skill.GUST): _struck = false; _set_act(Act.GUST)
	elif _wants("vortex"):
		if _pay(Skill.VORTEX): _set_act(Act.VORTEX)
	elif _wants("drill"):
		if _pay(Skill.DRILL): charge = 0.0; _set_act(Act.DRILL)
	elif _wants("rift"):
		if _pay(Skill.RIFT): _set_act(Act.RIFT); _aim_rift()
	elif _wants("sweep") and clock >= _bolt_ready:
		if _pay(Skill.SWEEP): _struck = false; _set_act(Act.SWEEP)
	elif _wants("wave") and clock >= _bolt_ready:
		if _pay(Skill.WAVE): _set_act(Act.WAVE)
	elif _wants("blade") and clock >= _bolt_ready:
		if _pay(Skill.BLADE): _set_act(Act.BLADE)
	elif _wants("bolt") and clock >= _bolt_ready:
		if _pay(Skill.BOLT): _set_act(Act.BOLT)

func _wants(k: String) -> bool:
	return _held[k] or _buf[k] > 0.0

func _pay(s: Skill) -> bool:
	if mana >= skill_cost(s):
		mana -= skill_cost(s)
		return true
	_lack(s)
	return false

func _lack(s: Skill) -> void:
	if clock - _no_mana_at > 0.5:
		_no_mana_at = clock
		no_mana.emit(s)

func _run_act(dt: float) -> void:
	match act:
		Act.BOLT:
			if act_time >= Balance.BOLT_WINDUP:
				_buf.bolt = 0.0
				_bolt_ready = clock + Balance.BOLT_TIME - Balance.BOLT_WINDUP
				var p := Projectile.spawn(self, Projectile.Kind.BOLT, 0.0)
				_set_act(Act.NONE)
				bolt_fired.emit(p)
		Act.BLADE:
			if act_time >= Balance.BLADE_WINDUP:
				_buf.blade = 0.0
				_bolt_ready = clock + Balance.BLADE_TIME - Balance.BLADE_WINDUP
				var p := Projectile.spawn(self, Projectile.Kind.BLADE, 0.0)
				_set_act(Act.NONE)
				blade_fired.emit(p)
		Act.GUST:
			if not _struck and act_time >= Balance.GUST_WINDUP: _struck = true; _buf.gust = 0.0; _blow()
			elif _struck and act_time < Balance.GUST_WINDUP + Balance.GUST_LASTS: _sweep_air()
			if act_time >= Balance.GUST_TIME: _set_act(Act.NONE)
		Act.VORTEX:
			if act_time >= Balance.VORTEX_CAST:
				_buf.vortex = 0.0
				_hands_free_at = clock + Balance.VORTEX_RECOVER
				var v := Vortex.spawn(self, facing())
				_set_act(Act.NONE)
				vortex_placed.emit(v)
		Act.SWEEP:
			if not _struck and act_time >= Balance.SWEEP_WINDUP: _struck = true; _buf.sweep = 0.0; _sweep()
			if act_time >= Balance.SWEEP_TIME: _set_act(Act.NONE)
		Act.WAVE:
			if act_time >= Balance.WAVE_WINDUP:
				_buf.wave = 0.0
				_hands_free_at = clock + Balance.WAVE_RECOVER
				var p := Projectile.spawn(self, Projectile.Kind.WAVE, 0.0)
				_set_act(Act.NONE)
				blade_fired.emit(p)
		Act.RIFT:
			if act_time < Balance.RIFT_CAST: _aim_rift()
			elif rift_point != Vector3.INF:
				var r := Rift.spawn(self, rift_point)
				rift_point = Vector3.INF
				_buf.rift = 0.0
				rift_placed.emit(r)
			elif act_time >= Balance.RIFT_CAST + Balance.RIFT_RECOVER: _set_act(Act.NONE)
		Act.CHARGE, Act.DRILL: _run_charge(dt)
		Act.FLAME: _run_flame(dt)
		Act.PILLAR:
			if act_time < Balance.PILLAR_CAST: _aim_pillar()
			elif pillar_point != Vector3.INF:
				var p := FirePillar.spawn(self, pillar_point)
				pillar_point = Vector3.INF
				_buf.pillar = 0.0
				pillar_placed.emit(p)
			elif act_time >= Balance.PILLAR_CAST + Balance.PILLAR_RECOVER: _set_act(Act.NONE)
		Act.PUNCH:
			if not _punch_done and act_time >= Balance.PUNCH_HIT_AT: _punch_done = true; _land_punch()
			if act_time >= (Balance.PUNCH_LAST_TIME if punch_index == 2 else Balance.PUNCH_TIME):
				_punch_chain = 0.0 if punch_index == 2 else Balance.PUNCH_CHAIN
				_set_act(Act.NONE)
		Act.DRINK:
			if not _healed and act_time >= Balance.POTION_HEAL_AT:
				_healed = true
				potions -= 1
				var was := hp
				hp = minf(Balance.HP, hp + Balance.POTION_HEAL)
				healed.emit(hp - was)
			if act_time >= Balance.POTION_TIME: _set_act(Act.NONE)
		Act.DASH:
			if act_time >= Balance.DASH_TIME: _walk = _dash_dir * Balance.SPEED; _set_act(Act.NONE)
		Act.STAGGER:
			if act_time >= _stagger: _set_act(Act.NONE)

## Копит фаербол или раскручивает сверло: держишь кнопку, отпустил, полетело.
func _run_charge(dt: float) -> void:
	var drill := act == Act.DRILL
	if charge < 1.0:
		var step := minf(dt / (Balance.DRILL_CHARGE if drill else Balance.FIREBALL_CHARGE), 1.0 - charge)
		var cost := step * (Balance.DRILL_COST_FULL - Balance.DRILL_COST_START if drill else Balance.FIREBALL_COST_FULL - Balance.FIREBALL_COST_START)
		if mana >= cost: mana -= cost; charge += step
	else:
		mana = maxf(0.0, mana - Balance.FIREBALL_HOLD * dt)
	var let_go: bool = not _held["drill" if drill else "fireball"] or (charge >= 1.0 and mana <= 0.0)
	if act_time >= Balance.FIREBALL_MIN and let_go:
		var c := charge
		_buf["drill" if drill else "fireball"] = 0.0
		var p := Projectile.spawn(self, Projectile.Kind.DRILL if drill else Projectile.Kind.FIREBALL, c)
		_hands_free_at = clock + Balance.FIREBALL_RECOVER
		_set_act(Act.NONE)
		if drill: shove(-facing() * Balance.DRILL_RECOIL * c); blade_fired.emit(p)
		else: fireball_thrown.emit(p)

func _run_flame(dt: float) -> void:
	if act_time < Balance.FLAME_WINDUP: return
	if (not _held.flame and act_time > Balance.FLAME_WINDUP + 0.2) or mana <= 0.0 or not control:
		_buf.flame = 0.0
		_set_act(Act.NONE)
		return
	flaming = true
	mana = maxf(0.0, mana - Balance.FLAME_COST * dt)
	var from := chest()
	flame_reach = Combat.free_distance(self, from, facing(), Balance.FLAME_RANGE)
	_flame_tick -= dt
	if _flame_tick > 0.0: return
	_flame_tick += Balance.FLAME_TICK
	for v in Combat.vortexes(self):
		if _in_cone(v.global_position, v.radius() * 0.7, minf(Balance.FLAME_RANGE, flame_reach + 0.5), Balance.FLAME_ANGLE): v.feed(Balance.VORTEX_HEAT * Balance.FLAME_TICK)
	for m in Combat.mages(self):
		if m == self or not m.alive(): continue
		var to := m.chest() - from
		var d := to.length()
		if d - m.hit_radius() > Balance.FLAME_RANGE or d - m.hit_radius() > flame_reach + 0.5: continue
		var slack := rad_to_deg(atan2(m.hit_radius(), maxf(d, 0.3)))
		if rad_to_deg(facing().angle_to(to)) > Balance.FLAME_ANGLE + slack: continue
		if Combat.wall_between(self, from, m.chest()): continue
		var h := Hit.make(Hit.Kind.FLAME, Balance.FLAME_DPS * Balance.FLAME_TICK, self, m.chest() - to.normalized() * m.hit_radius())
		h.breaks_cast = false
		h.burns = true
		h.push = to.normalized() * 0.35
		m.take_hit(h)

## Достаёт ли до круга на земле струя или порыв.
func _in_cone(at: Vector3, r: float, far: float, deg: float) -> bool:
	var to := at - global_position
	to.y = 0
	var d := to.length()
	if d - r > far: return false
	if d < r: return true
	return rad_to_deg(facing().angle_to(to)) <= deg + rad_to_deg(asin(r / d)) and not Combat.wall_between(self, chest(), at + Vector3.UP * Balance.CHEST)

## Бьёт ли сейчас струя огнемёта в этот круг.
func in_flame(at: Vector3, r: float) -> bool: return flaming and _in_cone(at, r, flame_reach, Balance.FLAME_ANGLE)

## Порыв: отталкивает, разворачивает летящее, уносит вихрь, гонит волну с горящей земли.
func _blow() -> void:
	var waves: Array[Vector3] = []
	var hot := {}
	if Balance.WIND_FEEDS_FIRE:
		for p in get_tree().get_nodes_in_group("pillars"):
			var z := p as FirePillar
			if not z.burning() or not _in_cone(z.global_position, Balance.PILLAR_RADIUS, Balance.GUST_RANGE, Balance.GUST_ANGLE * 0.6): continue
			waves.append(z.global_position)
			z.fan()
			# волна идёт по ветру от огня: полоса шириной с сам огонь
			for m in Combat.mages(self):
				if m == self or not m.alive(): continue
				var off := m.global_position - z.global_position
				off.y = 0
				var along := off.dot(facing())
				var side := (off - facing() * along).length()
				if along < -Balance.PILLAR_RADIUS or along > Balance.PILLAR_RADIUS + Balance.FAN_WAVE_LENGTH or side > Balance.PILLAR_RADIUS + m.hit_radius(): continue
				if not Combat.wall_between(self, z.global_position + Vector3.UP, m.chest()): hot[m] = true
	_blown.clear()
	_sweep_air()
	for m in Combat.mages(self):
		if m == self or not m.alive(): continue
		var near := _in_cone(m.global_position, m.hit_radius(), Balance.GUST_RANGE, Balance.GUST_ANGLE)
		if not near and not hot.has(m): continue
		var to := m.global_position - global_position
		to.y = 0
		var h := Hit.make(Hit.Kind.GUST, (Balance.GUST_DAMAGE if near else 0.0) + (Balance.FAN_WAVE if hot.has(m) else 0.0), self, m.chest() - to.normalized() * m.hit_radius())
		h.burns = hot.has(m)
		if near:
			h.push = to.normalized() * Balance.GUST_PUSH * lerpf(1.0, 0.55, clampf(to.length() / Balance.GUST_RANGE, 0.0, 1.0))
			h.stagger = Balance.GUST_STAGGER
		m.take_hit(h)
	# ветер толкает и того, кто его пустил
	shove(-facing() * Balance.GUST_RECOIL)
	gusted.emit(waves)

## Порыв и всё, что летит: снаряд и фаербол возвращает, разрез сбивает с пути, вихрь толкает, и тот живёт дольше.
func _sweep_air() -> void:
	if Balance.GUST_TURNS:
		for q in get_tree().get_nodes_in_group("projectiles"):
			var p := q as Projectile
			if p.source == self or _blown.has(p) or not _in_cone(p.global_position, p.radius + 0.3, Balance.GUST_RANGE, Balance.GUST_ANGLE): continue
			_blown.append(p)
			if p.cuts(): p.veer(randf_range(0.9, 1.6) * (1.0 if p.vel.signed_angle_to(facing(), Vector3.UP) > 0.0 else -1.0))
			else: p.turn_back(self, facing())
	for v in Combat.vortexes(self):
		if _blown.has(v) or not _in_cone(v.global_position, v.radius(), Balance.GUST_RANGE, Balance.GUST_ANGLE): continue
		_blown.append(v)
		v.vel = facing() * maxf(v.vel.length(), Balance.VORTEX_SPEED * 2.0)
		v.life += Balance.GUST_FEEDS_VORTEX

## Взмах: широкая дуга перед собой режет всё сразу.
func _sweep() -> void:
	var lit := Combat.fire_across(self, global_position, global_position + facing() * Balance.SWEEP_RANGE)
	var power := 1.0
	for p in Combat.cut_air(self, self, func(q: Projectile) -> bool: return _in_cone(q.global_position, q.radius, Balance.SWEEP_RANGE, Balance.SWEEP_ANGLE)):
		if p.kind == Projectile.Kind.FIREBALL: lit = true
		else: power = maxf(Balance.CUT_LEAST, power - Balance.CUT_WEAKENS)
	var got: Array[Mage] = []
	for m in Combat.mages(self):
		if m != self and m.alive() and _in_cone(m.global_position, m.hit_radius(), Balance.SWEEP_RANGE, Balance.SWEEP_ANGLE): got.append(m)
	swept.emit(got, lit)
	for m in got:
		var to := m.global_position - global_position
		to.y = 0
		var h := Hit.make(Hit.Kind.BLADE, Balance.SWEEP_DAMAGE * power * (Balance.BLADE_LIT if lit else 1.0), self, m.chest() - to.normalized() * m.hit_radius())
		h.push = to.normalized() * Balance.SWEEP_PUSH
		h.burns = lit
		m.take_hit(h)

func _aim_rift() -> void:
	var to := intent.ground - global_position
	to.y = 0
	rift_point = Combat.clamp_to_arena(global_position + to.limit_length(Balance.RIFT_REACH))

## Толчок без урона.
func shove(v: Vector3) -> void:
	if act != Act.DEAD and control: _push += v

func _aim_pillar() -> void:
	var to := intent.ground - global_position
	to.y = 0
	pillar_point = Combat.clamp_to_arena(global_position + to.limit_length(Balance.PILLAR_RANGE))

func _start_dash() -> void:
	dash_charges -= 1.0
	var d := Vector3(intent.move.x, 0, intent.move.y)
	_dash_dir = d.normalized() if d.length() > 0.1 else -facing()
	_push = Vector3.ZERO
	_set_act(Act.DASH)
	dashed.emit(_dash_dir)

func _start_punch() -> void:
	_buf.punch = 0.0
	punch_index = (punch_index + 1) % 3 if _punch_chain > 0.0 else 0
	_punch_done = false
	_set_act(Act.PUNCH)
	punch_swung.emit(punch_index)
	var t := _nearest_foe(3.2)
	if t:
		var to := t.global_position - global_position
		to.y = 0
		if to.length() > 1.0 and facing().angle_to(to) < 1.2: _push = to.normalized() * Balance.PUNCH_LUNGE

func _land_punch() -> void:
	for m in Combat.mages(self):
		if m == self or not m.alive(): continue
		var to := m.global_position - global_position
		to.y = 0
		if to.length() > Balance.PUNCH_RANGE + (0.4 if m.shield else 0.0): continue
		if to.length() > 0.6 and rad_to_deg(facing().angle_to(to)) > Balance.PUNCH_ARC: continue
		if Combat.wall_between(self, chest(), m.chest()): continue
		var h := Hit.make(Hit.Kind.PUNCH, Balance.PUNCH_DAMAGE[punch_index], self, m.chest() - to.normalized() * m.hit_radius())
		h.stagger = Balance.PUNCH_STAGGER
		if punch_index == 2: h.push = to.normalized() * Balance.PUNCH_KNOCKBACK; h.stagger = 0.32
		else: h.push = to.normalized() * 1.5
		m.take_hit(h)
		punch_landed.emit(m, punch_index)

func _nearest_foe(within: float) -> Mage:
	var best: Mage = null
	for m in Combat.mages(self):
		if m == self or not m.alive(): continue
		var d := m.global_position.distance_to(global_position)
		if d < within: within = d; best = m
	return best

func _drop_shield() -> void:
	shield = false
	shield_dropped.emit()

# ------------------------------------------------------------ получить удар
func take_hit(h: Hit) -> void:
	if act == Act.DEAD or not control: return
	# иначе у стены порывами можно забить, не дав пошевелиться
	if h.kind == Hit.Kind.GUST and braced():
		stood.emit(h.push.normalized())
		h.push *= Balance.BRACE_LETS
		h.stagger = 0.0
		h.breaks_cast = false
	var dmg := h.amount
	if shield and h.kind != Hit.Kind.BURN:
		var cost := dmg * Balance.SHIELD_PER_DAMAGE
		var heavy := h.heavy or dmg >= Balance.SHIELD_BREAK_AT
		if not heavy and cost < mana:
			mana -= cost
			_push += h.push * 0.35
			if h.push.length() * 0.35 >= Balance.SLAM_PUSH: _pushed_by = h.source
			shield_hit.emit(h)
			return
		# щит не выдержал: часть урона проходит, мана улетает
		if heavy:
			dmg *= Balance.SHIELD_LEAK
			mana = maxf(0.0, mana - Balance.SHIELD_BREAK_MANA)
		else:
			dmg -= mana / Balance.SHIELD_PER_DAMAGE
			mana = 0.0
		shield = false
		h.stagger = maxf(h.stagger, Balance.SHIELD_BREAK_STAGGER)
		h.breaks_cast = true
		shield_broken.emit(h)
	# ветер по горящему раздувает огонь на нём
	if burn_left > 0.0 and Balance.WIND_FEEDS_FIRE and (h.kind == Hit.Kind.BLADE or h.kind == Hit.Kind.GUST):
		dmg += Balance.FAN_DAMAGE
		h.burns = true
		h.fanned = true
	hp -= dmg
	_hurt_at = clock
	if endless_hp: hp = maxf(hp, 1.0)
	if h.burns: burn_left = Balance.BURN_TIME; _burn_src = h.source
	_push += h.push
	if h.push.length() >= Balance.SLAM_PUSH: _pushed_by = h.source
	hurt.emit(h, dmg)
	if h.kind == Hit.Kind.BOLT and Balance.BOLT_SLOWS: _count_bolt()
	if hp <= 0.0:
		hp = 0.0
		burn_left = 0.0
		if shield: _drop_shield()
		_set_act(Act.DEAD)
		died.emit(h)
		return
	if h.breaks_cast and is_casting():
		var was := act
		var power := charge
		_stagger = maxf(h.stagger, 0.16)
		_set_act(Act.STAGGER)
		cast_broken.emit(was)
		if was == Act.CHARGE and Balance.FIREBALL_BACKFIRE and power > 0.2: _backfire(power)
	elif h.stagger > 0.0:
		_stagger = h.stagger
		_set_act(Act.STAGGER)

func _count_bolt() -> void:
	if clock > _bolts_until: _bolts_in = 0
	_bolts_until = clock + Balance.SLOW_WINDOW
	_bolts_in += 1
	if _bolts_in < 3: return
	_bolts_in = 0
	slow_left = Balance.SLOW_TIME
	slowed.emit()

func _backfire(power: float) -> void:
	backfired.emit(power)
	var h := Hit.make(Hit.Kind.FIREBALL, Balance.fireball_damage(power) * Balance.FIREBALL_BACKFIRE_DAMAGE, self, muzzle())
	h.push = -facing() * 5.0
	h.stagger = 0.4
	h.burns = true
	h.heavy = true
	take_hit(h)

# ------------------------------------------------------------ ходьба
func move_mult() -> float:
	var k := 1.0
	match act:
		Act.BOLT, Act.BLADE: k = Balance.BOLT_MOVE
		Act.GUST: k = 0.55
		Act.VORTEX, Act.RIFT: k = Balance.PILLAR_MOVE
		Act.SWEEP: k = Balance.SWEEP_MOVE
		Act.WAVE: k = Balance.WAVE_MOVE
		Act.DRILL: k = Balance.DRILL_MOVE
		Act.CHARGE: k = Balance.FIREBALL_MOVE
		Act.FLAME: k = Balance.FLAME_MOVE
		Act.PILLAR: k = Balance.PILLAR_MOVE
		Act.PUNCH: k = 0.45
		Act.DRINK: k = 0.40
		Act.STAGGER, Act.DEAD: k = 0.0
	if clock < _bolt_ready: k = minf(k, Balance.BOLT_MOVE)
	if slow_left > 0.0: k *= Balance.SLOW_MOVE
	return k * (Balance.SHIELD_MOVE if shield else 1.0)

func _slide(dt: float) -> void:
	var want := Vector3(intent.move.x, 0, intent.move.y).limit_length(1.0) * Balance.SPEED * swift * move_mult()
	_walk = _walk.move_toward(want, Balance.ACCEL * dt)
	if act == Act.DASH:
		var t := clampf(act_time / Balance.DASH_TIME, 0.0, 1.0)
		velocity = _dash_dir * (Balance.DASH_DISTANCE / Balance.DASH_TIME) * lerpf(1.4, 0.6, t)
	else:
		velocity = _walk + _push
	_push *= exp(-7.0 * dt)
	if _push.length() < 0.05: _push = Vector3.ZERO
	velocity.y = 0.0
	move_and_slide()
	if absf(global_position.y) > 0.001: global_position.y = 0.0
	if _pushed_by and act != Act.DASH and _push.length() > Balance.SLAM_AT: _slam()
	else: _pushed_by = null

## Отбросило в стену или колонну: чем быстрее летел, тем больнее. Правило одно для всех.
func braced() -> bool: return clock < _braced_until

func _slam() -> void:
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		if c.get_collider() is Mage: continue
		var n := Vector3(c.get_normal().x, 0, c.get_normal().z).normalized()
		var over := -_push.dot(n) - Balance.SLAM_AT
		if over < 0.0: continue
		_push = _push.bounce(n) * 0.2
		var who := _pushed_by
		_pushed_by = null
		_braced_until = clock + Balance.BRACE_TIME
		var h := Hit.make(Hit.Kind.SLAM, Balance.SLAM_DAMAGE + over * Balance.SLAM_PER_SPEED, who, Vector3(c.get_position().x, Balance.CHEST, c.get_position().z))
		h.stagger = Balance.SLAM_STUN + over * Balance.SLAM_STUN_PER_SPEED
		slammed.emit(h.pos, n)
		take_hit(h)
		return
