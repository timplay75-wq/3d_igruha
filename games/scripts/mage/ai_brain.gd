class_name AIBrain
extends Brain
## Маг-противник. Видит мир с задержкой реакции, ошибается в прицеле и упреждении, иногда зевает снаряд.
## Правила те же, что у игрока: он только нажимает те же «кнопки» в Intent.
##
## Как думает:
##   1. _observe   помнит, каким видел врага `reaction` секунд назад
##   2. _notice    замечает снаряды и метки на земле, один раз решает, успеет ли среагировать
##   3. _choose    когда свободен, оценивает планы (снаряды, фаербол, огнемёт, столб, кулаки, зелье, отдых)
##   4. _steer     выбирает, куда шагнуть: дистанция, опасность, стены, укрытие, огонь на земле
##   5. _dodge     рывок или щит, если шагом не уйти
##   6. _throw_worth  перед броском фаербола смотрит, где он взорвётся и кого заденет

enum Plan { NONE, BOLTS, FIREBALL, FLAME, PILLAR, MELEE, DRINK, RECOVER, BLADE, GUST, VORTEX, ICICLE, SHACKLES, HAIL, SHATTER, WALL, FROST, BEAM, BREATH, SPIKES,
	SWARM, FIREWALL, METEOR, RING, PHOENIX, DRILL, SWEEP, RIFT, WAVE, FAN, STEP, PULL, HURRICANE, HEAL, RAGE }   ## от сосульки до клыков ведёт IceWits, от роя до урагана MoreWits, лечит своих и злит их ShamanBrain
enum Drill { STAND, SHIELD, DODGE, FIGHT }   ## на тренировке: стоит, стоит под щитом, уворачивается, дерётся

class Seen:
	var t := 0.0
	var pos := Vector3.ZERO
	var vel := Vector3.ZERO
	var act := Mage.Act.NONE
	var spell := ""                  ## какой именно скилл, если он из своего файла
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
	var tries := 0
	var answered := false            ## уже решил, отвечать ли на него своей магией
	var armed_at := INF               ## когда увидит, что вихрь сейчас рванёт

const DIRS := 14
const LOG := 90

var lvl := AILevel.get_level(2)
var foe: Mage
var covers: Array[Vector3] = []   ## центры колонн, y = радиус
var view := Callable()            ## на сколько метров точка за краем экрана игрока. Не задано: экрана нет
var knows: Array[int] = [Plan.BOLTS, Plan.FIREBALL, Plan.FLAME, Plan.PILLAR, Plan.MELEE]   ## чем владеет
const SCHOOL_KNOWS := {              ## четыре скилла и щит, как у игрока, и кулаки
	AILevel.School.FIRE: [Plan.BOLTS, Plan.FIREBALL, Plan.FLAME, Plan.PILLAR, Plan.MELEE],
	AILevel.School.WIND: [Plan.BOLTS, Plan.BLADE, Plan.GUST, Plan.VORTEX, Plan.MELEE],
	AILevel.School.BOTH: [Plan.BLADE, Plan.FIREBALL, Plan.FLAME, Plan.VORTEX, Plan.MELEE],
	AILevel.School.COLD: [Plan.BLADE, Plan.SHACKLES, Plan.BEAM, Plan.VORTEX, Plan.MELEE],
	AILevel.School.ICE: [Plan.MELEE],      ## ледяные скиллы добавляет IceWits: у каждого уровня свои
}
var knows_shield := true
var bounds := Rect2()                 ## за это место не выходит, x и z. Пусто: ходит где хочет
var drill := Drill.FIGHT
var ice: IceWits                      ## голова ледяного мага
var more: MoreWits                    ## и новых скиллов огня и ветра
var lesson := Lesson.new()           ## на тренировке: какой скилл велено повторять

var plan := Plan.NONE
var plan_time := 0.0
var _shots := 0
var _want_charge := 1.0
var _lunged := false              ## в этом плане уже рвался вперёд
var _opening := false             ## первый ход боя у опытного мага всегда один и тот же
var _flame_for := 1.0
var _feinting := false
var _own: Array[Fighter] = []       ## свои, пока живы
var _backs := false                  ## среди них есть рыцари с мечами: за их спинами маг и держится
var _peers: Array[Fighter] = []      ## а это другие маги: от них он держится в стороне
var _mindful := false             ## в этом плане смотрит, чтобы их не задеть
var _careless := false            ## этот фаербол бросает не глядя
var _ball_at := Vector3.INF       ## куда лучше бросить фаербол; INF = хорошего броска сейчас нет
var _cut_off := false             ## столб ставит туда, куда враг будет уходить от первого
var _vortex: Vortex               ## последний поставленный
var _feed: Vortex                 ## огнемёт сейчас льёт не во врага, а в этот вихрь
var _bomb: Vortex                 ## полный фаербол бросит не во врага, а в этот вихрь рядом с ним
var _walled: IceWall              ## враг заперся за ледяной стеной, не обойти: бьёт по ней
var _escape_at := INF             ## когда опомнится от кулаков и отпрыгнет
var _swept := false               ## уже видел в этом бою взмах: близко больше не подпустит
var _melee_left := 0
var _gap := 0.8
var _save_for := Plan.NONE          ## копит ману на этот план
var _boost_until := 0.0           ## окно «добивай»: враг оглушён или щит сломан

var _log: Array[Seen] = []
var _log_i := 0
var _seen: Seen                   ## враг, каким маг его знает сейчас
var _last_pos := Vector3.ZERO     ## где видел в последний раз
var _lost := 0.0                  ## сколько не видит
var _at_well := false             ## стоит в источнике маны
var _now := 0.0
var _dt := 0.0
var edge := 1.2                   ## с каким запасом: на столько метров ближе края экрана
var _shown := true                ## маг сейчас виден на экране игрока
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
	ice = IceWits.new(self, mage)
	more = MoreWits.new(self, mage)
	_rng.randomize()
	_noise.seed = _rng.randi()
	_noise.frequency = 1.0
	for i in LOG: _log.append(Seen.new())
	_seen = _log[0]
	mage.bolt_fired.connect(func(_p: Projectile) -> void: _shots -= 1)
	mage.blade_fired.connect(func(_p: Projectile) -> void: _shots -= 1)
	mage.vortex_placed.connect(func(v: Vortex) -> void: _vortex = v)
	mage.hurt.connect(_on_hurt)
	mage.cast_broken.connect(func(_a: int) -> void: _end_plan(_rng.randf_range(0.1, 0.35)))
	mage.died.connect(func(_h: Hit) -> void: plan = Plan.NONE)

func fight(target: Mage, level: AILevel) -> void:
	foe = target
	lvl = level
	mage.potions_max = level.potions
	mage.swift = level.swift
	mage.dash_back = level.dash_back
	knows.assign(SCHOOL_KNOWS[level.school] + (IceWits.skills(level.rank) if level.school == AILevel.School.ICE else []) if level.kit.is_empty() else Spellbook.plans(level.kit))
	knows_shield = level.kit.is_empty() or level.kit.has("shield")
	if not foe.hurt.is_connected(_on_foe_hurt):
		foe.hurt.connect(_on_foe_hurt)
		foe.shield_broken.connect(func(_h: Hit) -> void: _boost_until = _now + 1.6)
		foe.swept.connect(func(_got: Array[Fighter], _lit: bool) -> void: _swept = true)

## Тренировка: повторяй этот скилл с такой паузой. Пусто: снова решай сам.
func teach(id: String, gap: float) -> void:
	if id != lesson.id: plan = Plan.NONE; _save_for = Plan.NONE
	lesson.give(id, gap, mage)

func restart() -> void:
	lesson.post = mage.global_position; lesson.restart()
	plan = Plan.NONE; _gap = _rng.randf_range(0.3, 0.9); _threats.clear(); _boost_until = 0.0; _quiet = 0.0; _lost = 0.0
	_aim = foe.global_position; _last_pos = foe.global_position; _pending_dash = Vector3.ZERO; _press_shield = false; _shield_need = 0.0
	_ball_at = Vector3.INF; _cut_off = false; _escape_at = INF; _swept = false; _feed = null; _bomb = null; _vortex = null; more._windy = false
	_strafe = 1.0 if _rng.randf() < 0.5 else -1.0
	_opening = lvl.habit > 0.6
	for s in _log: _snap(s)
	for p: int in [Plan.BOLTS, Plan.FIREBALL, Plan.FLAME, Plan.PILLAR, Plan.MELEE, Plan.BLADE, Plan.GUST, Plan.VORTEX] + IceWits.ID.keys() + MoreWits.ID.keys(): _style[p] = lerpf(_rng.randf_range(0.72, 1.35), 1.0, lvl.habit) * float(lvl.taste.get(p, 1.0))
	_guard = clampf(lvl.shield_skill * _rng.randf_range(0.6, 1.7), 0.0, 0.95)

