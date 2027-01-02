class_name Mage
extends Fighter
## Маг: мана, касты, рывок, кулаки, зелья, щит. Одинаковый для игрока и врага. Тело, толчки и урон в Fighter.
## Картинка и звук живут отдельно (MageVisual) и только слушают сигналы.

enum Act { NONE, BOLT, CHARGE, FLAME, PILLAR, PUNCH, DRINK, DASH, STAGGER, DEAD, BLADE, GUST, VORTEX, SWEEP, RIFT, WAVE, DRILL, SPELL }
enum Mode { NONE, FIRE, ICE }
enum Skill { BOLT, FIREBALL, FLAME, PILLAR, SHIELD, BLADE, GUST, VORTEX, SWEEP, RIFT, WAVE, DRILL }

signal act_started(a: Act)
signal cast_broken(a: Act)            ## каст сбили ударом
signal shield_raised
signal shield_dropped
signal shield_hit(hit: Hit)
signal shield_broken(hit: Hit)
signal bolt_fired(p: Projectile)
signal fireball_thrown(p: Projectile)
signal pillar_placed(p: FirePillar)
signal blade_fired(p: Projectile)       ## и разрез, и волна, и сверло
signal swept(got: Array[Fighter], lit: bool) ## взмах прошёл
signal rift_placed(r: Rift)
signal gusted(waves: Array[Vector3])  ## откуда порыв погнал волну огня
signal vortex_placed(v: Vortex)
signal punch_swung(index: int)
signal blow_fell(index: int)            ## удар дошёл до цели или до пустого места
signal punch_landed(target: Fighter, index: int)
signal dashed(dir: Vector3)
signal mana_dashed                    ## и этот рывок был из маны
signal healed(amount: float)
signal no_mana(skill: int)            ## Skill, -1: мана-рывок
signal spell_cast(id: String)         ## скилл из своего файла сработал
signal mode_changed(m: Mode)
signal rushed(n: int)                 ## разгон чистого ветра: столько попаданий подряд
signal perfected(kind: Perfect.Kind, at: Vector3) ## щит или рывок точно вовремя
signal backfired(power: float)       ## сбитый заряд взорвался в руках

var endless_mana := false
var mode := Mode.NONE                 ## огненный или ледяной режим
var casting: Spell                    ## какой скилл из своего файла сейчас колдует
var seated := 0.0                     ## 1 сидит за столом, 0 стоит: решает Garrison, картинка только показывает

var gear := Gear.new()                ## что дают надетые вещи. У врагов пусто
var mana := Balance.MANA
var potions := Balance.POTIONS
var potions_max := Balance.POTIONS
var dash_charges := float(Balance.DASH_CHARGES)
var dash_back := 1.0                  ## во сколько раз быстрее возвращается рывок
var shield := false
var perfect := Perfect.new(self)

var act := Act.NONE
var charge := 0.0                     ## заряд фаербола или раскрутка сверла, 0..1
var flaming := false                  ## струя огнемёта сейчас бьёт
var flame_reach := 0.0                ## докуда струя достаёт (стена может быть ближе)
var pillar_point := Vector3.ZERO
var rift_point := Vector3.ZERO
var punch_index := 0

var swept_with := 0                   ## что было в последнем взмахе: 1 огонь, -1 лёд, 0 один ветер

var _dash_dir := Vector3.ZERO
var _ghost_until := -9.0              ## до этого мига его ничем не задеть
var _bolt_ready := 0.0                ## и снаряд, и разрез: быстрые броски идут в одном темпе
var _struck := false                  ## порыв или взмах уже ударил
var _blown: Array[Node] = []          ## что этот порыв уже подхватил
var _hands_free_at := 0.0
var _punch_chain := 0.0
var _punch_done := false
var _brushed: Array[Fighter] = []     ## кого плащ уже задел в этом рывке
var _ambush_until := -9.0
var _fleet_until := -9.0
var _healed := false
var _flame_tick := 0.0
var _choked := 0.0                    ## насколько струя огнемёта сбита, 0..1
var _met_at := INF                    ## где её встретил ледяной луч, м. Живёт, пока луч бьёт
var _met_till := -1.0
var rush := 0                         ## разгон: сколько раз подряд попал чистым ветром
var _rush_due: Array[float] = []      ## до каких пор ждём попадания от каждого каста
var _rush_at := -9.0
var _no_mana_at := -9.0
var _spells := {}                     ## id: Spell, создаются по первому нажатию
var _held := {bolt = false, fireball = false, flame = false, pillar = false, punch = false, blade = false, gust = false, vortex = false, sweep = false, rift = false, wave = false, drill = false}
var _buf := {bolt = 0.0, fireball = 0.0, flame = 0.0, pillar = 0.0, punch = 0.0, blade = 0.0, gust = 0.0, vortex = 0.0, sweep = 0.0, rift = 0.0, wave = 0.0, drill = 0.0, dash = 0.0, mana_dash = 0.0, shield = 0.0, potion = 0.0}

func reset(at: Vector3, look: Vector3) -> void:
	mana = mana_max(); potions = potions_max; _ambush_until = -9.0; _fleet_until = -9.0; _ghost_until = -9.0
	dash_charges = dash_max(); charge = 0.0; _bolt_ready = 0.0; _hands_free_at = 0.0; _punch_chain = 0.0
	for k: String in _buf: _buf[k] = 0.0
	if shield: _drop_shield()
	perfect.reset()
	flaming = false
	_set_act(Act.NONE)
	for q: Spell in _spells.values(): q.reset()
	set_mode(Mode.NONE); _rush(0); _rush_due.clear(); _choked = 0.0
	super(at, look)

