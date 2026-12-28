class_name IceWits
extends RefCounted
## Голова ледяного мага: когда за какой ледяной скилл браться, куда целить и когда отпускать.
## AIBrain спрашивает её там же, где решает про огонь и ветер. Скиллы те же, что у героя, маг только «нажимает кнопки».
##
## Как он дерётся: сосульки копят на враге холод и усыпают землю льдом, оковы держат его на месте, туда сыплется град,
## а когда льда вокруг врага и на нём самом набралось, маг взрывает всё разом расколом. От сильного заряда закрывается стеной, а подошёл враг к стене, взрывает её осколками ему в лицо.

const P := AIBrain.Plan
const ID := {P.ICICLE: "icicle", P.SHACKLES: "shackles", P.HAIL: "hail", P.SHATTER: "shatter", P.WALL: "ice_wall", P.FROST: "frost", P.BEAM: "ice_beam", P.BREATH: "ice_breath", P.SPIKES: "ice_spikes"}
## Четыре скилла и щит, как у героя. Ученик морозит в лоб, боевой маг ловит и закрывается, архимаг ведёт к расколу.
const KNOWS := [
	[P.ICICLE, P.FROST, P.BEAM],
	[P.ICICLE, P.SHACKLES, P.WALL, P.SHATTER],
	[P.ICICLE, P.SHACKLES, P.HAIL, P.SHATTER]]
const RIPE := 24.0                    ## раскол на столько урона бросает сразу, не дожидаясь следующего решения
const WALL_AT := 2.4                  ## стену ставит на столько метров перед собой

var b: AIBrain
var mage: Mage
var _went := false                    ## в этом плане каст уже начат
var _fired := false                   ## и сработал
var _shots := 0
var _want := 1.0                      ## до какого заряда копит оковы
var _for := 1.0                       ## сколько держит луч
var _held_for := 0.0                  ## сколько враг уже скован или заморожен: маг замечает это не сразу
var _bound_at := -9.0                 ## когда бросал оковы: подряд их не бросает, между ними сосульки
var _looked := false                  ## уже решал, добивать ли этого замёрзшего
var _next := 0.0                      ## когда снова прикинуть, сколько даст раскол
var _worth := 0.0                     ## и сколько он дал бы в прошлый раз

func _init(brain: AIBrain, who: Mage) -> void:
	b = brain
	mage = who
	mage.spell_cast.connect(_on_cast)      # не лямбда: она пережила бы голову, когда магу дают другую

func _on_cast(id: String) -> void:
	if not ID.has(b.plan) or ID[b.plan] != id: return
	_fired = true
	if id == "shackles": _bound_at = b._now
	_shots -= 1

static func skills(rank: int) -> Array:
	return ID.keys() if Balance.FOE_ICE_ALL else KNOWS[clampi(rank, 1, 3) - 1]
static func has(p: int) -> bool: return ID.has(p)
func on() -> bool: return b.knows.any(has)

func price(p: int) -> float:
	match p:
		P.ICICLE: return Balance.ICICLE_COST * 2.0
		P.SHACKLES: return 32.0                  # неполные тоже держат
		P.HAIL: return Balance.HAIL_COST + 4.0
		P.SHATTER: return Balance.SHATTER_COST
		P.WALL: return Balance.WALL_COST + 2.0
		P.FROST: return Balance.FROST_COST + 2.0
		P.BEAM: return 38.0
		P.BREATH: return 34.0
		P.SPIKES: return Balance.SPIKES_COST + 2.0
	return 0.0

# ================================================================ что он знает о враге
## Враг стоит во льду или прикован, и маг это уже заметил.
func _stuck() -> bool: return _held_for > b.lvl.reaction * 0.8
func _frozen() -> bool: return _stuck() and b.foe.frozen()
func _cold() -> float: return 1.0 if b.foe.frozen() else b.foe.chill
## Оковы ломают щит (это переключается в правилах магии).
func _cracks() -> bool: return Balance.SHACKLES_HEAVY_AT <= 1.0
func _charging() -> bool: return b._seen.los and b._seen.act in [Mage.Act.CHARGE, Mage.Act.DRILL] and b._seen.charge > 0.3
## Сколько урона раскол нанёс бы врагу сейчас: холод на нём и весь лёд рядом. Прикидывает не каждый миг, а как успевает глаз.
func _harvest() -> float:
	if b._now >= _next:
		_next = b._now + 0.15 + b.lvl.reaction * 0.4
		_worth = Shatter.worth(mage, b.foe) if _in_reach() else 0.0
		# почти замёрзшего жалко: раскол заберёт холод, а замёрзший стоит и бьётся куда больнее
		if not b.foe.frozen() and b.foe.chill > 0.4: _worth -= 22.0 * b.foe.chill
	return _worth