func _on_hurt(h: Hit, _d: float) -> void:
	if h.kind != Hit.Kind.BURN and h.kind != Hit.Kind.POISON: _quiet = 0.0
	# первый кулак почти всегда неожиданный, а на следующие опытный маг уже не остаётся
	if h.kind == Hit.Kind.PUNCH and _escape_at == INF and _rng.randf() < lvl.dodge_big: _escape_at = _now + lvl.reaction * _rng.randf_range(0.8, 1.4)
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
	_own = Combat.fighters(mage).filter(func(m: Fighter) -> bool: return m != mage and m.alive() and not mage.against(m))
	_backs = _own.any(func(m: Fighter) -> bool: return m is Knight and not m is Archer)
	_peers = _own.filter(func(m: Fighter) -> bool: return m is Mage)
	# с запасом в шаг: пока он замахивается, край экрана не должен его спрятать
	_shown = not view.is_valid() or view.call(mage.global_position + (mage.global_position - foe.global_position).normalized() * edge) <= 0.0
	_observe(dt)
	if drill == Drill.STAND or drill == Drill.SHIELD:
		_aim = foe.global_position
		it.aim = _aim + Vector3.UP * Balance.CHEST
		it.ground = _aim
		it.shield = mage.shield != (drill == Drill.SHIELD) and (mage.shield or mage.mana > 40.0) and mage.act != Mage.Act.STAGGER
		lesson.walk_back(it, mage)
		lesson.run(it, dt, mage)
		return
	_notice()
	_tick_mood(dt)
	plan_time += dt
	_gap -= dt
	if not lesson.on() and drill != Drill.DODGE: ice.tick(dt); more.tick(it, dt)
	if plan == Plan.NONE and _gap <= 0.0 and (mage.act == Mage.Act.NONE): _choose()
	_steer_in -= dt
	if _steer_in <= 0.0:
		_steer_in = 0.05
		_move = _steer()
	it.move = Vector2(_move.x, _move.z)
	_dodge(it)
	_do_plan(it)
	_take_aim(it, dt)
	lesson.run(it, dt, mage, drill == Drill.DODGE or _seen.los and _foe_dist() < lesson.near() + 1.5)
	# бросок уходит ровно туда, куда маг смотрел, когда решался: доворот в этот миг бросал шар в колонну
	if mage.act == Mage.Act.CHARGE and not it.fireball or mage.act == Mage.Act.DRILL and not it.drill: it.aim = mage.chest() + mage.facing() * 8.0

# ================================================================ 1. глаза
func _snap(s: Seen) -> void:
	s.t = _now; s.pos = foe.global_position; s.vel = foe.velocity; s.act = foe.act; s.spell = foe.casting.id if foe.casting else ""; s.act_time = foe.act_time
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
		# слышно, куда он ушёл, иначе маг караулит пустое место: за углом или за ледяной стеной
		if _lost > 1.5: _last_pos = _last_pos.move_toward(foe.global_position, 3.0 * dt)

func _foe_dist() -> float: return _flat(_last_pos - mage.global_position).length()
func _flat(v: Vector3) -> Vector3: return Vector3(v.x, 0, v.z)
## Случай, который бывает примерно столько раз в секунду. От частоты тиков не зависит.
func _chance(per_second: float) -> bool: return _rng.randf() < per_second * _dt
## Враг занят тем, что сбивается любым попаданием.
func _foe_busy() -> bool:
	return _seen.los and (_seen.act == Mage.Act.CHARGE or _seen.act == Mage.Act.PILLAR or _seen.act == Mage.Act.DRINK or _seen.act == Mage.Act.FLAME or _seen.act == Mage.Act.VORTEX or _seen.act == Mage.Act.DRILL or _seen.act == Mage.Act.RIFT or _slow_spell())
## Колдует скилл из своего файла, и стоит при этом почти на месте. Ученик таких кастов не узнаёт.
func _slow_spell() -> bool: return lvl.reads > 0.0 and _seen.act == Mage.Act.SPELL and not _seen.spell in ["phoenix", "wind_step", "hurricane", "icicle"]
## Враг поливает огнемётом, и мы под струёй или рядом.
func _under_flame() -> bool:
	return _seen.los and _seen.act == Mage.Act.FLAME and _foe_dist() < foe.flame_range() + 1.2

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
		t.big = pr.kind == Projectile.Kind.FIREBALL or pr.kind == Projectile.Kind.WAVE or pr.heavy
		# замах фаербола и волны маг видел заранее, поэтому к броску готов
		var k := 0.55 if t.big else (0.8 if pr.cuts() else 1.0)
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
		if _rng.randf() < lvl.miss_mark: t.notice_at += _rng.randf_range(0.45, 1.1)
		_threats[p.get_instance_id()] = t

	for r in get_tree().get_nodes_in_group("rifts"):
		if _threats.has(r.get_instance_id()): continue
		var t := Threat.new()
		t.node = r
		t.big = true
		t.notice_at = _now + (0.0 if (r as Rift).source == mage else lvl.reaction * _rng.randf_range(0.6, 1.1))
		t.react = _rng.randf() < lvl.dodge_big
		_threats[r.get_instance_id()] = t
	for q in Combat.fields(mage):
		if _threats.has(q.get_instance_id()): continue
		var t := Threat.new()
		t.node = q
		t.big = true
		t.react = _rng.randf() < lvl.dodge_big
		t.notice_at = _now + (0.0 if q.source == mage else lvl.reaction * _rng.randf_range(0.7, 1.25))
		if q.source != mage and q.strikes_in() != INF and _rng.randf() < lvl.miss_mark: t.notice_at += _rng.randf_range(0.45, 1.1)      # метку удара зевает так же, как метку столба
		_threats[q.get_instance_id()] = t
	for v in Combat.vortexes(mage):
		if _threats.has(v.get_instance_id()):
			var known: Threat = _threats[v.get_instance_id()]
			if v.fuse >= 0.0 and known.armed_at == INF:
				known.armed_at = _now + lvl.reaction * _rng.randf_range(0.6, 1.1) * (0.4 if v.bomber == mage else 1.0)
				known.react = _rng.randf() < lvl.dodge_big
			continue
		var t := Threat.new()
		t.node = v
		t.dash_checked = true                                        # от вихря уходят пешком
		t.notice_at = _now + (0.0 if v.source == mage else lvl.reaction * _rng.randf_range(0.7, 1.25))
		_threats[v.get_instance_id()] = t

func _own_vortexes() -> Array[Vortex]:
	return Combat.vortexes(mage).filter(func(v: Vortex) -> bool: return v.source == mage)

func _tick_mood(dt: float) -> void:
	_mood_for -= dt
	if _mood_for <= 0.0:
		_mood_for = _rng.randf_range(3.0, 7.0)
		_mood = clampf(lvl.aggression + _rng.randf_range(-0.55, 0.5), lvl.mood.x, lvl.mood.y)
		if mage.hp < 35.0: _mood *= 0.6
	_strafe_for -= dt * (3.0 if _seen.act == Mage.Act.DRILL else 1.0)      # под прицелом сверла мечется
	if _strafe_for <= 0.0:
		_strafe_for = _rng.randf_range(0.35, 1.1) if lvl.nimble else _rng.randf_range(0.6, 2.2)
		if _rng.randf() < 0.65: _strafe = -_strafe
		if _rng.randf() < 0.12: _strafe *= 0.2
		else: _strafe = signf(_strafe)

# ================================================================ 3. что делать
## Сколько маны нужно, чтобы план имел смысл.
func _price(p: Plan) -> float:
	if IceWits.has(p): return ice.price(p)
	if MoreWits.has(p): return more.price(p)
	match p:
		Plan.FIREBALL: return 58.0
		Plan.FLAME: return 48.0
		Plan.PILLAR: return Balance.PILLAR_COST + 4.0
		Plan.BOLTS: return 22.0
		Plan.BLADE: return Balance.BLADE_COST * 1.5
		Plan.GUST: return Balance.GUST_COST
		Plan.VORTEX: return Balance.VORTEX_COST + 8.0
	return 0.0

## С чего начинает бой опытный маг со случайным набором.
func _first() -> Plan:
	for p: Plan in [Plan.VORTEX, Plan.SHACKLES, Plan.METEOR, Plan.FIREWALL, Plan.FIREBALL, Plan.SWARM, Plan.ICICLE, Plan.DRILL]: if knows.has(p): return p
	return Plan.NONE