# ------------------------------------------------------------ вещи
## Надел или снял: числа и картинка разом.
func equip() -> void:
	suit_up()
	var v := visual()
	if v and v.dressed: v.wear()

## Только числа. Здоровья и маны на ходу не прибавляет: иначе можно лечиться, переодеваясь.
func suit_up() -> void:
	gear = Gear.of(Wardrobe.worn) if Balance.GEAR else Gear.new()
	hp_max = Balance.HP + gear.hp + (Level.hp() if is_player else 0.0)
	potions_max = (Story.potions if Story.on and is_player else Balance.POTIONS) + int(gear.potions) + Purse.flasks
	hp = minf(hp, hp_max); mana = minf(mana, mana_max()); potions = mini(potions, potions_max); dash_charges = minf(dash_charges, dash_max())

func mana_max() -> float: return Balance.MANA + gear.mana + (Level.mana() if is_player else 0.0)
func dash_max() -> int: return Balance.DASH_CHARGES + int(gear.dashes)
func dash_far() -> float: return Balance.DASH_DISTANCE * (1.0 + gear.dash_far)
func gain(m: float) -> void: mana = minf(mana_max(), mana + m)

# ------------------------------------------------------------ полезное снаружи
func visual() -> MageVisual: return get_node_or_null("Visual") as MageVisual
const MUZZLE := 0.62                  ## снаряд вылетает на столько впереди мага, поэтому и достаёт дальше
func muzzle() -> Vector3: return chest() + facing() * MUZZLE
func hit_radius() -> float: return Balance.SHIELD_RADIUS if shield else Balance.BODY_RADIUS
func shielded() -> bool: return shield
func ghostly() -> bool: return clock < _ghost_until
func is_casting() -> bool:
	return act == Act.CHARGE or act == Act.PILLAR or act == Act.FLAME or act == Act.DRINK or act == Act.BOLT or act == Act.BLADE or act >= Act.GUST
func skill_cost(s: Skill) -> float:
	var k := _price_of(s)
	if school_of(s) == Spells.School.WIND and mode != Mode.NONE: return k * (1.0 - gear.cost) * (Balance.MODE_GALE if k >= Balance.GALE_CHEAP or s == Skill.DRILL else Balance.MODE_GALE_LITTLE)
	return k * thrift(school_of(s))

## Какой стихии скилл. Щит и мана-снаряд ничьи.
static func school_of(s: Skill) -> Spells.School:
	if s >= Spells.FIRST: return Spells.school(Spells.id_of(s))
	if s == Skill.BOLT or s == Skill.SHIELD: return Spells.School.MANA
	return Spells.School.FIRE if s <= Skill.PILLAR else Spells.School.WIND

## Обычная цена, без режима.
func _price_of(s: Skill) -> float:
	if s >= Spells.FIRST: return spell(Spells.id_of(s)).cost()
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

func spell(id: String) -> Spell:
	if not _spells.has(id): _spells[id] = Spells.make(id, self)
	return _spells[id]

func holds(id: String) -> bool: return _held.get(id, false)

func set_mode(m: Mode) -> void:
	if mode == m: return
	mode = m
	_rush(0)
	mode_changed.emit(m)

## Насколько режим и холод вокруг усиливают (больше 1) или ослабляют удары этой стихии.
func power(s: Spells.School) -> float: return gear.power(s) * _power(s)
func _power(s: Spells.School) -> float: return Balance.DEEP_STRONG if _both(s) else _by_mode(s, Balance.MODE_STRONG, Balance.MODE_WEAK) * _by_aura(s, Balance.AURA_STRONG, Balance.AURA_WEAK)
## То же для размера и для того, сколько держится.
func size(s: Spells.School) -> float: return Balance.DEEP_WIDE if _both(s) else _by_mode(s, Balance.MODE_WIDE, Balance.MODE_NARROW) * _by_aura(s, Balance.AURA_WIDE, Balance.AURA_NARROW)
func lasts(s: Spells.School) -> float: return Balance.DEEP_LASTS if _both(s) else _by_mode(s, 1.0, Balance.MODE_SHORT) * _by_aura(s, 1.0, Balance.AURA_SHORT)
## Во сколько раз быстрее колдуется и какую долю обычной цены стоит.
func pace(s: Spells.School) -> float: return _pace(s) * (1.0 + (gear.hands if act == Act.PUNCH else 0.0 if act in [Act.NONE, Act.DRINK, Act.DASH, Act.STAGGER, Act.DEAD] else gear.haste))
func _pace(s: Spells.School) -> float:
	if s == Spells.School.WIND: return (Balance.GALE_PURE if mode == Mode.NONE else 1.0) * (1.0 + Balance.RUSH_CAST * rush)
	return _by_mode(s, Balance.MODE_FAST, Balance.MODE_SLOW) * _by_aura(s, Balance.AURA_FAST, Balance.AURA_SLOW)
func thrift(s: Spells.School) -> float: return (1.0 - gear.cost) * _thrift(s)
func _thrift(s: Spells.School) -> float:
	if s == Spells.School.WIND: return 1.0 if mode == Mode.NONE else Balance.MODE_GALE
	return _by_mode(s, Balance.MODE_CHEAP, Balance.MODE_DEAR) * _by_aura(s, Balance.AURA_CHEAP, Balance.AURA_DEAR)