func _mine(kind: Variant) -> bool: return Combat.fields(mage).any(func(q: Field) -> bool: return q.source == mage and is_instance_of(q, kind))
func _hailing() -> bool: return Combat.fields(mage).any(func(q: Field) -> bool: return q.source == mage and q.skill == "hail")

# ================================================================ каждый тик
## Замёрзший стоит чуть больше секунды: ради раскола маг бросает то, что ещё не начал.
func tick(dt: float) -> void:
	if b.foe.frozen() or b.foe.bound_left > 0.0: _held_for += dt
	else: _held_for = 0.0; _looked = false
	if not on(): return
	if b.plan == P.SHATTER or mage.act != Mage.Act.NONE or not b.knows.has(P.SHATTER) or mage.mana < Balance.SHATTER_COST: return
	# набралось на сильный удар: опытный не упускает
	if not _frozen() and _harvest() > RIPE and b._chance(3.0 * b.lvl.punish): b._begin(P.SHATTER); return
	if _looked or not _frozen(): return
	_looked = true
	if _in_reach() and b._rng.randf() < b.lvl.punish + 0.15: b._begin(P.SHATTER)

func _in_reach() -> bool: return b._seen.los and b._foe_dist() < Shatter.reach(mage) - 0.3

# ================================================================ за что взяться
func weigh(u: Dictionary, d: float, push: float, boost: float) -> void:
	if not on(): return
	var los := b._seen.los
	var fresh := b._lost < 1.3
	var punish := b.lvl.punish
	var busy := 1.0 if b._foe_busy() else 0.0
	var dry := 1.0 if b._seen.mana < 25.0 else 0.0
	var shield := 1.0 if b._seen.shield else 0.0
	var stuck := 1.0 if _stuck() else 0.0
	var under_fire := 1.0 if b._incoming() > 0 else 0.0
	var closing := clampf(-b._flat(b._seen.vel).dot(b._flat(b._last_pos - mage.global_position).normalized()) / Balance.SPEED, 0.0, 1.0) if los else 0.0
	var cold := _cold()
	if los and not Combat.burns_bolt(mage, mage.global_position, b._last_pos):
		u[P.ICICLE] = (0.46 if d < 14.0 else 0.2) + 0.12 * push + busy * 0.6 * punish + dry * 0.15 - shield * 0.25 + boost * 0.1 + (0.35 if cold > 0.35 or stuck > 0.0 else 0.0)
	if b._walled: u[P.ICICLE] = 0.45
	if los:
		if stuck == 0.0: u[P.SHACKLES] = (0.62 if d > 3.0 and d < 13.0 else 0.15) - 0.5 * clampf(1.0 - (b._now - _bound_at) / 7.0, 0.0, 1.0) + 0.1 * push + b._chosen_slow() * 0.25 * punish + dry * 0.15 + shield * (0.4 * punish if _cracks() else -0.4) - under_fire * (0.0 if mage.shield else 0.2) - busy * 0.15
		var arm := Balance.ICE_BEAM_RANGE * mage.size(Spells.School.ICE) - 1.0
		u[P.BEAM] = ((0.60 if d < arm - 1.5 else 0.35) if d < arm + 1.5 else 0.0) * (0.55 + 0.6 * push) + cold * 0.3 + stuck * 0.4 - shield * 0.15
		if d < Balance.FROST_LONG: u[P.FROST] = 0.40 + closing * 0.35 * punish + busy * 0.2 * punish + (0.2 if d < 3.5 else 0.0) - shield * 0.1 - (0.3 if _mine(FrostStrip) else 0.0)
	if fresh and not _hailing():
		u[P.HAIL] = (0.34 if d > 3.8 and d < Balance.HAIL_REACH + 1.0 else 0.05) + stuck * 0.9 * punish + b._chosen_slow() * 0.3 * punish + (0.25 if not los else 0.0) + boost * 0.15
	# раскол без льда почти ничего не стоит: пока льда мало, маг его копит
	var crop := _harvest()
	if crop > 9.0: u[P.SHATTER] = minf(1.5, (crop - 6.0) / 18.0) * (0.5 + punish) + boost * 0.1
	if los:
		u[P.BREATH] = (0.62 + 0.4 * push + cold * 0.3 + stuck * 0.3 if d < Balance.BREATH_RANGE * mage.size(Spells.School.ICE) - 0.4 else 0.0) - shield * 0.15
	if fresh and d < Balance.SPIKES_REACH: u[P.SPIKES] = 0.40 + stuck * 0.9 * punish + b._chosen_slow() * 0.35 * punish + busy * 0.2 * punish + (0.2 if not los else 0.0) - shield * 0.25
	if d > 3.6 and los and not _mine(IceWall):
		var need := 0.0
		if _charging(): need = 1.3 * punish
		elif b._under_flame(): need = 1.0 * punish
		elif mage.hp < 50.0 and mage.potions > 0: need = 0.8
		elif mage.mana < 45.0: need = 0.0
		if need > 0.0: u[P.WALL] = need + b.lvl.cover * 0.15
	# то, что ложится на землю, из-за края экрана не ставит: игроку оно взялось бы из ниоткуда
	if not b._shown: u.erase(P.HAIL); u.erase(P.FROST); u.erase(P.SPIKES)
	if b._spares():
		for p: int in [P.ICICLE, P.SHACKLES, P.BEAM, P.FROST, P.BREATH]: if u.has(p) and b._own_on_way(mage.global_position, b._last_pos, _wide(p)): u[p] *= 0.4
		if u.has(P.HAIL) and b._own_at(b._last_pos, Balance.HAIL_RADIUS * mage.size(Spells.School.ICE) + 0.5): u[P.HAIL] *= 0.25
		if u.has(P.SPIKES) and b._own_at(b._last_pos, Balance.SPIKES_RADIUS * mage.size(Spells.School.ICE) + 0.5): u[P.SPIKES] *= 0.25