func _choose() -> void:
	if lesson.on(): return
	if drill == Drill.DODGE: _begin(Plan.RECOVER); return
	if _opening:
		_opening = false
		var first := _first() if not lvl.kit.is_empty() else ice.opening() if ice.on() else Plan.VORTEX if knows.has(Plan.VORTEX) else Plan.FIREBALL
		if knows.has(first): _begin(first); return
	var d := _foe_dist()
	var m := mage.mana
	var los := _seen.los
	var fresh := _lost < 1.3
	var boost := 1.0 if _now < _boost_until else 0.0
	var push := _mood + clampf((_quiet - 6.0) * 0.08, 0.0, 0.6)
	var busy := 1.0 if _foe_busy() else 0.0
	var under_fire := 1.0 if _incoming() > 0 else 0.0
	var foe_dry := 1.0 if _seen.mana < 25.0 else 0.0
	var foe_slow := _chosen_slow()
	var foe_shield := 1.0 if _seen.shield else 0.0
	# враг быстро идёт на меня: метка окажется у него под ногами
	var closing := clampf(-_flat(_seen.vel).dot(_flat(_last_pos - mage.global_position).normalized()) / Balance.SPEED, 0.0, 1.0) if los else 0.0
	var burnt := 1.0 if _under_flame() else 0.0
	var reach := mage.flame_range()
	var fire_wall := Combat.burns_bolt(mage, mage.global_position, _last_pos)
	var u := {}
	if los and not fire_wall:
		u[Plan.BOLTS] = (0.34 if d < 14.0 else 0.2) + 0.12 * push + busy * 0.6 * lvl.punish + foe_dry * 0.15 - foe_shield * 0.25 + boost * 0.1 + burnt * (1.0 - foe_shield) * lvl.punish
	if fresh:
		u[Plan.FIREBALL] = (0.50 if d > 4.5 else 0.12) + 0.10 * push + foe_shield * 0.40 + foe_dry * 0.22 * lvl.punish + boost * 0.40 + (0.12 if not los else 0.0) - under_fire * (0.0 if mage.shield else 0.22) - busy * 0.2 - burnt * 0.3 + (0.2 if fire_wall else 0.0)
		u[Plan.PILLAR] = (0.34 if d > 2.4 and d < 12.5 else 0.05) + foe_slow * 0.32 * lvl.punish + (0.35 if not los else 0.0) + foe_shield * (0.35 if Balance.PILLAR_BREAKS_SHIELD else 0.08) + (closing * 0.35 * lvl.punish if d > 2.6 and d < 7.5 else 0.0)
		# пока мага не видно, столб взялся бы для игрока из ниоткуда
		if not _shown: u.erase(Plan.PILLAR)
		var cornered := 0.2 if Place.now.over(_last_pos, 2.55) > 0.0 else 0.0
		u[Plan.FLAME] = ((0.62 if d < reach - 1.2 else 0.36) if d < reach + 2.6 and los else 0.0) * (0.45 + 0.85 * push) + cornered + boost * 0.25 + foe_shield * 0.22
		u[Plan.MELEE] = (0.85 if d < 2.2 else (0.36 if d < 7.0 else 0.08)) * (0.4 + 0.8 * push) + busy * 0.55 * lvl.punish * (1.0 if d < 3.0 or d < 7.0 and mage.dash_charges >= 1.0 else 0.0) + (0.30 if m < 24.0 and foe_dry > 0.0 else 0.0) - (0.5 if _seen.act == Mage.Act.FLAME and d > 2.5 else 0.0)
	if _walled: u[Plan.BOLTS] = 0.45; u[Plan.FIREBALL] = 0.6
	if los:
		var burning := 0.25 if foe.burn_left > 0.6 and Balance.WIND_FEEDS_FIRE else 0.0
		# шустрый наскакивает, когда есть оба рывка: на один вперёд, на другой назад. Между наскоками держится подальше
		var leap := lvl.nimble and mage.dash_charges >= 2.0
		var arm := Balance.BLADE_RANGE - 0.6 + (Balance.DASH_DISTANCE if leap else 0.0)
		u[Plan.BLADE] = ((0.34 if lvl.nimble and not leap else 0.52) if d < arm else (0.2 if d < arm + 2.6 else 0.0)) + 0.18 * push + busy * 0.6 * lvl.punish + foe_dry * 0.15 - foe_shield * 0.25 + burning * lvl.punish
		# порыв: разорвать дистанцию, сбить каст, а главное вбросить врага в огонь или в вихрь
		var near := Balance.GUST_RANGE - 0.8 + (Balance.DASH_DISTANCE if lvl.nimble and mage.dash_charges >= 1.0 else 0.0)
		u[Plan.GUST] = ((0.6 if lvl.nimble else 0.42) if d < near else 0.0) * (1.0 + busy * 1.6 * lvl.punish + (0.7 if d < 2.4 else 0.0) + burnt) * (0.35 if foe.braced() else 1.0) + (0.45 * lvl.punish if d < Balance.GUST_RANGE - 0.5 and _blows_into_harm() else 0.0)
	var mine := _own_vortexes()
	if fresh and mine.size() < lvl.vortexes and knows.has(Plan.VORTEX):
		u[Plan.VORTEX] = (0.46 if d > 2.2 and d < 11.0 and los else 0.06) + foe_slow * 0.2 * lvl.punish + 0.1 * push + foe_shield * 0.15 + (0.12 if knows.has(Plan.FLAME) and m > 78.0 else 0.0)
	# враг возле моего вихря: фаербол туда взорвётся сильнее
	if u.has(Plan.FIREBALL) and _bomb_near_foe(): u[Plan.FIREBALL] += 0.45 * lvl.punish
	ice.weigh(u, d, push, boost)
	more.weigh(u, d, push, boost)
	if mage.hp < 58.0 and mage.potions > 0:
		var safe := d > 7.5 or not los or _seen.mana < 14.0 or boost > 0.0
		u[Plan.DRINK] = (0.45 + (1.0 - mage.hp / 58.0) * 1.1) * (1.2 if safe else 0.75)
	if mage.hp < 35.0: u[Plan.RECOVER] = 0.35
	# герой вышел за дверь: сквозь стены не колдует
	if not los and _beyond(_last_pos) > 0.5: u = {Plan.DRINK: u[Plan.DRINK]} if u.has(Plan.DRINK) else {}
	for k: int in _style:
		if not knows.has(k): u.erase(k)
		elif u.has(k): u[k] *= _style[k]
	# рядом со своими: сам вперёд не лезет и не бьёт по месту, где они стоят
	if not _own.is_empty():
		if u.has(Plan.MELEE) and d > 2.5 and _backs and lvl.temper != AILevel.Temper.BOLD: u[Plan.MELEE] *= 0.3
		if _spares():
			if u.has(Plan.BOLTS) and _own_on_way(mage.global_position, _last_pos, 0.3): u[Plan.BOLTS] *= 0.5
			if u.has(Plan.BLADE) and _own_on_way(mage.global_position, _last_pos, Balance.BLADE_WIDTH): u[Plan.BLADE] *= 0.4
			if u.has(Plan.FLAME) and _own_near(d, 24.0): u[Plan.FLAME] *= 0.2
			if u.has(Plan.GUST) and _own_near(Balance.GUST_RANGE, Balance.GUST_ANGLE): u[Plan.GUST] *= 0.4
			if u.has(Plan.PILLAR) and _own_at(_last_pos, _mark() + 0.4): u[Plan.PILLAR] *= 0.25
			if u.has(Plan.VORTEX) and _own_at(_last_pos, 4.0): u[Plan.VORTEX] *= 0.2 if _peers.is_empty() else 0.05
	var best := -9.0
	var pick := Plan.RECOVER
	for k: int in u:
		var s: float = u[k] * lerpf(_rng.randf_range(0.7, 1.35), 1.0, lvl.habit * 0.7)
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

## Враг почти стоит: колдует, пьёт или оглушён.
func _chosen_slow() -> float: return 1.0 if _slow_spell() or _seen.act in [Mage.Act.CHARGE, Mage.Act.DRILL, Mage.Act.DRINK, Mage.Act.FLAME, Mage.Act.PILLAR, Mage.Act.STAGGER] else 0.0

## Смотрит ли сейчас, не заденет ли своих. Когда магов несколько, смотрит почти всегда и ученик, иначе они перебьют свой отряд раньше героя.
func _spares() -> bool: return not _own.is_empty() and _rng.randf() < (lvl.mates if _peers.is_empty() else maxf(lvl.mates, 0.9))
## Стоит ли кто из своих на пути от a до b.
func _own_on_way(a: Vector3, b: Vector3, wide: float) -> bool:
	return _own.any(func(m: Fighter) -> bool:
		var p := _flat(m.global_position)
		return Geometry3D.get_closest_point_to_segment(p, _flat(a), _flat(b)).distance_to(p) < wide + m.hit_radius())