## Во сколько раз шире его огненные взрывы.
func blast() -> float: return _by_mode(Spells.School.FIRE, Balance.MODE_BLAST, Balance.MODE_NARROW) * _by_aura(Spells.School.FIRE, 1.0, Balance.AURA_NARROW)
## Круг холода сейчас вокруг него.
func chilling() -> bool: return _spells.has("chill") and (_spells.chill as Spell).on()
## Двойной лёд: и режим, и холод вокруг. Ледяное и ледяной ветер становятся крупнее и умеют больше.
func deep() -> bool: return mode == Mode.ICE and chilling()
## Лёд при двойном льде: вместо двух прибавок одна своя, больше их обеих.
func _both(s: Spells.School) -> bool: return Balance.DEEP_OWN and s == Spells.School.ICE and deep()

## Ледяной режим и холод вокруг берегут его от холода: от своего лучше, чем от чужого.
func lets_cold(from: Mage) -> float: return (1.0 - gear.coldless) * _lets_cold(from)
func _lets_cold(from: Mage) -> float:
	if not Balance.ICE_SPARES or mode != Mode.ICE and not chilling(): return 1.0
	var k := Balance.DEEP_LETS if deep() else Balance.ICE_LETS
	return k.x if from == self else k.y

## Во сколько раз холоднее его ледяной ветер.
func frosty() -> float: return Balance.DEEP_GALE_CHILL if Balance.DEEP_GALE and deep() else 1.0

## Стихия того, что он сейчас колдует.
func _casts() -> Spells.School:
	match act:
		Act.CHARGE, Act.FLAME, Act.PILLAR: return Spells.School.FIRE
		Act.BLADE, Act.GUST, Act.VORTEX, Act.SWEEP, Act.RIFT, Act.WAVE, Act.DRILL: return Spells.School.WIND
		Act.SPELL: if casting: return Spells.school(casting.id)
	return Spells.School.MANA

## Какая стихия в его ветре: 1 огонь, -1 лёд, 0 никакой. Её даёт режим. fresh: для новых скиллов, правило «порыв, взмах и рассечение» не про них.
func gale(fresh := false) -> int:
	if not Balance.MODE_WIND or not Balance.WIND_TEMPER and not fresh: return 0
	if mode == Mode.FIRE and Balance.WIND_FEEDS_FIRE: return 1
	return -1 if mode == Mode.ICE and Balance.WIND_TAKES_ICE else 0

func _by_mode(s: Spells.School, mine: float, other: float) -> float:
	if mode == Mode.NONE or s != Spells.School.FIRE and s != Spells.School.ICE: return 1.0
	return mine if (s == Spells.School.FIRE) == (mode == Mode.FIRE) else other

func _by_aura(s: Spells.School, mine: float, other: float) -> float:
	if s != Spells.School.FIRE and s != Spells.School.ICE or not chilling(): return 1.0
	return mine if s == Spells.School.ICE else other

# ------------------------------------------------------------ тик
func _live(dt: float) -> void:
	act_time += dt * (pace(_casts()) - 1.0)
	_read_presses(dt)
	_turn(dt)
	_upkeep(dt)
	if not alive(): return
	for q: Spell in _spells.values(): q.tick(dt)
	_run_act(dt)
	_try_start()

func _read_presses(dt: float) -> void:
	for k: String in _buf: _buf[k] = maxf(0.0, _buf[k] - dt)
	for k: String in intent.more: if not _held.has(k): _held[k] = false; _buf[k] = 0.0
	for k: String in _held:
		var now: bool = intent.get(k)
		if now and not _held[k]: _buf[k] = Balance.INPUT_BUFFER
		_held[k] = now
	if intent.dash: _buf.dash = Balance.INPUT_BUFFER
	if intent.mana_dash: _buf.mana_dash = Balance.INPUT_BUFFER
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
		yaw = rotate_toward(yaw, want, (casting.turn() if casting else 22.0) * dt)

func _upkeep(dt: float) -> void:
	mana = mana_max() if endless_mana else minf(mana_max(), mana + Balance.MANA_REGEN * (1.0 + gear.regen + (Level.regen() if is_player else 0.0)) * (1.0 if mode == Mode.NONE else Balance.MODE_REGEN) * dt)
	dash_charges = minf(dash_max(), dash_charges + dt * dash_back * (1.0 + gear.dash_back) / (Balance.DASH_RECHARGE if is_player else Balance.DASH_RECHARGE_FOE))
	_punch_chain = maxf(0.0, _punch_chain - dt)
	if gear.heals > 0.0 and alive() and control and clock - _hurt_at > Balance.GEAR_REST: hp = minf(hp_max, hp + gear.heals * dt)
	if not _rush_due.is_empty() and clock > _rush_due[0]: _rush_due.pop_front(); _rush(0)
	if rush > 0 and clock - _rush_at > Balance.RUSH_LASTS: _rush(0)
	_choked = move_toward(_choked, 0.0, Balance.FLAME_REGAINS * dt)
	if shield:
		mana -= Balance.SHIELD_DRAIN * dt
		if mana <= 0.0: mana = 0.0; _drop_shield()
	super(dt)
	perfect.tick()

# ------------------------------------------------------------ действия
func _set_act(a: Act) -> void:
	if act == Act.FLAME and a != Act.FLAME: flaming = false
	if casting and a != Act.SPELL:
		var was := casting
		casting = null
		was.stop(a == Act.STAGGER or a == Act.DEAD)
	act = a
	act_time = 0.0
	if a != Act.CHARGE and a != Act.DRILL: charge = 0.0
	if a != Act.NONE: act_started.emit(a)

