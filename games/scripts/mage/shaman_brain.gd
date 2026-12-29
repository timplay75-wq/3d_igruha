class_name ShamanBrain
extends AIBrain
## Голова гоблина-шамана. Осторожный: держится далеко и за своими, щит поднимает при каждом случае, вблизи не дерётся.
## Берётся только за сильный огонь. Мелочь вспоминает, когда рядом почти никого не осталось.
## Изредка помогает своим: раненых лечит, целых приводит в ярость, а гоблины на это время сбегаются к нему в круг. Это тоже касты, и сорвать их можно так же.
## Магу учился сам: целится хуже и не всегда смотрит, кто из своих стоит на дороге.

const BIG: Array[int] = [Plan.FIREBALL, Plan.METEOR, Plan.PILLAR, Plan.FIREWALL]
const SMALL: Array[int] = [Plan.SWARM, Plan.RING]
const FEW := 1                        ## столько своих или меньше: в ход идёт всё

const HELP := {Plan.HEAL: "goblin_heal", Plan.RAGE: "goblin_rage"}

var _past: Array[int] = []            ## что колдовал, последнее первым
var _heal_at := 0.0                   ## раньше этого снова лечить не станет
var _rage_at := 0.0                   ## и злить тоже
var _went := false                    ## каст помощи уже пошёл
var _fires := 0                       ## сколько огня бросил с прошлой помощи

func _ready() -> void:
	super()
	mage.spell_cast.connect(func(id: String) -> void:
		if id not in HELP.values(): _fires += 1; return
		_fires = 0
		if id == "goblin_heal": _heal_at = _now + _rng.randf_range(20.0, 28.0) * Balance.SHAMAN_HELP_REST
		else: _rage_at = _now + _rng.randf_range(26.0, 36.0) * Balance.SHAMAN_HELP_REST
		_heal_at = maxf(_heal_at, _now + 10.0 * Balance.SHAMAN_HELP_REST)
		_rage_at = maxf(_rage_at, _now + 10.0 * Balance.SHAMAN_HELP_REST))
	mage.fireball_thrown.connect(func(_p: Projectile) -> void: _fires += 1)
	mage.pillar_placed.connect(func(_p: FirePillar) -> void: _fires += 1)
	# сорвали помощь: снова попробует не сразу
	mage.cast_broken.connect(func(_a: int) -> void: if HELP.has(plan) or _went: _went = false; _heal_at = maxf(_heal_at, _now + 6.0); _rage_at = maxf(_rage_at, _now + 6.0))

static func level() -> AILevel:
	var l := AILevel.get_level(2, AILevel.School.FIRE, AILevel.Temper.CAREFUL)
	var p := AIBrain.Plan
	l.title = "Гоблин-шаман"
	l.reaction = 0.36; l.aim_error = 7.5; l.aim_speed = 6.5; l.lead = 0.45
	l.dodge_bolt = 0.30; l.dodge_big = 0.50; l.miss_mark = 0.40; l.shield_skill = 0.95; l.punish = 0.50
	l.gap = 1.20; l.cover = 0.90; l.feint = 0.0; l.careless = 0.20; l.combo = 0.15; l.mates = 0.45; l.habit = 0.0
	l.swift = 1.0; l.dash_back = 0.6; l.potions = 0; l.reads = 0.0; l.tall = Balance.BIG_GOBLIN_TALL
	l.keeps = Vector2(8.5, 99.0)
	l.taste = {p.FIREBALL: 1.1, p.METEOR: 1.7, p.PILLAR: 1.3, p.FIREWALL: 1.3, p.FLAME: 1.8, p.SWARM: 1.5, p.RING: 1.5, p.MELEE: 1.0}
	l.kit.assign(["fireball", "meteor", "pillar", "fire_wall", "flame", "fire_swarm", "fire_ring", "shield"])
	return l

func restart() -> void:
	super()
	edge = 0.3                                                        # стоит дальше других магов, у самого края
	_past.clear()
	_guard = 0.95
	_heal_at = _now
	_rage_at = _now + _rng.randf_range(3.0, 8.0)
	_fires = Balance.SHAMAN_HELPS - 1                                 # первую помощь даёт после одного огненного