func _own_at(at: Vector3, r: float) -> bool: return _own.any(func(m: Fighter) -> bool: return _flat(m.global_position - at).length() < r)
## Кто из своих ближе far и не дальше angle градусов от направления на врага.
func _own_near(far: float, angle: float) -> bool:
	var way := _flat(_last_pos - mage.global_position)
	return _own.any(func(m: Fighter) -> bool:
		var to := _flat(m.global_position - mage.global_position)
		return to.length() < far and rad_to_deg(way.angle_to(to)) < angle)

## За спиной у врага горящая земля, вихрь или камень, о который его ударит.
func _blows_into_harm() -> bool:
	var dir := _flat(_last_pos - mage.global_position).normalized()
	if Balance.SLAM_AT < 100.0 and Combat.free_distance(mage, _last_pos + Vector3.UP * Balance.CHEST, dir, 2.0) < 1.9: return true
	return Balance.WIND_FEEDS_FIRE and Combat.fire_on_way(mage, mage.global_position, _last_pos + dir * 2.0) > 0.5 or Combat.vortex_on_way(mage, _last_pos, _last_pos + dir * 2.5) != null

## Вихрь возле врага, мой или, если умею читать чужую магию, его собственный, проживёт до полного фаербола, и я сам не попаду под взрыв.
func _bomb_near_foe() -> Vortex:
	if not Balance.WIND_FEEDS_FIRE or Balance.VORTEX_BOOM_AT > 1.0 or mage.mana < 56.0: return null
	for v in Combat.vortexes(mage):
		if v.source != mage and lvl.reads <= 0.0: continue
		if v.fuse < 0.0 and v.time_left() > Balance.FIREBALL_CHARGE * 1.15 + 0.4 and _flat(v.global_position - _last_pos).length() < v.boom_radius() * 0.55 and _flat(v.global_position - mage.global_position).length() > v.boom_radius() * 0.8: return v
	return null

func _begin(p: Plan) -> void:
	plan = p
	_feed = null
	_bomb = null
	_vortex = null
	_lunged = false
	_mindful = _spares()
	plan_time = 0.0
	_lead = clampf(lvl.lead + _rng.randf_range(-0.35, 0.2), 0.0, 1.1)
	if IceWits.has(p): ice.begin(p)
	if MoreWits.has(p): more.begin(p)
	match p:
		Plan.BOLTS: _shots = _rng.randi_range(1, 3) + int(_mood * 2.0) + (1 if _foe_busy() else 0)
		Plan.BLADE: _shots = 1 + int(_mood * 1.6)
		Plan.FIREBALL:
			var most := clampf((mage.mana - 12.0) / 42.0, 0.3, 1.0)
			_want_charge = most if (_seen.shield or _now < _boost_until + 0.5) else minf(most, _rng.randf_range(0.55, 1.15))
			_feinting = _rng.randf() < lvl.feint and mage.dash_charges >= 2.0
			_careless = _walled != null or _rng.randf() < lvl.careless * (1.0 if _peers.is_empty() else 0.2)
			_ball_at = Vector3.INF
			if _rng.randf() < lvl.combo + 0.35: _bomb = _bomb_near_foe()
			if _bomb and _mindful and _own_at(_bomb.global_position, _bomb.boom_radius() + 1.0): _bomb = null
			if _bomb: _want_charge = 1.0; _feinting = false; _careless = false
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

## Связка: столб заставляет врага уйти, и туда же летит быстрый фаербол или второй столб.
func _after_pillar() -> void:
	_boost_until = maxf(_boost_until, _now + 0.5)
	if _cut_off or _rng.randf() > lvl.combo: _cut_off = false; _end_plan(0.08); return
	if knows.has(Plan.PILLAR) and mage.mana > Balance.PILLAR_COST + 30.0 and _rng.randf() < 0.45:
		_begin(Plan.PILLAR)
		_cut_off = true
	elif knows.has(Plan.FIREBALL) and mage.mana > 34.0:
		_begin(Plan.FIREBALL)
		_want_charge = minf(_rng.randf_range(0.35, 0.6), (mage.mana - 8.0) / 42.0)
		_feinting = false
	elif more.follow(Plan.PILLAR): pass
	else: _end_plan(0.08)

## Связка: порыв сбил и отбросил, и сразу разрез.
func _after_gust() -> void:
	if knows.has(Plan.BLADE) and mage.mana > Balance.BLADE_COST and _rng.randf() < lvl.combo + (0.4 if lvl.nimble else 0.1):
		_begin(Plan.BLADE)
		_shots = 1 + (1 if _mood > 0.5 else 0)
	elif more.follow(Plan.GUST): pass
	else: _end_plan(0.15)
	_boost_until = maxf(_boost_until, _now + 0.5)

## Шустрый маг не идёт к врагу, а прыгает: раз за план, если до удара не хватает одного рывка.
func _lunge(d: float, reach: float) -> bool:
	if not lvl.nimble or _lunged or not _seen.los or d < reach or d > reach + Balance.DASH_DISTANCE or mage.dash_charges < 1.0 or mage.act != Mage.Act.NONE: return false
	_lunged = true
	var there := _flat(_last_pos - mage.global_position).normalized()
	if _lands_in_fire(there): return false
	_pending_dash = there
	return true

## Связка: в свой вихрь вливает огнемёт, пока тот рядом.
func _after_vortex() -> void:
	var v := _vortex
	if is_instance_valid(v) and not v.over and Balance.WIND_FEEDS_FIRE and knows.has(Plan.FLAME) and mage.mana > 34.0 and _rng.randf() < lvl.combo + 0.35:
		_begin(Plan.FLAME)
		_feed = v
		_flame_for = _rng.randf_range(0.6, 1.1)
	elif is_instance_valid(v) and not lvl.kit.is_empty() and more.follow(Plan.VORTEX): pass
	else: _end_plan(0.1)

func _raise_shield(sec: float) -> void:
	_shield_need = maxf(_shield_need, _now + sec)
	_press_shield = true

func _end_plan(gap := -1.0) -> void:
	plan = Plan.NONE
	_cut_off = false
	_feed = null
	_bomb = null
	_gap = gap if gap >= 0.0 else lvl.gap * _rng.randf_range(0.4, 1.4) * lerpf(1.3, 0.6, _mood)
	if _now < _boost_until: _gap *= 0.3