func _try_start() -> void:
	if maxf(_buf.dash, _buf.mana_dash) > 0.0 and act != Act.DASH and act != Act.STAGGER and bound_left <= 0.0 and dash_charges >= 1.0:
		# на мана-рывок не хватило: на общей клавише выйдет обычный, на своей никакого
		var ghost: bool = _buf.mana_dash > 0.0 and mana >= Balance.MANA_DASH_COST
		var plain: bool = _buf.dash > 0.0
		_buf.dash = 0.0; _buf.mana_dash = 0.0
		if ghost or plain: _start_dash(ghost); return
		_lack(-1)
	if _buf.shield > 0.0 and act != Act.STAGGER and act != Act.DASH:
		_buf.shield = 0.0
		if shield: _drop_shield()
		elif mana >= skill_cost(Skill.SHIELD) + 2.0:
			mana -= skill_cost(Skill.SHIELD)
			shield = true
			perfect.raised()
			shield_raised.emit()
		else: _lack(Skill.SHIELD)
	for k: String in _held:
		if not Spells.has(k) or _buf[k] <= 0.0 or act == Act.STAGGER or act == Act.DASH or not spell(k).instant(): continue
		_buf[k] = 0.0
		spell(k).press()
	if act != Act.NONE or clock < _hands_free_at: return
	if _wants("punch"): _start_punch()
	elif _buf.potion > 0.0:
		_buf.potion = 0.0
		if potions > 0 and hp < hp_max: _healed = false; _set_act(Act.DRINK)
	elif _wants("pillar"):
		if _pay(Skill.PILLAR): _set_act(Act.PILLAR); _aim_pillar()
	elif _wants("fireball"):
		if _pay(Skill.FIREBALL): _set_act(Act.CHARGE)
	elif _wants("flame"):
		if mana >= skill_cost(Skill.FLAME) * 2.0:
			mana -= skill_cost(Skill.FLAME)
			_flame_tick = 0.0
			_set_act(Act.FLAME)
		else: _buf.flame = 0.0; _lack(Skill.FLAME)
	elif _start_spell(): pass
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

func _start_spell() -> bool:
	for k: String in _held:
		if not Spells.has(k) or not _wants(k) or spell(k).instant() or not spell(k).ready(): continue
		if not _pay(Spells.number(k) as Skill): _buf[k] = 0.0; continue
		_buf[k] = 0.0
		_set_act(Act.SPELL)
		casting = spell(k)
		casting.begin()
		return true
	return false

## Руки освободятся через sec секунд. Для скиллов из своих файлов.
func rest(sec: float) -> void: _hands_free_at = maxf(_hands_free_at, clock + sec)

func _wants(k: String) -> bool:
	return _held[k] or _buf[k] > 0.0

func _pay(s: Skill) -> bool:
	if mana >= skill_cost(s):
		mana -= skill_cost(s)
		if Balance.RUSH and mode == Mode.NONE and school_of(s) == Spells.School.WIND: _rush_due.append(clock + Balance.RUSH_WAIT * (3.0 if s in [Skill.VORTEX, Skill.DRILL] or s == Spells.number("hurricane") else 1.0))
		return true
	_lack(s)
	return false

func _lack(s: int) -> void:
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
		Act.SPELL:
			if casting and casting.run(dt) and act == Act.SPELL: _set_act(Act.NONE)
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
			var w := gear.weapon
			if not _punch_done and act_time >= w.hit_at: _punch_done = true; _land_punch()
			if act_time >= w.lasts(punch_index):
				_punch_chain = 0.0 if punch_index == 2 else Balance.PUNCH_CHAIN
				_set_act(Act.NONE)
		Act.DRINK:
			if not _healed and act_time >= Balance.POTION_HEAL_AT:
				_healed = true
				potions -= 1
				var was := hp
				hp = minf(hp_max, hp + Balance.POTION_HEAL * (1.0 + gear.potion))
				healed.emit(hp - was)
			if act_time >= Balance.POTION_TIME: _set_act(Act.NONE)
		Act.DASH:
			_brush()
			if act_time >= Balance.DASH_TIME: _walk = _dash_dir * Balance.SPEED; _set_act(Act.NONE)
		Act.STAGGER:
			if act_time >= _stagger: _set_act(Act.NONE)

## Копит фаербол или раскручивает сверло: держишь кнопку, отпустил, полетело.
func _run_charge(dt: float) -> void:
	var drill := act == Act.DRILL
	var kind := Spells.School.WIND if drill else Spells.School.FIRE
	var cheap := thrift(kind)
	if charge < 1.0:
		var step := minf(dt / (Balance.DRILL_CHARGE if drill else Balance.FIREBALL_CHARGE) * pace(kind), 1.0 - charge)
		var cost := cheap * step * (Balance.DRILL_COST_FULL - Balance.DRILL_COST_START if drill else Balance.FIREBALL_COST_FULL - Balance.FIREBALL_COST_START)
		if mana >= cost: mana -= cost; charge += step
	else:
		mana = maxf(0.0, mana - Balance.FIREBALL_HOLD * cheap * dt)
	var let_go: bool = not _held["drill" if drill else "fireball"] or (charge >= 1.0 and mana <= 0.0)
	if act_time >= Balance.FIREBALL_MIN and let_go:
		var c := charge
		_buf["drill" if drill else "fireball"] = 0.0
		var p := Projectile.spawn(self, Projectile.Kind.DRILL if drill else Projectile.Kind.FIREBALL, c)
		_hands_free_at = clock + Balance.FIREBALL_RECOVER
		_set_act(Act.NONE)
		if drill: shove(-facing() * Balance.DRILL_RECOIL * c); blade_fired.emit(p)
		else: fireball_thrown.emit(p)