## Половина ширины того, что заденет своих по дороге.
func _wide(p: int) -> float: return {P.ICICLE: 0.33, P.SHACKLES: 0.55, P.BEAM: 0.3, P.FROST: 1.1, P.BREATH: 1.2}.get(p, 0.3)

## Первый ход опытного мага всегда один и тот же.
func opening() -> int: return P.SHACKLES if b.knows.has(P.SHACKLES) else P.ICICLE

func begin(p: int) -> void:
	_went = false
	_fired = false
	match p:
		P.ICICLE: _shots = b._rng.randi_range(2, 3) + int(b._mood * 2.0)
		P.SHACKLES:
			_want = clampf((mage.mana - Balance.SHACKLES_COST_START) / (Balance.SHACKLES_COST_FULL - Balance.SHACKLES_COST_START), 0.2, 1.0) * (1.0 if b._foe_dist() > 6.0 else b._rng.randf_range(0.45, 1.0))
			if mage.mana > 66.0 and b._foe_dist() < 12.0 and b._rng.randf() < b._guard * 0.7: b._raise_shield(1.6)
		P.BEAM, P.BREATH: _for = b._rng.randf_range(1.1, 2.3)

# ================================================================ как его довести
func run(p: int, it: Intent) -> void:
	var id: String = ID[p]
	var d := b._foe_dist()
	var los := b._seen.los
	var mine := mage.casting != null and mage.casting.id == id
	if mine: _went = true
	var clear := not (b._mindful and b._own_on_way(mage.global_position, b._last_pos, _wide(p)))
	if p == P.ICICLE:
		if _shots <= 0 or mage.mana < Balance.ICICLE_COST or b.plan_time > 3.6: b._end_plan()
		elif not b._walled and (b._lost > 0.35 or Combat.burns_bolt(mage, mage.global_position, b._last_pos)): b._end_plan(0.15)
		elif d < 1.9 and b._chance(5.0): b._begin(P.MELEE)
		else: it.icicle = clear and (los or b._walled != null) and b._aim_ok(9.0) and (b._walled != null or Combat.free_distance(mage, mage.chest(), mage.facing(), d) > d - 0.7)
		return
	if _went and not mine: _after(p); return
	# луч не во врага, а в свой вихрь: заледенеет и пойдёт морозить
	if p == P.BEAM and b._feed != null:
		var v := b._feed
		it.ice_beam = is_instance_valid(v) and not v.over and v.frost < 0.95 and b.plan_time < 1.8 and mage.mana > 4.0 and (mine or b._aim_ok(16.0))
		if not it.ice_beam and not mine and b.plan_time > 0.8: b._end_plan(0.05)
		return
	if not mine and (b.plan_time > (1.3 if p in [P.SHACKLES, P.BEAM, P.BREATH] else 0.9) or mage.mana < mage.spell(id).cost()): b._end_plan(0.15); return
	match p:
		P.SHACKLES:
			if not mine: it.shackles = los and mage.act == Mage.Act.NONE
			else:
				var c := mage.casting.charging()
				var good := los and clear and b._aim_ok(8.0) and Combat.free_distance(mage, mage.chest(), mage.facing(), d) > d - 0.7
				var ready := c >= _want or d < 3.0 and c > 0.15
				# враг под щитом: полный заряд ни к чему, ноги всё равно не скуёт, а сломать хватит и такого
				if b._seen.shield and _cracks(): ready = c >= minf(1.0, Balance.SHACKLES_HEAVY_AT + 0.06)
				it.shackles = not (ready and good) and b.plan_time < _want * Balance.SHACKLES_CHARGE + 0.9
		P.BEAM:
			if not mine: it.ice_beam = los and clear and d < Balance.ICE_BEAM_RANGE * mage.size(Spells.School.ICE) - 0.4 and b._aim_ok(14.0)
			else:
				# почти замёрзшего не отпускает
				if _cold() > 0.6 and mage.act_time > _for and b._chance(3.0): _for += 0.5
				it.ice_beam = mage.act_time < _for and b._lost < 0.3 and clear and mage.mana > 4.0 and d < Balance.ICE_BEAM_RANGE * mage.size(Spells.School.ICE) + 1.0
		P.BREATH:
			if not mine: it.ice_breath = los and clear and d < Balance.BREATH_RANGE * mage.size(Spells.School.ICE) and b._aim_ok(20.0)
			else: it.ice_breath = (mage.act_time < _for or _cold() > 0.6 and mage.act_time < _for + 0.8) and b._lost < 0.3 and clear and mage.mana > 4.0 and d < Balance.BREATH_RANGE * mage.size(Spells.School.ICE) + 1.0
		P.SPIKES: it.ice_spikes = not mine and b._shown
		P.SHATTER: it.shatter = not mine and _in_reach()
		P.WALL: it.ice_wall = not mine and b._aim_ok(25.0)
		P.HAIL: it.hail = not mine and b._shown
		P.FROST: it.frost = not mine and b._shown and los and clear and b._aim_ok(10.0)