func _do_plan(it: Intent) -> void:
	var d := _foe_dist()
	var los := _seen.los
	if IceWits.has(plan): ice.run(plan, it)
	elif MoreWits.has(plan): more.run(plan, it)
	match plan:
		Plan.BOLTS:
			if _shots <= 0 or mage.mana < Balance.BOLT_COST or plan_time > 3.5: _end_plan()
			elif _walled: it.bolt = _aim_ok(9.0)
			elif _lost > 0.35 or Combat.burns_bolt(mage, mage.global_position, _last_pos): _end_plan(0.15)
			elif d < 1.9 and knows.has(Plan.MELEE) and _chance(6.0): _begin(Plan.MELEE)
			elif _mindful and _own_on_way(mage.global_position, _last_pos, Balance.BOLT_RADIUS + 0.15): it.bolt = false
			else: it.bolt = los and _aim_ok(9.0) and Combat.free_distance(mage, mage.chest(), mage.facing(), d) > d - 0.7
		Plan.FIREBALL:
			if mage.act != Mage.Act.CHARGE and plan_time > 0.35: _end_plan(); return
			it.fireball = true
			var c := mage.charge
			if _feinting and c > 0.22:
				_pending_dash = _side_dash()
				_feinting = false
				_end_plan(0.05)
				return
			if _bomb and (not is_instance_valid(_bomb) or _bomb.over or _bomb.fuse >= 0.0): _bomb = null
			if _bomb:
				var off := _flat(_bomb.global_position - mage.global_position).length()
				if c >= maxf(0.9, Balance.VORTEX_BOOM_AT) and _aim_ok(7.0) and off > _bomb.boom_radius() * 0.75 and not (_mindful and _own_at(_bomb.global_position, _bomb.boom_radius() + 1.0)) and _flat(_bomb.global_position - _last_pos).length() < _bomb.boom_radius() * 0.7: it.fireball = false
				elif c >= 1.0 and _ball_waits() > 0.8: _bomb = null
			elif _careless:
				# не смотрит, что впереди: иногда колонна, иногда враг слишком близко и взрыв достанет обоих
				if d < 2.6 and c > 0.1: it.fireball = false
				elif c >= _want_charge and ((los or _walled) and _aim_ok(6.0 + (plan_time - 1.5) * 4.0) or plan_time > 3.2): it.fireball = false
			else:
				var pressed := d < 3.4 and c > 0.15 or c > 0.35 and los and (_seen.act == Mage.Act.STAGGER or _under_flame())
				if (c >= _want_charge or pressed) and _throw_worth(mage.facing(), c, _ball_target(c)) > 0.22: it.fireball = false
				elif _ball_waits() > 1.4 or mage.mana < 2.0:
					# хорошего броска не вышло: рывок сбрасывает заряд, а без рывка бросаем туда, где взрыв никого не заденет
					if mage.dash_charges >= 1.0:
						_pending_dash = _side_dash()
						_end_plan(0.1)
						return
					it.fireball = _hurts_us(_boom_at(mage.facing(), c, Vector3.INF), c)
			if not it.fireball and mage.act_time >= Balance.FIREBALL_MIN:
				# разрез вдогонку раздует собственный шар, если тот не слабее
				if lvl.reads > 0.0 and not _bomb and knows.has(Plan.BLADE) and c > 0.7 and d > 5.5 and mage.mana > Balance.BLADE_COST + 4.0 and Balance.WIND_OWN == 0 and _rng.randf() < lvl.combo and Laws.contest(Balance.BLADE_MIGHT, Balance.BALL_MIGHT + c) < 0:
					_begin(Plan.BLADE); _shots = 1
				else: _end_plan()
		Plan.BLADE:
			if _shots <= 0 or mage.mana < Balance.BLADE_COST or plan_time > 2.8 or _lost > 0.35:
				# шустрый порезал и тут же отскочил
				if lvl.nimble and _shots <= 0 and mage.dash_charges >= 1.0 and _now > _boost_until:
					if d < 5.5: _pending_dash = _away()
					_end_plan(_rng.randf_range(0.7, 1.2))
				else: _end_plan()
			elif _lunge(d, Balance.BLADE_RANGE - 0.6): pass
			elif d < 1.9 and knows.has(Plan.MELEE) and _chance(4.0): _begin(Plan.MELEE)
			elif _mindful and _own_on_way(mage.global_position, _last_pos, Balance.BLADE_WIDTH + 0.15): it.blade = false
			else: it.blade = los and d < Balance.BLADE_RANGE + 0.3 and _aim_ok(10.0) and Combat.free_distance(mage, mage.chest(), mage.facing(), d) > d - 0.7
		Plan.GUST:
			if _lunge(d, Balance.GUST_RANGE - 1.2): pass
			elif mage.act != Mage.Act.GUST and mage.act != Mage.Act.DASH and (plan_time > 0.9 or d > Balance.GUST_RANGE): _end_plan(0.1)
			elif mage.act == Mage.Act.GUST:
				if mage.act_time > 0.2: _after_gust()
			else: it.gust = _aim_ok(16.0)
		Plan.VORTEX:
			if mage.act == Mage.Act.VORTEX: pass
			elif _vortex != null: _after_vortex()
			elif plan_time > 1.0: _end_plan(0.1)
			else: it.vortex = _aim_ok(14.0) and Combat.free_distance(mage, mage.chest(), mage.facing(), 3.5) > 3.0
		Plan.FLAME when _feed != null:
			if not is_instance_valid(_feed) or _feed.over: _end_plan(0.05); return
			var gone := _flat(_feed.global_position - mage.global_position).length() > mage.flame_range() + 0.6
			if gone or _feed.heat > 0.95 or plan_time > _flame_for + 0.3 or mage.mana < 5.0: _end_plan(0.1)
			else: it.flame = mage.act == Mage.Act.FLAME or _aim_ok(20.0)
		Plan.FLAME:
			if d > mage.flame_range() + 0.8 and plan_time > 0.5 or plan_time > _flame_for + 0.3 or mage.mana < 5.0 or _lost > 0.25: _end_plan()
			elif mage.act != Mage.Act.FLAME and plan_time > 0.7: _end_plan()
			elif _mindful and _own_near(d, 22.0): _end_plan(0.2)
			else: it.flame = mage.act == Mage.Act.FLAME or (d < mage.flame_range() - 0.4 and _aim_ok(20.0))
			if plan == Plan.FLAME and _seen.los and d < mage.flame_range() - 0.5 and mage.mana > 25.0 and plan_time > _flame_for and _chance(1.2): _flame_for += 0.4
		Plan.PILLAR:
			if mage.act != Mage.Act.PILLAR and not _shown: _end_plan(0.2)
			elif plan_time < 0.1: it.pillar = true
			elif mage.act != Mage.Act.PILLAR and plan_time > 0.2: _after_pillar()
		Plan.MELEE:
			if d < 1.75:
				it.punch = mage.act != Mage.Act.PUNCH or mage.act_time > 0.16
				if mage.act == Mage.Act.PUNCH and mage.punch_index == 2 or _melee_left <= 0: _end_plan(0.12)
			elif d > 3.0 and d < 6.5 and mage.dash_charges >= 1.0 and los and (_foe_busy() or _chance(0.5 + _mood)):
				var there := _flat(_last_pos - mage.global_position).normalized()
				if not _lands_in_fire(there): _pending_dash = there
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
			elif drill == Drill.DODGE: pass
			elif _foe_busy() and mage.mana > 18.0 and _quick(d) != Plan.NONE and _chance(lvl.punish * 3.0): _begin(_quick(d))
			elif d < 2.0 and knows.has(Plan.MELEE) and _chance(3.6): _begin(Plan.MELEE)
	if not knows_shield: _press_shield = false; return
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

## Чем быстро наказать за каст.
func _quick(d: float) -> Plan:
	for p: Plan in [Plan.BOLTS, Plan.ICICLE, Plan.SWARM, Plan.BLADE]: if knows.has(p) and (p != Plan.BLADE or d < Balance.BLADE_RANGE): return p
	return Plan.NONE

# ================================================================ 4. куда шагнуть
func _want_dist() -> float:
	var want := lerpf(10.0, 5.0, _mood)
	if drill == Drill.DODGE: return want
	if lesson.on(): return lesson.near()
	match plan:
		Plan.MELEE: return 0.9
		Plan.FLAME: return mage.flame_range() * 0.53
		Plan.FIREBALL: want = 9.0
		Plan.PILLAR: want = 8.0
		Plan.VORTEX: want = 6.5
		Plan.BLADE: want = Balance.BLADE_RANGE * 0.72
		Plan.GUST: return Balance.GUST_RANGE * 0.55
		Plan.BOLTS: want = lerpf(10.0, 6.2, _mood)
		Plan.DRINK: want = 12.0
		Plan.RECOVER: want = 11.5 if mage.hp < 40.0 or _save_for == Plan.NONE else (5.5 if _save_for == Plan.FLAME else lerpf(10.0, 7.0, _mood))
	if IceWits.has(plan): want = ice.want_dist(plan)
	if MoreWits.has(plan):
		want = more.want_dist(plan)
		if MoreWits.close(plan): return want
	# пока есть рыцари, маг держится за их спинами. Напористый лезет вперёд и при них
	if _backs and plan != Plan.BLADE and lvl.temper != AILevel.Temper.BOLD: want = maxf(want, 8.0)
	if plan != Plan.DRINK and mage.hp >= 40.0: want = minf(want, lvl.keeps.y)
	want = maxf(want, minf(lvl.keeps.x, Balance.BLADE_RANGE * 0.9) if plan == Plan.BLADE else lvl.keeps.x)
	# опытный маг не стоит на длине струи, пока врагу есть чем жечь
	if lvl.punish > 0.5 and _seen.mana > 25.0 and plan != Plan.BLADE and not knows.has(Plan.BLADE) and lvl.temper != AILevel.Temper.BOLD: want = maxf(want, foe.flame_range() + 1.0)
	return want