## Куда придётся удар, который он сейчас замахивает: по этому враги уходят заранее. Пусто: уходить не от чего.
## far: докуда достанет, left: через сколько ударит, speed: как быстро летит, cost: сколько стоит.
## Полоса: wide половина ширины, narrow она же у самой руки. Веер: angle градусов в каждую сторону.
func zone() -> Dictionary:
	match act:
		Act.WAVE: return {far = Balance.WAVE_RANGE + MUZZLE, wide = Balance.WAVE_WIDTH, narrow = Balance.WAVE_BIRTH, speed = Balance.WAVE_SPEED, left = Balance.WAVE_WINDUP - act_time, cost = Balance.WAVE_COST}
		Act.BLADE: return {far = Balance.BLADE_RANGE + MUZZLE, wide = Balance.BLADE_WIDTH, narrow = Balance.BLADE_BIRTH, speed = Balance.BLADE_SPEED, left = Balance.BLADE_WINDUP - act_time, cost = Balance.BLADE_COST}
		Act.SWEEP: if not _struck: return {far = Balance.SWEEP_RANGE, angle = Balance.SWEEP_ANGLE, left = Balance.SWEEP_WINDUP - act_time, cost = Balance.SWEEP_COST}
		Act.DRILL: if charge > 0.3: return {far = Balance.DRILL_RANGE + MUZZLE, wide = Balance.DRILL_RADIUS, speed = Balance.drill_speed(charge), left = 0.2, cost = Balance.DRILL_COST_START}
		Act.CHARGE: if charge > 0.4: return {far = 14.0, wide = Balance.fireball_radius(charge) + 0.5, speed = Balance.fireball_speed(charge), left = 0.2, cost = Balance.FIREBALL_COST_START}
		Act.SPELL: if casting: return casting.zone()
	return {}

## Через сколько секунд он ударит туда, где сейчас стоит m. INF: не замахнулся или не достанет.
func strikes_in(m: Fighter) -> float:
	if act == Act.PUNCH: return maxf(0.0, gear.weapon.hit_at - act_time) if not _punch_done and _in_cone(m.global_position, m.hit_radius(), gear.weapon.reach, gear.weapon.arc) else INF
	var z := zone()
	if z.is_empty() or z.left < 0.0 or Danger.cast(self, m.hit_radius(), m.global_position, Vector3.ZERO) <= 0.0: return INF
	return z.left + global_position.distance_to(m.global_position) / z.get("speed", 999.0)

## Где отрезок от a до b пересекает его луч, дыхание или струю огнемёта. INF: нигде.
func stream_across(a: Vector3, b: Vector3) -> Vector3:
	var far := flame_reach if flaming else 0.0
	var q := casting_field()
	if q is IceBeam.Line: far = Field.flat((q as IceBeam.Line).b - chest()).length()
	elif q is IceBreath.Cone: far = (q as IceBreath.Cone).far * 0.9
	if far <= 0.0: return Vector3.INF
	var from := global_position + facing() * 0.4
	var to := global_position + facing() * far
	var p := Geometry2D.get_closest_points_between_segments(Vector2(from.x, from.z), Vector2(to.x, to.z), Vector2(a.x, a.z), Vector2(b.x, b.z))
	return Vector3(p[0].x, Balance.CHEST, p[0].y) if p[0].distance_to(p[1]) < 0.35 else Vector3.INF
## Каст оборван на полуслове, но самого мага не задело. Клавишу придётся нажать заново или подождать.
func cut_short(sec: float) -> void:
	if act == Act.NONE or act == Act.DEAD or act == Act.STAGGER: return
	_set_act(Act.NONE)
	rest(sec)

func _rush(n: int) -> void:
	n = clampi(n, 0, Balance.RUSH_MOST)
	if n == 0: _rush_due.clear()
	if n == rush: return
	rush = n
	rushed.emit(n)
## Его ветер задел врага. Один каст даёт одно попадание, сколько бы раз он ни резал.
func wind_hit() -> void:
	if not Balance.RUSH or mode != Mode.NONE: return
	if rush > 0: _rush_at = clock
	if _rush_due.is_empty(): return
	_rush_due.pop_front()
	_rush_at = clock
	_rush(rush + 1)

## Поле, которое держит скилл прямо сейчас: своё же колдовство ему не помеха.
func casting_field() -> Field: return casting.field() if casting else null

## Докуда бьёт струя в чистом поле. Сбитая чужим льдом или ветром ненадолго короче.
func flame_range() -> float: return Balance.FLAME_RANGE * size(Spells.School.FIRE) * (1.0 - 0.75 * _choked)
## Навстречу бьёт лёд: дальше far струя сейчас не пройдёт.
func held_off(far: float) -> void: _met_at = far; _met_till = clock + 0.05
## Какая доля обычной длины осталась у струи, когда её сдерживает лёд или сбил ветер. Стены не в счёт.
func flame_kept() -> float:
	var full := Balance.FLAME_RANGE * size(Spells.School.FIRE) - 0.8
	return clampf((minf(flame_range(), _met_at if clock < _met_till else INF) - 0.8) / full, 0.2, 1.0)