func think(it: Intent, dt: float) -> void:
	if foe and foe.alive():
		var d := _foe_dist()
		knows.assign(BIG)
		if d < mage.flame_range() + 0.5: knows.append(Plan.FLAME)          # сам под огнемёт не подходит, но подошедшего встретит
		if _own.size() <= FEW: knows.append_array(SMALL)
		if mage.mana < 25.0 and d < 2.2: knows.append(Plan.MELEE)          # маны нет, а его поймали: отмахивается палкой
		# герой смотрит на него, а под щитом спокойнее
		if _seen.los and mage.mana > 45.0 and (d < 8.0 or _seen.act != Mage.Act.NONE): _shield_need = maxf(_shield_need, _now + 0.7)
	super(it, dt)

func _choose() -> void:
	var p := _help()
	if p == Plan.NONE: super(); return
	_save_for = Plan.NONE
	if _price(p) > mage.mana: _save_for = p; _begin(Plan.RECOVER)      # сначала копит
	else: _begin(p)

func _price(p: Plan) -> float: return Balance.SHAMAN_HEAL_COST if p == Plan.HEAL else Balance.SHAMAN_RAGE_COST if p == Plan.RAGE else super(p)

## Кому и чем помочь прямо сейчас.
func _help() -> Plan:
	if lesson.on() or drill == Drill.DODGE or _fires < Balance.SHAMAN_HELPS: return Plan.NONE
	var kin := (mage as GoblinShaman).kin(Balance.SHAMAN_CALLS)       # считает и тех, кто только придёт
	if Balance.SHAMAN_HEAL > 0.0 and _now >= _heal_at and _hurt(kin) and not _busy_with("goblin_heal"): return Plan.HEAL
	if Balance.RAGE_TIME > 0.0 and _now >= _rage_at and _lost < 2.0 and _calm(kin) and not _busy_with("goblin_rage"): return Plan.RAGE
	return Plan.NONE

## Есть кого лечить: ранен он сам или видит раненых. Пока своих больше двух, ради одного не колдует, если тот не при смерти.
func _hurt(kin: Array[Fighter]) -> bool:
	if mage.hp < mage.hp_max * Balance.SHAMAN_HURT: return true
	var others := kin.filter(func(f: Fighter) -> bool: return f != mage)
	var hurt := others.filter(func(f: Fighter) -> bool: return f.hp < f.hp_max * Balance.SHAMAN_HURT)
	return hurt.size() >= (2 if others.size() > 2 else 1) or hurt.any(func(f: Fighter) -> bool: return f.hp < f.hp_max * 0.3)

## Есть кого злить: спокойных больше, чем тех, кто уже в ярости. Сам он в ярость не впадает и не в счёт.
func _calm(kin: Array[Fighter]) -> bool:
	var all := kin.filter(func(f: Fighter) -> bool: return f is Knight)
	var mad := all.filter(func(f: Fighter) -> bool: return (f as Knight).raging()).size()
	return all.size() - mad >= mini(2, _own.size()) and all.size() > mad * 2

## Другой шаман рядом уже колдует то же самое.
func _busy_with(id: String) -> bool: return _peers.any(func(m: Fighter) -> bool: return m is GoblinShaman and (m as Mage).casting != null and (m as Mage).casting.id == id)

func _do_plan(it: Intent) -> void:
	if HELP.has(plan):
		var id: String = HELP[plan]
		if mage.casting and mage.casting.id == id: _went = true
		elif _went or plan_time > 0.8: _went = false; _end_plan(0.2)
		else: it.set(id, true)
	super(it)

func _begin(p: Plan) -> void:
	super(p)
	if HELP.has(p):
		_went = false
		if mage.mana > 70.0 or mage.shield: _raise_shield(1.5 * Balance.SHAMAN_SLOW)
	# дважды подряд одно и то же не любит: хочет показать всё, что умеет
	if p in lvl.taste:
		_past.erase(p)
		_past.push_front(p)
		for i in _past.size(): _style[_past[i]] = float(lvl.taste[_past[i]]) * (0.35 if i == 0 else 0.65 if i == 1 else 1.0)
	if p == Plan.FIREBALL and mage.mana > 60.0: _want_charge = maxf(_want_charge, 0.9)
	if p in [Plan.FIREBALL, Plan.METEOR, Plan.PILLAR, Plan.FIREWALL] and mage.mana > _price(p) + 20.0: _raise_shield(1.2 * Balance.SHAMAN_SLOW)

func _want_dist() -> float:
	if plan == Plan.FLAME: return mage.flame_range() * 0.85
	if plan == Plan.MELEE: return super()
	return maxf(super(), 12.0 if plan == Plan.RECOVER else lvl.keeps.x)
