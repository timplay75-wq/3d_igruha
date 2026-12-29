class_name Spells
## Список скиллов, у каждого из которых свой файл. Прежние двенадцать живут в самом маге (Mage).
## Новый скилл: файл, наследник Spell, строка здесь, строка в Kit.SKILLS и значок assets/icons/<id>.svg.

enum School { MANA, FIRE, WIND, ICE }

const FIRST := 100                    ## номера этих скиллов в Mage.Skill идут отсюда
## id: файл. Порядок менять нельзя: от него зависят номера в Kit.
const FILES := {
	icicle = "ice/icicle",
	ice_wall = "ice/ice_wall",
	frost = "ice/frost",
	chill = "ice/chill",
	ice_beam = "ice/ice_beam",
	shackles = "ice/shackles",
	hail = "ice/hail",
	shatter = "ice/shatter",
	ice_mode = "ice/ice_mode",
	fire_mode = "fire/fire_mode",
	fire_wall = "fire/fire_wall",
	meteor = "fire/meteor",
	fire_ring = "fire/fire_ring",
	phoenix = "fire/phoenix",
	hurricane = "wind/hurricane",
	blade_fan = "wind/blade_fan",
	wind_step = "wind/wind_step",
	ice_breath = "ice/ice_breath",
	ice_spikes = "ice/ice_spikes",
	fire_swarm = "fire/fire_swarm",
	wind_pull = "wind/wind_pull",
}
## Чем колдуют только враги: у героя, в меню и в наборах их нет. Номера идут от FOES_FIRST.
const FOES_FIRST := 200
const FOES := {
	goblin_heal = "goblin/goblin_heal",
	goblin_rage = "goblin/goblin_rage",
}

## Стихия скилла по папке, где лежит его файл.
static func school(id: String) -> School: return School.MANA if FOES.has(id) else {"i": School.ICE, "f": School.FIRE}.get((FILES[id] as String)[0], School.WIND)
static func has(id: String) -> bool: return FILES.has(id) or FOES.has(id)
static func number(id: String) -> int: return FOES_FIRST + FOES.keys().find(id) if FOES.has(id) else FIRST + FILES.keys().find(id)
static func id_of(n: int) -> String: return FOES.keys()[n - FOES_FIRST] if n >= FOES_FIRST else FILES.keys()[n - FIRST]

static func make(id: String, who: Mage) -> Spell:
	var s: Spell = (load("res://scripts/spells/%s.gd" % (FOES[id] if FOES.has(id) else FILES[id])) as GDScript).new()
	s.id = id
	s.mage = who
	return s

## Какой стихии удар.
static func school_of(k: Hit.Kind) -> School:
	match k:
		Hit.Kind.FIREBALL, Hit.Kind.PILLAR, Hit.Kind.FLAME, Hit.Kind.BURN: return School.FIRE
		Hit.Kind.BLADE, Hit.Kind.GUST, Hit.Kind.VORTEX: return School.WIND
		Hit.Kind.ICE: return School.ICE
	return School.MANA
