class_name AILevel
extends RefCounted
## Насколько маг хорош. Здоровье, мана и урон у всех одинаковые, отличается голова: реакция, точность, тактика.

enum School { FIRE, WIND, BOTH, ICE, COLD }      ## порядок хранится в файле настроек: новое только в конец
const SCHOOLS: Array[String] = ["Огонь", "Ветер", "Огонь и ветер", "Лёд", "Ветер и лёд"]
const ICONS: Array[Array] = [["flame"], ["vortex"], ["flame", "vortex"], ["icicle"], ["vortex", "icicle"]]      ## значки стихии в меню
enum Temper { PLAIN, CAREFUL, BOLD }
const TEMPERS: Array[String] = ["Обычный", "Осторожный", "Напористый"]
const TEMPER_NOTES: Array[String] = ["то давит, то отходит", "держится далеко, за щитом и за спинами рыцарей", "идёт вплотную и не отпускает"]

var school := School.FIRE
var temper := Temper.PLAIN
var title := ""
var reaction := 0.30              ## секунд от события до того, как маг его «увидел»
var aim_error := 4.0              ## градусов
var aim_speed := 10.0             ## как быстро доводит прицел
var lead := 0.8                   ## насколько верно берёт упреждение
var dodge_bolt := 0.6             ## вероятность, что вообще среагирует
var dodge_big := 0.88
var miss_mark := 0.3              ## как часто зевает метку столба под собой
var shield_skill := 0.5
var punish := 0.6                 ## как охотно наказывает за каст, зелье, пустую ману
var aggression := 0.55
var mood := Vector2(0, 1)         ## в каких пределах меняется его напор
var keeps := Vector2(0, 99)       ## не ближе и не дальше этого от врага, если план сам не зовёт вплотную
var taste := {}                   ## во сколько раз охотнее берётся за приём
var gap := 0.55                   ## пауза между решениями
var feint := 0.0                  ## ложный замах фаербола
var cover := 0.4                  ## любит прятаться за колонны
var careless := 0.0               ## как часто бросает фаербол, не глядя, что впереди: колонна или он сам
var fire_care := 1.0              ## насколько обходит горящую землю
var combo := 0.0                  ## как часто связывает скиллы: столбом выгоняет под фаербол
var vortexes := 1                 ## сколько своих вихрей держит разом
var mates := 0.0                  ## как часто смотрит, не заденет ли своих рыцарей
var habit := 0.0                  ## насколько верен своим привычкам: такого можно заучить
var nimble := false               ## мечется: рывком вперёд, порыв, разрез и назад
var swift := 1.0                  ## ходит быстрее или медленнее
var dash_back := 1.0              ## рывок возвращается быстрее
var potions := 2
var kit: Array[String] = []          ## набор на этот бой (Spellbook). Пусто: прежний, у каждой стихии один
var reads := 0.0                  ## насколько читает чужую магию: отвечает на снаряды, пускает свой ветер через чужой огонь
# вид: уровень 1, 2, 3, цвет мантии, каймы и рост
var rank := 1
var robe := Vector3.ONE
var trim := Vector3.ONE
var tall := 1.0