## Связки: что идёт следом за удачным кастом.
func _after(p: int) -> void:
	var r := b._rng.randf()
	if not _fired: b._end_plan(0.1); return
	if p == P.WALL and mage.hp < 58.0 and mage.potions > 0: b._begin(P.DRINK); return
	# добил или нет, видно не сразу, а град держит врага сам: можно сразу бросать сосульки
	if p == P.HAIL and mage.mana > 30.0 and b._seen.los and r < b.lvl.combo + 0.3: b._begin(P.ICICLE); return
	if not b.lvl.kit.is_empty() and b.more.follow(p): return
	b._end_plan(0.12 if p == P.SHACKLES or p == P.HAIL else -1.0)

# ================================================================ где стоять и куда целить
func want_dist(p: int) -> float:
	match p:
		P.ICICLE: return lerpf(9.0, 5.8, b._mood)
		P.SHACKLES: return 7.0
		P.HAIL: return 7.5
		P.WALL: return 9.0
		P.FROST: return 5.0
		P.BEAM: return Balance.ICE_BEAM_RANGE * mage.size(Spells.School.ICE) * 0.6
		P.SHATTER: return 4.0
		P.BREATH: return 2.8
		P.SPIKES: return 7.0
	return 7.0

## Через сколько секунд удар дойдёт до врага.
func fly(p: int, d: float) -> float:
	match p:
		P.ICICLE: return d / Balance.ICICLE_SPEED + Balance.ICICLE_WINDUP
		P.SHACKLES: return d / Balance.SHACKLES_SPEED.y
		P.HAIL: return Balance.HAIL_DELAY * 0.7 + maxf(0.0, Balance.HAIL_CAST - mage.act_time) * 0.8
		P.SPIKES: return Balance.SPIKES_DELAY * 0.8 + maxf(0.0, Balance.SPIKES_CAST - mage.act_time)
		P.FROST: return d / Balance.FROST_SPEED + maxf(0.0, Balance.FROST_CAST - mage.act_time)
	return 0.0

func target(p: int, at: Vector3) -> Vector3:
	var to := b._flat(at - mage.global_position)
	if p == P.WALL: return mage.global_position + to.normalized() * WALL_AT
	# град не себе на голову
	if p == P.HAIL and b.lvl.fire_care > 0.5: return mage.global_position + to.normalized() * maxf(to.length(), Balance.HAIL_RADIUS * mage.size(Spells.School.ICE) + 1.0)
	return at