## Струю сбили: 1 почти до самых рук. Через секунду она снова в полную силу.
func choke(k: float) -> void: _choked = clampf(_choked + k / power(Spells.School.FIRE), 0.0, 1.0)

func _run_flame(dt: float) -> void:
	if act_time < Balance.FLAME_WINDUP: return
	if (not _held.flame and act_time > Balance.FLAME_WINDUP + 0.2) or mana <= 0.0 or not control:
		_buf.flame = 0.0
		_set_act(Act.NONE)
		return
	flaming = true
	mana = maxf(0.0, mana - Balance.FLAME_COST * thrift(Spells.School.FIRE) * dt)
	var from := chest()
	flame_reach = Combat.free_distance(self, from, facing(), flame_range())
	if clock < _met_till: flame_reach = minf(flame_reach, _met_at)
	_flame_tick -= dt
	if _flame_tick > 0.0: return
	_flame_tick += Balance.FLAME_TICK
	for v in Combat.vortexes(self):
		if _in_cone(v.global_position, v.radius() * 0.7, minf(flame_range(), flame_reach + 0.5), Balance.FLAME_ANGLE): v.feed(Balance.VORTEX_HEAT * Balance.FLAME_TICK)
	Combat.heat(self, from, from + facing() * (flame_reach + 0.4), 0.3, Balance.FLAME_TICK, self)
	for m in Combat.fighters(self):
		if m == self or not m.alive(): continue
		var to := m.chest() - from
		var d := to.length()
		if d - m.hit_radius() > flame_range() or d - m.hit_radius() > flame_reach + (0.0 if clock < _met_till else 0.5): continue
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
	var far := global_position + facing() * Balance.GUST_RANGE
	var with := gale()
	# чужая струя огнемёта: ветер загоняет её обратно в мага и сам загорается. Чужой луч из горящего порыва огонь выбивает
	var backfire: Array[Fighter] = []
	for n in Combat.fighters(self):
		var m := n as Mage
		if m == null or m == self or not Balance.WIND_FEEDS_FIRE: continue
		if m.flaming and (_in_cone(m.global_position, m.hit_radius(), Balance.GUST_RANGE, Balance.GUST_ANGLE) or m.in_flame(global_position + facing(), 0.8)): backfire.append(m); m.choke(Balance.GUST_CHOKES)
	if Balance.WIND_TEMPER: for q in Combat.fields(self): if q.source != self and q is IceBeam.Line and q.covers(global_position, far, 0.6): with = maxi(-1, with - 1)
	if not backfire.is_empty(): with = mini(1, with + 1)
	if Balance.WIND_FEEDS_FIRE and with >= 0:
		for p in get_tree().get_nodes_in_group("pillars"):
			var z := p as FirePillar
			if not z.burning() or not _in_cone(z.global_position, z.radius, Balance.GUST_RANGE, Balance.GUST_ANGLE * 0.6): continue
			if not Laws.gust_ground(z, facing(), self): continue
			waves.append(z.global_position)
			# волна идёт по ветру от огня: полоса шириной с сам огонь
			for m in Combat.fighters(self):
				if m == self or not m.alive(): continue
				var off := m.global_position - z.global_position
				off.y = 0
				var along := off.dot(facing())
				var side := (off - facing() * along).length()
				if along < -z.radius or along > z.radius + Balance.FAN_WAVE_LENGTH or side > z.radius + m.hit_radius(): continue
				if not Combat.wall_between(self, z.global_position + Vector3.UP, m.chest()): hot[m] = true
	_blown.clear()
	_sweep_air()
	for q in Combat.fields(self): if q.covers(global_position, far, 0.8): q.blow(facing(), self)
	if with > 0: Combat.heat(self, global_position, far, 0.8, Balance.GUST_GIVES, self)
	elif with < 0: Combat.cool(self, global_position, far, 0.8, Balance.GUST_GIVES, self)
	for m in backfire:
		var h := Hit.make(Hit.Kind.FLAME, Balance.GUST_BACKFIRE, self, m.chest() + m.facing() * m.hit_radius())
		h.burns = true
		h.push = facing() * 3.0
		m.take_hit(h)
		Fx.fire_burst(m.muzzle(), 0.7, 14, 6.0, 0.5)
		Sfx.play("boom_small", m.muzzle(), -4.0, 1.3)
	for m in Combat.fighters(self):
		if m == self or not m.alive(): continue
		var near := _in_cone(m.global_position, m.hit_radius(), Balance.GUST_RANGE, Balance.GUST_ANGLE)
		if not near and not hot.has(m): continue
		var to := m.global_position - global_position
		to.y = 0
		var h := Hit.make(Hit.Kind.GUST, (Balance.GUST_DAMAGE + (Balance.GUST_FIRE if with > 0 and not backfire.has(m) else 0.0) if near else 0.0) + (Balance.FAN_WAVE if hot.has(m) and not backfire.has(m) else 0.0), self, m.chest() - to.normalized() * m.hit_radius())
		h.burns = hot.has(m) or near and with > 0
		h.chill = Balance.GUST_CHILL * frosty() if near and with < 0 else 0.0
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
		if gale() > 0: v.feed(Balance.GUST_GIVES)