static func get_level(i: int, of := School.FIRE, how := Temper.PLAIN) -> AILevel:
	var l := AILevel.new()
	l.rank = clampi(i, 1, 3)
	match l.rank:
		1:
			l.title = "Ученик огня"
			l.reaction = 0.40; l.aim_error = 7.0; l.aim_speed = 6.5; l.lead = 0.45
			l.dodge_bolt = 0.38; l.dodge_big = 0.55; l.shield_skill = 0.35; l.punish = 0.30
			l.aggression = 0.40; l.gap = 0.95; l.cover = 0.15; l.potions = 1
			l.careless = 0.80; l.fire_care = 0.35; l.combo = 0.05; l.miss_mark = 0.50
			l.robe = Vector3(0.75, 1.9, 1.3); l.trim = Vector3(0.75, 0.9, 0.8); l.tall = 0.96
		2:
			l.title = "Боевой маг"
			l.reaction = 0.33; l.aim_error = 5.0; l.aim_speed = 9.5; l.lead = 0.65
			l.dodge_bolt = 0.52; l.dodge_big = 0.65; l.shield_skill = 0.65; l.punish = 0.50
			l.aggression = 0.58; l.gap = 0.70; l.cover = 0.40; l.feint = 0.04; l.potions = 2
			l.careless = 0.25; l.mates = 0.6; l.fire_care = 0.85; l.combo = 0.20; l.miss_mark = 0.38; l.habit = 0.4
		3:
			l.title = "Архимаг пламени"
			# маг огня в кастах почти стоит, поэтому голова у него нужна острее, а шустрому магу ветра хватает и попроще
			var e: float = Balance.FOE_EDGE + {School.FIRE: 0.5, School.WIND: -0.15, School.BOTH: 0.0, School.ICE: 0.5, School.COLD: 0.1}[of]
			l.reaction = lerpf(0.30, 0.21, e); l.aim_error = lerpf(4.4, 2.6, e); l.aim_speed = 13.0; l.lead = lerpf(0.78, 0.95, e)
			l.dodge_bolt = lerpf(0.60, 0.78, e); l.dodge_big = lerpf(0.68, 0.92, e); l.shield_skill = lerpf(0.72, 0.85, e); l.punish = lerpf(0.62, 0.88, e)
			l.aggression = lerpf(0.66, 0.72, e) + (0.08 if of == School.FIRE else 0.0); l.gap = lerpf(0.55, 0.28, e); l.cover = 0.60; l.feint = 0.12; l.potions = 3
			l.careless = 0.0; l.mates = 1.0; l.fire_care = 1.0; l.combo = lerpf(0.40, 0.65, e); l.miss_mark = lerpf(0.28, 0.10, e); l.habit = 0.8
			l.robe = Vector3(0.20, 0.27, 0.30); l.trim = Vector3(1.25, 1.7, 1.6); l.tall = 1.06
	l.school = of
	l.reads = [0.0, 0.6, 1.0][l.rank - 1]
	# повадки стихий: маг ветра наскакивает и отскакивает, маг огня медленный и берёт точностью
	if Balance.FOE_GAIT and of == School.WIND:
		l.nimble = i > 1
		if i == 2: l.gap = 0.90; l.aim_error = 5.6
		l.swift = 1.12 if l.nimble else 1.05
		l.dash_back = 1.5 if l.nimble else 1.2
	elif Balance.FOE_GAIT and of == School.FIRE:
		l.swift = 0.92
		if i == 2: l.reaction = 0.30; l.aim_error = 4.2; l.lead = 0.80; l.gap = 0.50; l.dodge_big = 0.72; l.combo = 0.40; l.careless = 0.1
	elif Balance.FOE_GAIT and of == School.ICE:
		l.swift = 0.96
		l.cover = minf(1.0, l.cover + 0.1)
		# лёд сам бьёт слабо, берёт расчётом: ловит, держит и добивает
		if i == 2: l.reaction = 0.29; l.aim_error = 3.8; l.lead = 0.85; l.gap = 0.45; l.dodge_big = 0.74; l.dodge_bolt = 0.58; l.combo = 0.45; l.punish = 0.62
	if of == School.ICE:
		l.title = ["Ученик льда", "Боевой маг льда", "Архимаг стужи"][l.rank - 1]
		l.trim = Vector3.ONE
	elif of == School.COLD:
		l.title = ["Ученик вьюги", "Маг ветра и льда", "Архимаг вьюги"][l.rank - 1]
		l.robe = [Vector3(0.9, 1.25, 1.5), Vector3(0.75, 0.95, 1.25), Vector3(0.34, 0.42, 0.62)][l.rank - 1]
		l.trim = Vector3(0.75, 1.0, 1.3)
	elif of != School.FIRE:
		var wind := of == School.WIND
		l.title = [["Ученик ветра", "Боевой маг ветра", "Архимаг бури"], ["Ученик двух стихий", "Маг огня и ветра", "Архимаг огненной бури"]][0 if wind else 1][clampi(i, 1, 3) - 1]
		if wind: l.robe = [Vector3(1.0, 1.3, 1.3), Vector3(1.0, 0.9, 0.9), Vector3(0.4, 0.34, 0.4)][clampi(i, 1, 3) - 1]
		l.trim = Vector3.ONE
	l._behave(how)
	return l

## Характер не делает мага ни сильнее, ни слабее: меняется только, где он держится и за что берётся охотнее.
func _behave(how: Temper) -> void:
	temper = how
	var p := AIBrain.Plan
	match how:
		Temper.CAREFUL:
			aggression *= 0.55
			mood = Vector2(0.0, 0.4)
			keeps = Vector2(8.5, 99)
			shield_skill = minf(0.95, shield_skill + 0.25)
			cover = minf(1.0, cover + 0.35)
			taste = {p.MELEE: 0.35, p.FLAME: 0.45, p.BLADE: 0.6, p.BOLTS: 1.15, p.FIREBALL: 1.2, p.PILLAR: 1.2, p.VORTEX: 1.2, p.GUST: 1.2, p.BEAM: 0.6, p.WALL: 1.3, p.HAIL: 1.2, p.SWEEP: 0.4, p.RING: 0.6, p.HURRICANE: 0.5, p.PHOENIX: 0.4, p.STEP: 0.4, p.FAN: 0.6, p.METEOR: 1.2, p.FIREWALL: 1.25, p.SWARM: 1.15, p.DRILL: 1.2}
		Temper.BOLD:
			aggression = minf(1.0, aggression + 0.35)
			mood = Vector2(0.6, 1.0)
			keeps = Vector2(0, 5.2)
			gap *= 0.85
			cover *= 0.3
			taste = {p.MELEE: 1.5, p.FLAME: 1.4, p.BLADE: 1.3, p.BOLTS: 0.85, p.FIREBALL: 0.9, p.PILLAR: 0.8, p.BEAM: 1.3, p.SHATTER: 1.2, p.WALL: 0.6, p.SWEEP: 1.4, p.RING: 1.3, p.HURRICANE: 1.4, p.PHOENIX: 1.4, p.STEP: 1.4, p.PULL: 1.3, p.FAN: 1.3, p.METEOR: 0.8, p.DRILL: 0.7}