func _steer() -> Vector3:
	var me := mage.global_position
	var foe_at := _last_pos
	var to := _flat(foe_at - me)
	var d := maxf(to.length(), 0.01)
	var fwd := to / d
	var tan := Vector3(-fwd.z, 0, fwd.x) * _strafe
	var want := _want_dist()
	var speed := Balance.SPEED * mage.swift * maxf(mage.move_mult(), 0.2)
	var hide: bool = (plan == Plan.DRINK or plan == Plan.RECOVER and mage.hp < 45.0) or ((_seen.act == Mage.Act.CHARGE or _seen.act == Mage.Act.DRILL) and _seen.charge > 0.35 and lvl.cover > 0.3 and plan != Plan.MELEE)
	var hide_at := _cover_spot() if hide and _rng.randf() < 0.3 + lvl.cover else Vector3.INF
	# ледяная стена закрыла врага: пойти к ближнему её краю
	var way := IceWall.route(mage, _flat(me), _flat(foe_at)) if _lost > 0.3 and hide_at == Vector3.INF else [_flat(foe_at), 0.0]
	var round_ := _flat(way[0] - me).normalized() if way[0] != _flat(foe_at) else Vector3.ZERO
	_walled = IceWall.in_way(mage, foe_at) if way[1] == INF else null
	var w_strafe := 0.9
	if plan == Plan.MELEE: w_strafe = 0.15 + (0.5 if d > 3.0 else 0.0)
	elif plan == Plan.FLAME: w_strafe = 0.35
	elif plan == Plan.RECOVER: w_strafe = 0.6
	# прямо к врагу не пройти или его не видно: идём в обход, как показывает карта
	var via := Place.now.toward(me, foe_at, mage.hit_radius(), _strafe) if Place.now.maze and (d > want + 0.6 or _lost > 0.6) else foe_at
	var detour := _flat(via - me).normalized() if via.distance_to(foe_at) > 0.5 else Vector3.ZERO
	# мана кончается, а рядом источник: туда, если герой не стоит на дороге. Ученик про источник не думает
	var well := Place.now.well(me) if lvl.cover > 0.3 and plan != Plan.MELEE and mage.mana < (75.0 if plan == Plan.RECOVER or _at_well else 40.0) else Vector3.INF
	_at_well = well != Vector3.INF and _flat(well - me).length() < 1.6
	if well != Vector3.INF and not _at_well: well = Place.now.toward(me, well, mage.hit_radius(), _strafe)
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
		if detour != Vector3.ZERO: s += dir.dot(detour) * 2.2 - maxf(0.0, want - 0.9 - dist) * 0.75
		else: s -= maxf(0.0, absf(dist - want) - (0.2 if plan == Plan.MELEE else 0.9)) * (1.6 if plan == Plan.MELEE else 0.75)
		if well != Vector3.INF: s -= clampf(_flat(well - p).length() - 1.0, 0.0, 6.0) * 0.6
		s += dir.dot(tan) * w_strafe + dir.dot(round_) * 2.2
		s += dir.dot(_move) * 0.35
		if i == DIRS: s -= 0.35                                       # стоять на месте человеку скучно
		# стены и край
		if i < DIRS:
			var free := Place.now.room(mage, dir, 1.7)
			if free < 1.7: s -= (1.7 - free) * 1.8
		s -= Place.now.over(p, 1.75) * 1.4
		s -= _beyond(p) * 4.0
		if view.is_valid(): s -= minf(view.call(p), 4.0) * 1.1
		# двое магов рядом это подарок для одного фаербола
		for q in _peers: s -= maxf(0.0, 4.5 - _flat(q.global_position - p).length()) * 0.55
		# укрытие
		if hide_at != Vector3.INF:
			s -= _flat(hide_at - p).length() * 0.9
		elif plan == Plan.BOLTS or plan == Plan.FIREBALL or _lost > 0.8:
			# с готовым фаерболом выходим туда, откуда до врага ничего не мешает
			var hurry := 0.6 + 1.6 * minf(1.0, mage.charge / _want_charge) if plan == Plan.FIREBALL and not _careless else 1.1
			if Combat.wall_between(mage, p + Vector3.UP, foe_at + Vector3.UP) or plan == Plan.BOLTS and Combat.burns_bolt(mage, p, foe_at): s -= hurry
			elif _mindful and _own_on_way(p, foe_at, 0.35): s -= hurry * 0.8
		s -= _danger(p, dir * speed) * 1.0
		s += _rng.randf() * 0.12
		if s > best: best = s; out = dir
	if plan == Plan.FIREBALL and not _careless: _search_ball()
	return out

## Насколько опасно идти с такой скоростью: снаряды, метки, струя огня.
func _danger(p: Vector3, vel: Vector3) -> float:
	var me := mage.global_position
	var sum := Place.now.danger(me, vel)
	for id: int in _threats:
		var t: Threat = _threats[id]
		if _now < t.notice_at or not is_instance_valid(t.node): continue
		if t.node is Projectile:
			sum += _projectile_danger(t.node as Projectile, me, vel)
		elif t.node is Vortex: sum += _vortex_danger(t.node as Vortex, me, vel)
		elif t.node is Rift: sum += _rift_danger(t.node as Rift, me, vel)
		elif t.node is FirePillar: sum += _fire_danger(t.node as FirePillar, me, vel)
		else: sum += (t.node as Field).danger(me, vel, mage.hit_radius())
	# в группе маг, как и рыцари, уходит с линии ещё по замаху. Один на один тоже, но хуже: там у него только своя голова
	if Balance.KNIGHT_READS and _seen.los and _seen.act == foe.act: sum += Danger.cast(foe, mage.hit_radius(), me, vel) * lvl.dodge_big * (0.6 * lvl.reads if _own.is_empty() else 1.0)
	if _seen.los and _seen.act == Mage.Act.FLAME:
		var off := _flat(p - _seen.pos)
		var deep := foe.flame_range() + 1.0 - off.length()
		if deep > 0.0:
			var ang := rad_to_deg(Vector3(sin(_seen.yaw), 0, cos(_seen.yaw)).angle_to(off))
			if ang < 34.0: sum += (1.0 - ang / 34.0) * 3.0 + deep * lerpf(0.2, 0.7, lvl.punish)
	return sum

func _fire_danger(z: FirePillar, me: Vector3, vel: Vector3) -> float: return Danger.fire(z, me, vel, lvl.fire_care)
func _rift_danger(r: Rift, me: Vector3, vel: Vector3) -> float: return Danger.rift(r, Balance.RIFT_THICK + mage.hit_radius() + 0.3, me, vel)
func _vortex_danger(v: Vortex, me: Vector3, vel: Vector3) -> float:
	if v.fuse >= 0.0:
		return Danger.vortex(v, me, vel, 1.0) if _now >= (_threats[v.get_instance_id()] as Threat).armed_at else 0.0
	return Danger.vortex(v, me, vel, lerpf(0.4, 1.0, lvl.fire_care))
func _projectile_danger(pr: Projectile, me: Vector3, vel: Vector3) -> float: return Danger.projectile(pr, mage.hit_radius(), me, vel, lvl.dodge_bolt)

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
		if Place.now.over(spot, 0.75) > 0.0: continue
		var dist := _flat(spot - mage.global_position).length()
		if _flat(spot - _last_pos).length() < 4.0: continue
		if dist < bd: bd = dist; best = spot
	return best