## Взмах: широкая дуга перед собой режет всё сразу.
func _sweep() -> void:
	swept_with = Combat.tempered(self, global_position, global_position + facing() * Balance.SWEEP_RANGE, gale())
	var power := 1.0
	for p in Combat.cut_air(self, self, func(q: Projectile) -> bool: return _in_cone(q.global_position, q.radius, Balance.SWEEP_RANGE, Balance.SWEEP_ANGLE), swept_with > 0):
		if p.kind == Projectile.Kind.FIREBALL: swept_with = mini(1, swept_with + 1)
		else: power = maxf(Balance.CUT_LEAST, power - Balance.CUT_WEAKENS)
	var lit := swept_with > 0
	Combat.smash(self, global_position + facing() * 0.8, global_position + facing() * (Balance.SWEEP_RANGE - 0.8), 1.4, Balance.GALE_SWEEP, swept_with, 0.6)
	var got: Array[Fighter] = []
	for m in Combat.fighters(self):
		if m != self and m.alive() and _in_cone(m.global_position, m.hit_radius(), Balance.SWEEP_RANGE, Balance.SWEEP_ANGLE): got.append(m)
	if swept_with < 0: Combat.frost_line(self, global_position + facing().rotated(Vector3.UP, 0.8) * 2.4, global_position + facing().rotated(Vector3.UP, -0.8) * 2.4, 3, 0.55)
	swept.emit(got, lit)
	for m in got:
		var to := m.global_position - global_position
		to.y = 0
		var h := Hit.make(Hit.Kind.BLADE, Balance.SWEEP_DAMAGE * power * (Balance.BLADE_LIT if lit else 1.0), self, m.chest() - to.normalized() * m.hit_radius())
		h.push = to.normalized() * Balance.SWEEP_PUSH
		h.burns = lit
		h.heavy = Balance.CUTS_BREAK
		h.chill = Balance.SWEEP_CHILL * frosty() if swept_with < 0 else 0.0
		m.take_hit(h)

func _aim_rift() -> void:
	var to := intent.ground - global_position
	to.y = 0
	rift_point = _ground_at(to.limit_length(Balance.RIFT_REACH))

## Куда на земле ляжет заклинание: не за край карты, а у героя ещё и не под крышу, которую он видит снаружи.
func _ground_at(off: Vector3) -> Vector3:
	var p := Combat.clamp_to_arena(global_position + off)
	return Place.now.in_sight(global_position, p) if is_player and Place.now else p

func _aim_pillar() -> void:
	var to := intent.ground - global_position
	to.y = 0
	pillar_point = _ground_at(to.limit_length(Balance.PILLAR_RANGE))

func _start_dash(ghost := false) -> void:
	perfect.dashed(ghost)
	if ghost:
		mana -= Balance.MANA_DASH_COST
		_ghost_until = clock + Balance.DASH_TIME + Balance.MANA_DASH_AFTER
	dash_charges -= 1.0
	var d := Vector3(intent.move.x, 0, intent.move.y)
	_dash_dir = d.normalized() if d.length() > 0.1 else -facing()
	_push = Vector3.ZERO
	_set_act(Act.DASH)
	_brushed.clear()
	if gear.ambush > 0.0: _ambush_until = clock + Balance.DASH_TIME + Balance.GEAR_AMBUSH
	if gear.dash_run > 0.0: _fleet_until = clock + Balance.DASH_TIME + Balance.GEAR_FLEET
	if gear.dash_mana > 0.0: gain(gear.dash_mana)
	dashed.emit(_dash_dir)
	if ghost: mana_dashed.emit()

## Плащ жжёт или холодит тех, мимо кого герой пронёсся. Каждого один раз за рывок.
func _brush() -> void:
	if gear.dash_fire <= 0.0 and gear.dash_cold <= 0.0: return
	for m in Combat.fighters(self):
		if not against(m) or not m.alive() or _brushed.has(m): continue
		var to := m.global_position - global_position
		to.y = 0
		if to.length() > Balance.GEAR_BRUSH + Balance.BODY_RADIUS + m.hit_radius() or Combat.wall_between(self, chest(), m.chest()): continue
		_brushed.append(m)
		var h := Hit.make(Hit.Kind.FLAME if gear.dash_fire > 0.0 else Hit.Kind.ICE, Balance.GEAR_BRUSH_FIRE if gear.dash_fire > 0.0 else Balance.GEAR_BRUSH_COLD, self, m.chest() - to.normalized() * m.hit_radius())
		h.burns = gear.dash_fire > 0.0
		h.chill = gear.dash_cold
		h.again = true
		h.ground = h.burns                                         # в счёт огнемёта не идёт
		m.take_hit(h)
		if h.burns: Fx.fire_burst(m.chest(), 0.6, 10, 3.5, 0.45)
		else: IceFx.shards(m.chest(), _dash_dir, Fx.ICE, 10, 5.0)

func _start_punch() -> void:
	_buf.punch = 0.0
	punch_index = (punch_index + 1) % 3 if _punch_chain > 0.0 else 0
	_punch_done = false
	_set_act(Act.PUNCH)
	punch_swung.emit(punch_index)
	var w := gear.weapon
	var t := _nearest_foe(w.reach + 1.45)
	if t:
		var to := t.global_position - global_position
		to.y = 0
		if to.length() > maxf(1.0, w.reach - 1.0) and facing().angle_to(to) < 1.2: _push = to.normalized() * Balance.PUNCH_LUNGE

