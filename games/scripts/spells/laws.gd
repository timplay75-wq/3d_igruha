class_name Laws
## Общие правила: что бывает, когда одно заклинание встречает другое. Они одни на всех и знают о заклинании только его свойства:
##   стихия  heat(): 1 огонь, -1 лёд, 0 ни то ни другое. У ветра она меняется на лету
##   форма   DART бьёт в одного, BALL взрывается, CUT режет насквозь и летит дальше. То, что лежит на земле, это Field
##   сила    might(): 1 почти полный фаербол. Заряд, режим и всё, что уже потрачено по дороге, в неё входят
##
## Правила:
##   1. Сильный летит дальше и теряет столько, сколько было в слабом, слабый гаснет. Равные гаснут оба.
##   2. Ветер забирает стихию того, что рассёк или пролетел. Противная сначала только гасит прежнюю.
##   3. Огненный шар, рассечённый ветром, взрывается. Погас о ману или лёд: взрыва нет.
##   4. Огонь огню не помеха: горящий ветер и шар проходят насквозь, чуть ослабев, а два шара рвутся одним общим взрывом.
##   5. Лёд в огне тает, но забирает у огня половину своей силы. Долетит, только если был сильнее.
##   6. Огонь греет (Combat.heat, Field.warm), лёд студит (Combat.cool, Field.cool), а что от этого станет, решает сама вещь.
##
## Новое заклинание: снаряду дать стихию, форму и силу, месту на земле ответить на вопросы Field, и правила уже работают.
## Чем оно особенное, пишется в OWN: только отличия, остальное берётся от формы. Отличие для одного снаряда: Projectile.own.

enum Form { DART, BALL, CUT }

## Свойства по умолчанию.
const PLAIN := {
	form = Form.DART,
	might = Vector2(Balance.BOLT_MIGHT, Balance.BOLT_MIGHT),   # сила без заряда и с полным
	tough = 1.0,             # во сколько раз медленнее слабеет
	steady = false,          # вихрь не сбивает его с пути
	bends = false,           # доворачивает к врагу
	thins = true,            # разрез: слабея, становится уже
	push = 3.0,              # разрез: толчок
	chill = 0.35,            # сколько холода несёт, если ледяной
	trace = 0.35,            # какой след оставляет при двойном льде, м
	grips = false,           # держит ли этот след за ноги
	gap = 2.6,               # и через сколько метров следующий
	parts = false,           # колонна рассекает его надвое
}
## Отличия. Сверло это тот же разрез: узкий, крепкий, не сворачивает.
const OWN := {
	Projectile.Kind.BOLT: {bends = true},
	Projectile.Kind.SHARD: {},                                 # силу и урон ему даёт скилл
	Projectile.Kind.FIREBALL: {form = Form.BALL, might = Vector2(Balance.BALL_MIGHT, Balance.BALL_MIGHT + 1.0)},
	Projectile.Kind.BLADE: {form = Form.CUT, might = Vector2(Balance.BLADE_MIGHT, Balance.BLADE_MIGHT)},
	Projectile.Kind.WAVE: {form = Form.CUT, might = Vector2(Balance.WAVE_MIGHT, Balance.WAVE_MIGHT), push = 6.0, chill = 0.6, trace = 0.6, grips = true, parts = true},
	Projectile.Kind.DRILL: {form = Form.CUT, might = Balance.DRILL_MIGHT, tough = 2.0, steady = true, thins = false, push = Balance.DRILL_PUSH, chill = 0.8, trace = 0.55, grips = true, gap = 1.5},
}

static func of(kind: Projectile.Kind, what: String) -> Variant: return (OWN[kind] as Dictionary).get(what, PLAIN[what])

## Могут ли ветер и огонь, ветер и лёд меняться стихией: решают правила в меню.
static func mixes(heat: int) -> bool: return heat > 0 and Balance.WIND_FEEDS_FIRE or heat < 0 and Balance.WIND_TAKES_ICE

# ------------------------------------------------------------ встреча в воздухе
## a налетел на b в точке at. Да, если a на этом кончился. b правило гасит или ослабляет само.
static func meet(a: Projectile, b: Projectile, at: Vector3) -> bool:
	var cut := a.form() == Form.CUT
	var ball := b.form() == Form.BALL
	if ball and a.form() == Form.BALL: return _join(a, b, at)
	if ball and cut and a.heat() > 0: return _through(a, b)
	if a.source == b.source: b.shatter(); a.take(b.heat()); return false        # свой шар ветер только раздувает
	var mine := a.might()
	var its := b.might()
	if ball and cut and a.heat() < 0: return _melt(a, b, mine, its)
	var falls := its > mine - Balance.SHOTS_EVEN                                 # a не переживёт
	if its > mine + Balance.SHOTS_EVEN:
		if ball and cut: Combat.pop(a, a.global_position, mine, b.source as Mage)
		b.wear(mine)
	elif cut: b.shatter()
	else: b.perish(a)
	if cut and its <= mine + Balance.SHOTS_EVEN: a.take(b.heat())
	if not falls and not a.wear(its): return false
	if not cut: a.global_position = at; a.perish(b)
	elif its > mine + Balance.SHOTS_EVEN: a.eaten = true
	return true