# ================================================================ 5. увернуться
func _dodge(it: Intent) -> void:
	if _pending_dash != Vector3.ZERO:
		it.move = Vector2(_pending_dash.x, _pending_dash.z)
		it.dash = true
		it.fireball = mage.act == Mage.Act.CHARGE         # отпустит кнопку в этот же миг, и заряд улетит куда попало
		_pending_dash = Vector3.ZERO
		return
	if mage.act == Mage.Act.STAGGER or mage.act == Mage.Act.DASH: return
	if _now >= _escape_at:
		_escape_at = INF
		if _foe_dist() < 2.8 and mage.dash_charges >= 1.0: _go_dash(it, _away()); return
	if not lesson.on() and knows.has(Plan.GUST) and _gust_back(it): return
	if not lesson.on() and drill != Drill.DODGE and more.answer(it): return
	# сверло летит быстрее любой реакции, поэтому рваться вбок надо, пока враг его докручивает
	if _seen.los and _seen.act == Mage.Act.DRILL and _seen.charge > 0.85 and mage.dash_charges >= 1.0 and _chance(2.4 * lvl.dodge_big): _go_dash(it, _side_dash()); return
	# взмах: кто успел заметить замах, отскакивает, а опытный маг, увидев его раз, близко уже не подпускает
	if _seen.act == Mage.Act.SWEEP and _seen.act_time + lvl.reaction < Balance.SWEEP_WINDUP and _foe_dist() < Balance.SWEEP_RANGE + 0.5 and mage.dash_charges >= 1.0 and _chance(14.0 * lvl.dodge_big): _go_dash(it, _away()); return
	if _swept and lvl.punish > 0.4 and plan != Plan.MELEE and plan != Plan.FLAME and _seen.mana > Balance.SWEEP_COST and _foe_dist() < Balance.SWEEP_RANGE + 0.6 and mage.dash_charges >= 1.0 and _chance(3.0 * lvl.dodge_big): _go_dash(it, _away()); return
	var speed := Balance.SPEED * mage.swift * maxf(mage.move_mult(), 0.2)
	for id: int in _threats:
		var t: Threat = _threats[id]
		if is_instance_valid(t.node) and t.node is Vortex and _now >= t.armed_at and t.react and t.tries < 2 and mage.dash_charges >= 1.0:
			# вихрь сейчас рванёт: прочь от середины, хоть до края круга и не достать
			var storm := t.node as Vortex
			var out := _flat(mage.global_position - storm.global_position)
			if not storm.over and out.length() < storm.boom_radius() + 0.3:
				t.tries += 1
				_go_dash(it, _open_dir(out.normalized() if out.length() > 0.2 else _away()))
				return
		if t.dash_checked or _now < t.notice_at or not is_instance_valid(t.node): continue
		if t.node is Projectile:
			var pr := t.node as Projectile
			var eta := _flat(pr.global_position - mage.global_position).length() / pr.vel.length()
			if eta > (0.62 if t.big else 0.36): continue
			if _projectile_danger(pr, mage.global_position, _move * speed) <= 0.0:            # шагом уйдём
				t.dash_checked = not t.big
				continue
			# от сильного фаербола одного короткого рывка может не хватить, тогда нужен второй
			t.tries += 1
			t.dash_checked = not t.big or t.tries >= 2
			if not t.react: t.dash_checked = true; continue
			var can_shield := mage.mana > 34.0 and not mage.shield
			if mage.shield and not t.big: _shield_need = _now + 0.9; continue
			# волна шире рывка, поэтому вернее закрыться
			if pr.kind == Projectile.Kind.WAVE and can_shield and _rng.randf() < lvl.shield_skill:
				t.dash_checked = true
				_shield_need = _now + 0.5
				_press_shield = true
				continue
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
			elif t.big and can_shield and pr.charge < 0.55 and not pr.heavy: _shield_need = _now + 0.6; _press_shield = true
		elif t.node is Rift:
			var r := t.node as Rift
			var left := r.time_to_burst()
			if left > 0.24: continue
			t.dash_checked = true
			if t.react and r.gap(mage.global_position + _move * speed * left) < Balance.RIFT_THICK + mage.hit_radius() + 0.1 and mage.dash_charges >= 1.0:
				var off := r.along.cross(Vector3.UP)
				_go_dash(it, _open_dir(off if off.dot(mage.global_position - r.global_position) >= 0.0 else -off))
				return
		elif t.node is Field and not t.node is FirePillar:
			var q := t.node as Field
			var left := q.strikes_in()
			if left > 0.34: continue
			t.dash_checked = true
			if t.react and mage.dash_charges >= 1.0 and q.danger(mage.global_position, _move * speed, mage.hit_radius()) > 0.0:
				var out := q.way_out(mage.global_position)
				_go_dash(it, _open_dir(out if out != Vector3.ZERO else _side_dash()))
				return
		else:
			var z := t.node as FirePillar
			if z.fired: t.dash_checked = true; continue
			var left := z.time_to_burst()
			if left > 0.34: continue
			t.dash_checked = true
			var at := mage.global_position + _move * speed * left
			if _flat(at - z.global_position).length() < z.radius + 0.35 and mage.dash_charges >= 1.0:
				var out := _flat(mage.global_position - z.global_position)
				if out.length() < 0.2: out = _side_dash()
				_go_dash(it, _open_dir(out.normalized()))
				return
	# из-под струи отпрыгиваем назад: вбок она догонит
	if _under_flame() and mage.act != Mage.Act.FLAME and mage.dash_charges >= 1.0 and _chance(3.5 * lvl.dodge_big):
		if _danger(mage.global_position, _move * speed) > 1.2: _go_dash(it, _away())

## Дунуть навстречу летящему фаерболу, а иногда и снаряду. Решает один раз на каждый.
func _gust_back(it: Intent) -> bool:
	if not Balance.GUST_TURNS or mage.mana < Balance.GUST_COST or mage.act != Mage.Act.NONE: return false
	for id: int in _threats:
		var t: Threat = _threats[id]
		if t.dash_checked or not t.react or _now < t.notice_at or not is_instance_valid(t.node) or not t.node is Projectile: continue
		var pr := t.node as Projectile
		if pr.kind == Projectile.Kind.BLADE or pr.kind == Projectile.Kind.DRILL or pr.source == mage: continue
		var way := _flat(pr.global_position - mage.global_position)
		var eta := way.length() / pr.vel.length()
		if eta < Balance.GUST_WINDUP + 0.04 or eta > 0.36 or _projectile_danger(pr, mage.global_position, Vector3.ZERO) <= 0.0: continue
		if rad_to_deg(mage.facing().angle_to(way)) > Balance.GUST_ANGLE: continue
		if not t.big and mage.mana < 60.0: continue
		t.dash_checked = true
		if _rng.randf() > (0.75 if t.big else 0.25) * lvl.dodge_big: t.dash_checked = false; t.react = t.big and _rng.randf() < 0.5; continue
		it.gust = true
		return true
	return false

func _dash_from(it: Intent, pr: Projectile) -> void:
	var side := Vector3(-pr.vel.z, 0, pr.vel.x).normalized()
	if side.dot(_flat(mage.global_position - pr.global_position)) < 0.0: side = -side
	if absf(side.dot(_flat(mage.global_position - pr.global_position))) < 0.15 and _rng.randf() < 0.5: side = -side
	if pr.kind == Projectile.Kind.WAVE:
		# волна широкая, но короткая: у самого её края проще отскочить назад
		var off := _flat(mage.global_position - pr.global_position)
		if pr.life * pr.vel.length() - off.dot(pr.vel.normalized()) < Balance.WAVE_WIDTH - absf(off.dot(side)): side = _flat(pr.vel).normalized()
	_go_dash(it, _open_dir((side + _move * 0.35).normalized()))

func _go_dash(it: Intent, dir: Vector3) -> void:
	if plan == Plan.FIREBALL or plan == Plan.PILLAR or plan == Plan.DRINK or plan == Plan.DRILL or plan == Plan.METEOR: _end_plan(0.1)
	it.move = Vector2(dir.x, dir.z)
	it.dash = true
	it.fireball = mage.act == Mage.Act.CHARGE

func _side_dash() -> Vector3:
	var f := _flat(_last_pos - mage.global_position).normalized()
	return _open_dir(Vector3(-f.z, 0, f.x) * (1.0 if _rng.randf() < 0.5 else -1.0))

## От врага, немного наискосок.
func _away() -> Vector3:
	var f := _flat(mage.global_position - _last_pos).normalized()
	return _open_dir(f.rotated(Vector3.UP, _rng.randf_range(0.2, 0.6) * (1.0 if _rng.randf() < 0.5 else -1.0)))

## Если туда нельзя (стена или огонь), берём ближайшее свободное направление.
func _open_dir(dir: Vector3) -> Vector3:
	var out := dir
	var far := Balance.DASH_DISTANCE
	for a: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.5, -1.5, 2.0, -2.0, PI]:
		var v := dir.rotated(Vector3.UP, a)
		if Place.now.room(mage, v, far * 0.85) < far * 0.75 or Place.now.over(mage.global_position + v * far * 0.9, 0.45) > 0.0 or _beyond(mage.global_position + v * far * 0.9) > 0.3: continue
		if not _lands_in_fire(v): return v
		if out == dir: out = v
	return out

## На сколько метров точка за пределами места, откуда он не выходит.
func _beyond(p: Vector3) -> float:
	if not bounds.has_area(): return 0.0
	return Vector2(p.x, p.z).distance_to(Vector2(p.x, p.z).clamp(bounds.position, bounds.end))

## Рывок закончится в огне или за порогом? Об огне ученик не думает.
func _lands_in_fire(dir: Vector3) -> bool:
	if _beyond(mage.global_position + dir * Balance.DASH_DISTANCE) > 0.3: return true
	if lvl.fire_care < 0.5: return false
	var at := mage.global_position + dir * Balance.DASH_DISTANCE
	if Place.now.danger(at, Vector3.ZERO) > 1.0: return true
	for id: int in _threats:
		var t: Threat = _threats[id]
		if _now < t.notice_at or not is_instance_valid(t.node): continue
		if t.node is Field and (t.node as Field).hot() and (t.node as Field).covers(at, at, 0.4): return true
		if not t.node is FirePillar: continue
		var z := t.node as FirePillar
		if (not z.fired or z.burning()) and _flat(at - z.global_position).length() < z.radius + 0.5: return true
	return false

# ================================================================ 6. куда улетит фаербол
## Мой шар, его взрыв и мой столб: в режиме они крупнее или мельче.
func _ball(c: float) -> float: return Balance.fireball_radius(c) * mage.size(Spells.School.FIRE)
func _blast(c: float) -> float: return Balance.fireball_blast(c) * mage.size(Spells.School.FIRE)
func _mark() -> float: return Balance.PILLAR_RADIUS * mage.size(Spells.School.FIRE)

## Сколько держит готовый заряд.
func _ball_waits() -> float: return plan_time - _want_charge * Balance.FIREBALL_CHARGE

## Где враг окажется, когда шар долетит.
func _ball_target(c: float) -> Vector3:
	var vel := _flat(_seen.vel).limit_length(Balance.SPEED) if _seen.los else Vector3.ZERO
	return Combat.clamp_to_arena(_last_pos + vel * _foe_dist() / Balance.fireball_speed(c) * _lead)

