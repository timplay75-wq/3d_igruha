class_name ShamanBrain
extends AIBrain
## Голова гоблина-шамана. Осторожный: держится далеко и за своими, щит поднимает при каждом случае, вблизи не дерётся.
## Берётся только за сильный огонь. Мелочь вспоминает, когда рядом почти никого не осталось.
## Магу учился сам: целится хуже и не всегда смотрит, кто из своих стоит на дороге.

const BIG: Array[int] = [Plan.FIREBALL, Plan.METEOR, Plan.PILLAR, Plan.FIREWALL]
const SMALL: Array[int] = [Plan.SWARM, Plan.RING]
const FEW := 1                        ## столько своих или меньше: в ход идёт всё

var _past: Array[int] = []            ## что колдовал, последнее первым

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

func _begin(p: Plan) -> void:
	super(p)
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