## Огонь и огонь: насквозь, оба чуть слабее.
static func _through(a: Projectile, b: Projectile) -> bool:
	if b.wear(Balance.SAME_WEAR): b.fizzle()
	return a.wear(Balance.SAME_WEAR)

## Ледяной ветер тратит на шар весь лёд и дальше летит простым.
static func _melt(a: Projectile, b: Projectile, mine: float, its: float) -> bool:
	a.take(1)
	if b.wear(mine): b.fizzle()
	return a.wear(its * 0.5)

## Два шара: один общий взрыв, больше любого из них.
static func _join(a: Projectile, b: Projectile, at: Vector3) -> bool:
	a.charge = clampf(maxf(a.charge, b.charge) + 0.5 * minf(a.charge, b.charge), 0.0, 1.0)
	a.boom = Balance.BALLS_BOOM
	a.global_position = at.lerp(b.global_position, 0.5)
	b.fizzle()
	a._burst(Vector3.UP, null)
	return true

## Взмах и рассечение: удар ветром, который никуда не летит. heat: что в нём. Да, если он разрубил этот снаряд.
static func slash(p: Projectile, who: Mage, heat: int) -> bool:
	if p.dead or p.form() == Form.CUT: return false
	if p.form() != Form.BALL:
		if p.source == who: return false
	elif not mixes(1): return false
	elif heat > 0 and p.source != who:
		if p.wear(Balance.SAME_WEAR): p.fizzle()
		return false
	p.shatter()
	return true

# ------------------------------------------------------------ снаряд и то, что на земле
## Сгорит ли он в стене огня. Огненное и сам ветер через огонь проходят.
static func burns(kind: Projectile.Kind, school: Spells.School) -> bool:
	return of(kind, "form") == Form.DART and (school == Spells.School.ICE or kind == Projectile.Kind.BOLT)

## Влетел в вихрь. Да, если там и остался: мана гаснет, огонь его раздувает, сильный шар взрывает, лёд студит. Разрезы вихрь только сбивает с пути.
static func swallowed(p: Projectile, v: Vortex) -> bool:
	if p.form() == Form.BALL:
		if not mixes(1): return false
		if p.charge >= Balance.VORTEX_BOOM_AT: v.arm(p.source as Mage, p.charge)
		else: v.feed(lerpf(0.35, 0.8, p.charge))
	elif p.heat() < 0: v.freeze(0.35 + p.chill)
	elif p.heat() > 0: v.feed(0.35)
	elif Balance.VORTEX_EATS_BOLTS: v.life -= Balance.BOLT_EATS_VORTEX
	else: return false
	return true

## Лёд пролетел сквозь огонь на земле: платит силой огня, а у огня забирает половину своей. Да, если растаял.
static func cross_fire(p: Projectile, q: Field, at: Vector3) -> bool:
	var mine := p.might()
	var toll := q.might()
	var melted := toll > 0.0 and p.wear(toll)
	if toll > 0.0: p.steamed.emit(at)
	q.cool(mine * 0.5, p.source as Mage)
	q.torn(at, mine)
	return melted

## Влетел в чужую струю огнемёта. Да, если там и пропал. Лёд платит её силой и сбивает её. Ветер слабый в ней хлопает, сильный проскакивает горящим.
static func into_jet(p: Projectile, m: Mage, at: Vector3) -> bool:
	var its := Balance.FLAME_MIGHT * m.power(Spells.School.FIRE)
	var mine := p.might()
	if p.form() != Form.CUT:
		m.choke(mine)
		p.steamed.emit(at)
		return p.wear(its)
	if p.heat() < 0: mine *= 1.4
	if mine >= its * 0.9: m.choke(mine * 0.7); return false
	Combat.pop(p, at, 0.35 if mine > its * 0.5 else 0.05, m)
	m.choke(mine * 0.6)
	p.eaten = true
	return true

## Ветер пролетел над местом на земле и унёс немного его самого: слабый огонь сдувает, лёд сметает. Ледяной студит огонь, горящий топит лёд.
static func brush(p: Projectile, q: Field) -> void:
	var k := p.might() * Balance.WIND_BRUSH
	var who := p.source as Mage
	if q.hot():
		if p.heat() < 0: q.cool(k * 2.0, who)
		elif q.loose(): q.cool(k, who)
	elif q.breaks(): q.warm(p.might() * 0.5 if p.heat() > 0 else k * 0.5, who)