## Где взорвётся шар, брошенный в эту сторону: у врага или у первой стены.
func _boom_at(dir: Vector3, c: float, target: Vector3) -> Vector3:
	var me := mage.global_position
	var wall := maxf(0.0, Combat.free_distance(mage, mage.chest(), dir, 30.0) - _ball(c) * 0.6)
	# свой на пути или успеет на него выбежать, пока шар летит: шар взорвётся об него
	if _mindful:
		var speed := Balance.fireball_speed(c)
		for m in _own:
			var to := _flat(m.global_position - me)
			var drift := _flat(m.velocity) - dir * speed
			var t := clampf(-to.dot(drift) / drift.length_squared(), 0.0, 3.0)
			if t > 0.0 and (to + drift * t).length() < _ball(c) + m.hit_radius() + 0.3: wall = minf(wall, maxf(0.0, speed * t - m.hit_radius()))
	if target != Vector3.INF:
		var to := _flat(target - me)
		var along := to.dot(dir)
		var side := absf(to.x * dir.z - to.z * dir.x)
		var direct := _ball(c) + Balance.BODY_RADIUS
		if along > 0.0 and along - direct < wall:
			if side < direct: return me + dir * maxf(0.0, along - sqrt(direct * direct - side * side))
			if side < _blast(c) * Balance.FIREBALL_NEAR + Balance.BODY_RADIUS: return me + dir * along
	return me + dir * wall

## Какую долю урона получу я сам.
func _own_share(boom: Vector3, c: float) -> float:
	var k := maxf(0.0, _flat(boom - mage.global_position).length() - mage.hit_radius()) / _blast(c)
	return lerpf(Balance.FIREBALL_SPLASH, Balance.FIREBALL_SPLASH_EDGE, k) if k < 1.0 else 0.0

## Заденет ли взрыв меня или своих, если я о них помню.
func _hurts_us(boom: Vector3, c: float) -> bool:
	if _own_share(boom, c) > 0.0: return true
	return _mindful and (_own_at(boom, Balance.fireball_blast(c)) or Balance.WIND_FEEDS_FIRE and Combat.vortex_on_way(mage, mage.global_position, boom) != null)

## Стоит ли бросать: доля урона врагу минус доля урона себе. Взрыв за колонной врага не достаёт.
func _throw_worth(dir: Vector3, c: float, target: Vector3) -> float:
	var boom := _boom_at(dir, c, target)
	# вихрь на пути проглотит шар
	if Balance.WIND_FEEDS_FIRE and Combat.vortex_on_way(mage, mage.global_position, boom): return -1.0
	# а от вихря рядом с дорогой, хоть своего, хоть чужого, рванёт на весь отряд
	if Balance.WIND_FEEDS_FIRE and _mindful and lvl.reads > 0.0:
		for v in Combat.vortexes(mage):
			var there := v.global_position + v.vel * (_flat(v.global_position - mage.global_position).length() / Balance.fireball_speed(c))
			if minf(Field.gap(there, mage.global_position, boom), Field.gap(v.global_position, mage.global_position, boom)) < v.radius() + _ball(c) + 0.9 and _own_at(there, v.boom_radius()): return -1.0
	var gap := maxf(0.0, _flat(boom - target).length() - Balance.BODY_RADIUS)
	var blast := _blast(c)
	var worth := 0.0
	if gap < _ball(c) + 0.05: worth = 1.0
	elif gap < blast and not Combat.wall_between(mage, boom + Vector3.UP, target + Vector3.UP): worth = lerpf(Balance.FIREBALL_SPLASH, Balance.FIREBALL_SPLASH_EDGE, gap / blast)
	# разменять здоровье согласен, только если это добьёт врага
	var kills := worth * Balance.fireball_damage(c) >= _seen.hp and not _seen.shield
	if _mindful:
		var fly := _flat(boom - mage.global_position).length() / Balance.fireball_speed(c)
		for m in _own:
			var near := maxf(0.0, _flat(boom - m.global_position - m.velocity * fly).length() - m.hit_radius())
			if near < blast: worth -= (0.3 if kills else 1.2 + 0.7 * lvl.reads if _peers.is_empty() else 2.0) * lerpf(Balance.FIREBALL_SPLASH, Balance.FIREBALL_SPLASH_EDGE, near / blast)
	return worth - (0.8 if kills else 1.9) * _own_share(boom, c)

## Лучшее направление рядом с прямым. За углом можно достать взрывом. Если достать нельзя, а держать уже поздно, ищем безопасное.
func _search_ball() -> void:
	var c := maxf(mage.charge, _want_charge * 0.8)
	var target := _ball_target(c)
	var straight := _flat(target - mage.global_position)
	var far := maxf(straight.length(), 2.0)
	straight = straight.normalized()
	var best := 0.22
	_ball_at = Vector3.INF
	for a: float in [0.0, 4.0, -4.0, 8.0, -8.0, 13.0, -13.0, 19.0, -19.0, 27.0, -27.0]:
		var dir := straight.rotated(Vector3.UP, deg_to_rad(a))
		var worth := _throw_worth(dir, c, target) - absf(a) * 0.004
		if worth > best: best = worth; _ball_at = mage.global_position + dir * far
	if _ball_at != Vector3.INF or _ball_waits() < 1.0: return
	for a: float in [0.4, -0.4, 0.8, -0.8, 1.3, -1.3, 2.0, -2.0]:
		var dir := straight.rotated(Vector3.UP, a)
		if not _hurts_us(_boom_at(dir, c, Vector3.INF), c): _ball_at = mage.global_position + dir * far; return

# ================================================================ прицел
func _take_aim(it: Intent, dt: float) -> void:
	var d := _foe_dist()
	var vel := _flat(_seen.vel).limit_length(Balance.SPEED) if _seen.los else Vector3.ZERO
	var fly := 0.0
	match Lesson.LIKE.get(lesson.id, Plan.NONE) if lesson.on() else plan:
		Plan.BOLTS: fly = d / Balance.BOLT_SPEED + Balance.BOLT_WINDUP
		Plan.FIREBALL: fly = d / Balance.fireball_speed(mage.charge)
		Plan.BLADE: fly = d / Balance.BLADE_SPEED + Balance.BLADE_WINDUP
		Plan.VORTEX: fly = minf(d / Balance.VORTEX_SPEED, 1.2)
		Plan.PILLAR: fly = Balance.PILLAR_DELAY + maxf(0.0, Balance.PILLAR_CAST - mage.act_time) * 0.8
	if IceWits.has(plan) and not lesson.on(): fly = ice.fly(plan, d)
	if MoreWits.has(plan) and not lesson.on(): fly = more.fly(plan, d)
	var target := _last_pos + vel * fly * _lead
	if IceWits.has(plan): target = ice.target(plan, target)
	if MoreWits.has(plan): target = more.target(plan, target)
	if plan == Plan.PILLAR:
		if vel.length() > 2.0: target = _last_pos + vel * fly * minf(_lead, 0.85)
		# второй столб туда, куда враг побежит от первого
		if _cut_off: target = _last_pos + (vel.normalized() if vel.length() > 1.0 else _flat(_last_pos - mage.global_position).normalized().rotated(Vector3.UP, PI * 0.5 * _strafe)) * (_mark() + 1.5)
		# не под собственные ноги
		var off := _flat(target - mage.global_position)
		if lvl.fire_care > 0.5 and off.length() < _mark() + 1.0: target = mage.global_position + off.normalized() * (_mark() + 1.0)
	if _feed and is_instance_valid(_feed): target = _feed.global_position + _feed.vel * 0.15
	if _bomb and is_instance_valid(_bomb): target = _bomb.global_position + _bomb.vel * _flat(_bomb.global_position - mage.global_position).length() / Balance.fireball_speed(mage.charge)
	if plan == Plan.FIREBALL and not _careless and not _bomb and _ball_at != Vector3.INF: target = _ball_at
	target = Combat.clamp_to_arena(target)
	_aim = _aim.lerp(target, 1.0 - exp(-lvl.aim_speed * dt))
	var err := deg_to_rad(lvl.aim_error + Balance.STEAM_BLINDS * Steam.on_way(mage, mage.global_position, _last_pos)) * _noise.get_noise_1d(_now * 1.7) * 2.2 * (0.6 + 0.4 * vel.length() / Balance.SPEED)
	var from := mage.global_position
	var aimed := from + (_aim - from).rotated(Vector3.UP, err)
	it.aim = aimed + Vector3.UP * Balance.CHEST
	it.ground = aimed

func _aim_ok(deg: float) -> bool:
	var to := _flat(_aim - mage.global_position)
	return to.length() < 0.3 or rad_to_deg(mage.facing().angle_to(to)) < deg

func _ramp(x: float, a: float, b: float) -> float:
	return clampf((x - a) / (b - a), 0.0, 1.0)
