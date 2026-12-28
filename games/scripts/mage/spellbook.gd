class_name Spellbook
## Какие скиллы маг-враг берёт в этот бой. Набор случайный, но не набор попало: в нём всегда есть быстрый удар,
## хотя бы одна пара скиллов, которые помогают друг другу, а у мага двух стихий есть обе.
## Скиллы и правила те же, что у героя. У героя пять мест, у ученика столько же, у боевого мага на одно больше, у архимага на два.

const P := AIBrain.Plan
const S := AILevel.School

## Скилл и план, которым голова мага его применяет. Щита, режимов и холода вокруг тут нет: они включаются между делом.
const PLAN := {
	bolt = P.BOLTS, fireball = P.FIREBALL, flame = P.FLAME, pillar = P.PILLAR, blade = P.BLADE, gust = P.GUST, vortex = P.VORTEX,
	drill = P.DRILL, sweep = P.SWEEP, rift = P.RIFT, wave = P.WAVE,
	fire_swarm = P.SWARM, fire_wall = P.FIREWALL, meteor = P.METEOR, fire_ring = P.RING, phoenix = P.PHOENIX,
	blade_fan = P.FAN, wind_step = P.STEP, wind_pull = P.PULL, hurricane = P.HURRICANE,
	icicle = P.ICICLE, shackles = P.SHACKLES, hail = P.HAIL, shatter = P.SHATTER, ice_wall = P.WALL, frost = P.FROST, ice_beam = P.BEAM, ice_breath = P.BREATH, ice_spikes = P.SPIKES,
}
const TOGGLES: Array[String] = ["shield", "fire_mode", "ice_mode", "chill"]

const MANY := [5, 6, 7]               ## сколько всего у ученика, боевого мага и архимага, вместе со щитом
const NO_SHIELD := 0.08               ## щит нужен почти всегда, поэтому без него маг выходит редко
const MODE := [0.25, 0.40, 0.55]      ## как часто у него есть режим

## Быстрый и дешёвый удар: хоть один из них есть у каждого. Число: насколько охотно берёт.
const QUICK := {
	S.FIRE: {bolt = 3, fire_swarm = 2},
	S.WIND: {blade = 4, bolt = 2, blade_fan = 1},
	S.BOTH: {blade = 3, bolt = 2, fire_swarm = 2},
	S.COLD: {icicle = 3, blade = 3, bolt = 1},
}
## Что с чем складывается.
const PAIRS := {
	S.FIRE: [
		["pillar", "fireball"],            # столб выгоняет, шар ловит
		["fire_wall", "meteor"],           # стена не пускает, метеор накрывает
		["fire_ring", "phoenix"],          # пролетел насквозь и разбросал всех кольцом
		["fire_swarm", "meteor"],          # от искр уворачиваются и забывают про метку
		["flame", "fire_wall"]],
	S.WIND: [
		["gust", "blade"],                 # сбил и порезал
		["wind_pull", "sweep"],            # подтащил под взмах
		["wind_pull", "hurricane"],        # или в бурю
		["vortex", "drill"],               # вихрь держит, сверло прошивает
		["wind_step", "sweep"],
		["gust", "vortex"],                # порыв гонит вихрь на врага
		["wave", "rift"]],
	S.BOTH: [
		["vortex", "flame"],               # огненный вихрь
		["vortex", "fireball"],            # и он же взрывом
		["fire_wall", "blade"],            # разрезы сквозь стену огня загораются
		["fire_wall", "gust"],             # порыв гонит огонь на врага
		["wind_pull", "fire_ring"],        # подтащил и сжёг
		["pillar", "wind_pull"],
		["fire_mode", "hurricane"],        # огненный ураган
		["fireball", "blade"]],            # разрез раздувает свой шар на лету
	S.COLD: [
		["vortex", "ice_beam"],            # ледяной вихрь
		["frost", "blade"],                # разрезы над наледью леденеют
		["wind_pull", "ice_breath"],       # подтащил и заморозил
		["wind_pull", "frost"],
		["icicle", "shatter"],             # накопил лёд и взорвал
		["shackles", "drill"],             # сковал и прошил
		["shackles", "wave"],
		["ice_spikes", "gust"],
		["ice_mode", "hurricane"],         # ледяной ураган
		["hail", "vortex"]],
}
## Всё остальное, чем он может дополнить набор.
const REST := {
	S.FIRE: ["bolt", "fireball", "flame", "pillar", "fire_swarm", "fire_wall", "meteor", "fire_ring", "phoenix"],
	S.WIND: ["bolt", "blade", "gust", "vortex", "drill", "sweep", "rift", "wave", "blade_fan", "wind_step", "wind_pull", "hurricane"],
	S.BOTH: ["bolt", "fireball", "flame", "pillar", "fire_swarm", "fire_wall", "meteor", "fire_ring", "phoenix", "blade", "gust", "vortex", "drill", "sweep", "rift", "wave", "blade_fan", "wind_step", "wind_pull", "hurricane"],
	S.COLD: ["bolt", "icicle", "shackles", "hail", "shatter", "ice_wall", "frost", "ice_beam", "ice_breath", "ice_spikes", "blade", "gust", "vortex", "drill", "sweep", "rift", "wave", "blade_fan", "wind_step", "wind_pull", "hurricane"],
}
## Без чего скилл почти бесполезен: хотя бы одно из этого должно быть рядом.
const NEEDS := {shatter = ["icicle", "frost", "ice_beam", "hail", "shackles", "ice_spikes"], wind_pull = ["sweep", "hurricane", "fire_ring", "flame", "ice_breath", "frost", "pillar", "fire_wall", "blade_fan"]}
const MODES := {S.FIRE: ["fire_mode"], S.WIND: ["fire_mode", "ice_mode"], S.BOTH: ["fire_mode"], S.COLD: ["ice_mode", "ice_mode", "chill"]}