func _land_punch() -> void:
	var w := gear.weapon
	var ambush := clock < _ambush_until
	var dmg: float = w.bite(punch_index) * (1.0 + gear.hits) * (1.0 + (gear.ambush if ambush else 0.0))
	var fed := false
	Combat.strike(self, chest(), facing(), w.reach, dmg, Spells.School.MANA)
	blow_fell.emit(punch_index)
	for m in Combat.fighters(self):
		if m == self or not m.alive(): continue
		var to := m.global_position - global_position
		to.y = 0
		if to.length() > w.reach + (0.4 if m.shielded() else 0.0): continue
		if to.length() > 0.6 and rad_to_deg(facing().angle_to(to)) > w.arc: continue
		if Combat.wall_between(self, chest(), m.chest()): continue
		var h := Hit.make(Hit.Kind.PUNCH, dmg, self, m.chest() - to.normalized() * m.hit_radius())
		h.amount = dmg                                             # прибавка к магии на удары не идёт
		h.stagger = Balance.PUNCH_STAGGER
		if punch_index == 2: h.push = to.normalized() * Balance.PUNCH_KNOCKBACK; h.stagger = 0.32
		else: h.push = to.normalized() * 1.5
		m.take_hit(h)
		punch_landed.emit(m, punch_index)
		if not against(m): continue
		if ambush: _ambush_until = -9.0
		if not fed: fed = true; gain(w.mana[punch_index])

func _nearest_foe(within: float) -> Fighter:
	var best: Fighter = null
	for m in Combat.fighters(self):
		if not against(m) or not m.alive(): continue
		var d := m.global_position.distance_to(global_position)
		if d < within: within = d; best = m
	return best

func _drop_shield() -> void:
	shield = false
	shield_dropped.emit()

# ------------------------------------------------------------ получить удар
## Мана-щит. Слабый удар съедает ману, сильный ломает щит и частью проходит.
func _guard(h: Hit) -> float:
	var dmg := h.amount
	perfect.touched(h)
	if not shield or h.kind == Hit.Kind.BURN or h.kind == Hit.Kind.POISON: return dmg
	if perfect.holds(h): return -1.0
	var toll := Balance.SHIELD_PER_DAMAGE * (1.0 - gear.shield)
	var cost := dmg * toll
	var heavy := h.heavy or dmg >= Balance.SHIELD_BREAK_AT
	if not heavy and cost < mana:
		mana -= cost
		_push += h.push * 0.35 / heft
		_take_cold(h, Balance.SHIELD_COLD)
		if h.push.length() * 0.35 >= Balance.SLAM_PUSH: _pushed_by = h.source
		shield_hit.emit(h)
		return -1.0
	# щит не выдержал: часть урона проходит, мана улетает
	if heavy:
		dmg *= Balance.SHIELD_LEAK
		h.bind = 0.0                                              # оковы сомкнулись на щите, а не на ногах
		mana = maxf(0.0, mana - Balance.SHIELD_BREAK_MANA)
	else:
		dmg -= mana / toll
		mana = 0.0
	shield = false
	h.stagger = maxf(h.stagger, Balance.SHIELD_BREAK_STAGGER)
	h.breaks_cast = true
	shield_broken.emit(h)
	return dmg

func softens(h: Hit) -> float: return (1.0 - gear.guard) * (1.0 - (gear.burnless if Spells.school_of(h.kind) == Spells.School.FIRE else 0.0))

## Устоит ли под этим ударом то, чем он занят: слабый удар сильный каст не сбивает.
func _stands(h: Hit) -> bool:
	if act == Act.SWEEP: return h.amount < Balance.SWEEP_STEADY and h.stagger <= Balance.SWEEP_STUN
	return act == Act.SPELL and casting != null and casting.stands(h)

func _flinch(h: Hit) -> void:
	if _stands(h):
		if h.breaks_cast: stood.emit(h.push.normalized())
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

func _fall() -> void:
	if shield: _drop_shield()
	_set_act(Act.DEAD)

func _stiffen(sec: float) -> void:
	var was := act
	_stagger = sec
	_set_act(Act.STAGGER)
	if was != Act.NONE and was != Act.STAGGER and was != Act.DASH: cast_broken.emit(was)

func _loosen() -> void: if act == Act.STAGGER: _set_act(Act.NONE)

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
	var k := (1.0 + Balance.RUSH_RUN * rush) * (1.0 + gear.speed + (gear.dash_run if clock < _fleet_until else 0.0))
	match act:
		Act.BOLT, Act.BLADE: k *= Balance.BOLT_MOVE
		Act.GUST: k *= 0.55
		Act.VORTEX, Act.RIFT: k *= Balance.PILLAR_MOVE
		Act.SWEEP: k *= Balance.SWEEP_MOVE
		Act.WAVE: k *= Balance.WAVE_MOVE
		Act.DRILL: k *= Balance.DRILL_MOVE
		Act.CHARGE: k *= Balance.FIREBALL_MOVE
		Act.FLAME: k *= Balance.FLAME_MOVE
		Act.PILLAR: k *= Balance.PILLAR_MOVE
		Act.PUNCH: k *= 0.45
		Act.SPELL: if casting: k *= casting.walk()
		Act.DRINK: k *= 0.40
		Act.STAGGER, Act.DEAD: k = 0.0
	if clock < _bolt_ready: k = minf(k, Balance.BOLT_MOVE)
	return k * (Balance.SHIELD_MOVE if shield else 1.0) * perfect.rush() * super()

func _darting() -> bool: return act == Act.DASH or casting != null and casting.carries()
func _dart() -> Vector3:
	if casting: return casting.carry()
	return _dash_dir * (dash_far() / Balance.DASH_TIME) * lerpf(1.4, 0.6, clampf(act_time / Balance.DASH_TIME, 0.0, 1.0))