## Набор для мага такой стихии и силы. Пусто: у этой стихии наборы по-прежнему свои (лёд).
static func deal(school: int, rank: int) -> Array[String]:
	var out: Array[String] = []
	if not PAIRS.has(school): return out
	var room: int = MANY[clampi(rank, 1, 3) - 1]
	var shield := randf() >= NO_SHIELD
	if shield: room -= 1
	var pair: Array = (PAIRS[school] as Array).pick_random()
	out.assign(pair)
	# маг ветра с режимом уже наполовину огненный или ледяной, поэтому такие реже
	if not _has_mode(out) and randf() < MODE[clampi(rank, 1, 3) - 1] * (0.5 if school == S.WIND else 1.0): out.append((MODES[school] as Array).pick_random())
	if not out.any(func(id: String) -> bool: return QUICK[school].has(id)): out.append(_weighed(QUICK[school]))
	# у мага двух стихий каждой не меньше двух, а если мест мало, то хотя бы по одному
	if school == S.BOTH or school == S.COLD:
		var two := Spells.School.ICE if school == S.COLD else Spells.School.FIRE
		for need: Array in [[two, 1], [Spells.School.WIND, 1], [two, 2], [Spells.School.WIND, 2]]:
			var q: Spells.School = need[0]
			while out.size() < room and out.filter(func(id: String) -> bool: return PLAN.has(id) and of(id) == q).size() < need[1]: _take(out, school, room, func(id: String) -> bool: return of(id) == q)
	while out.size() < room: _take(out, school, room, func(_id: String) -> bool: return true)
	if shield: out.append("shield")
	return out

static func of(id: String) -> Spells.School: return Mage.school_of(Kit.SKILLS[id][Kit.SKILL])
static func _has_mode(out: Array[String]) -> bool: return out.any(func(id: String) -> bool: return id in TOGGLES)

static func _take(out: Array[String], school: int, room: int, fits: Callable) -> void:
	var left := (REST[school] as Array).filter(func(id: String) -> bool: return not out.has(id) and fits.call(id) and not (NEEDS.has(id) and out.size() == room - 1 and not (NEEDS[id] as Array).any(out.has)))
	var id: String = left.pick_random()
	out.append(id)
	if NEEDS.has(id) and not (NEEDS[id] as Array).any(out.has): out.append(((NEEDS[id] as Array).filter(func(q: String) -> bool: return (REST[school] as Array).has(q))).pick_random())

static func _weighed(from: Dictionary) -> String:
	var sum := 0
	for k: String in from: sum += from[k]
	var at := randi() % sum
	for k: String in from:
		at -= from[k]
		if at < 0: return k
	return from.keys()[0]

## Планы, которые он с этим набором знает. Кулаки есть у всех.
static func plans(kit: Array[String]) -> Array:
	return kit.filter(func(id: String) -> bool: return PLAN.has(id)).map(func(id: String) -> int: return PLAN[id]) + [P.MELEE]

## Набор словами: «разрез, вихрь, фаербол, щит».
static func words(kit: Array[String]) -> String:
	return ", ".join(kit.map(func(id: String) -> String: return (Kit.SKILLS[id][Kit.TITLE] as String).to_lower()))
