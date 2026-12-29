class_name Raid
extends Node
## Солдаты в деревне. Когда герой подходит, они уже внутри и громят её: мечники рубят лавку и дом, лучник бьёт по прилавку, второй поглядывает на ворота.
## Сильный рыцарь ломает кузницу и на шум не отвлекается: вступает, когда остальных осталось двое, или если ударили его самого.
## Места лежат в Hamlet, кто здесь против кого, ведут обычные Garrison.

const JOINS := 2                      ## сильный рыцарь вступает, когда остальных столько
const EARSHOT := 34.0                 ## с этого расстояния слышно, как ломают деревню

var duel: Duel
var hero: Mage
var home := Vector3.ZERO              ## колодец
var crew: Garrison
var chief: Garrison
var _rest := {}                       ## пост: когда ударит снова
var _t := 0.0

func setup(d: Duel) -> void:
	duel = d
	hero = d.hero

## Солдаты стоят на постах. band: четверо, boss: сильный рыцарь.
func begin(band: Garrison, boss: Garrison, well: Vector3) -> void:
	crew = band
	chief = boss
	home = well
	_rest.clear()
	_turn(crew, Hamlet.RAIDERS)
	_turn(chief, [Hamlet.CHIEF])
	crew.pastime = _smash
	chief.pastime = _smash
	chief.deaf = true
	chief.sight = 0.0
	chief.squad = crew.squad                                          # вступит в тот же строй, иначе лезли бы вразнобой

func stop() -> void:
	crew = null
	chief = null

func _turn(g: Garrison, spots: Array) -> void:
	for i in mini(g.guards.size(), spots.size()):
		var q := g.guards[i]
		q.watch = home + BuiltArena.v3(spots[i][1])
		q.who.yaw = Garrison._yaw(q.watch - q.home)
		var k := q.knight()
		if not k.blow_fell.is_connected(_struck): k.blow_fell.connect(_struck.bind(k))

func _physics_process(dt: float) -> void:
	_t += dt
	if crew == null or chief.guards.is_empty() or not hero.alive(): return
	var g := chief.guards[0]
	if g.mood != Garrison.Mood.CALM or not g.who.alive(): return
	var left := crew.guards.filter(func(q: Garrison.Guard) -> bool: return q.who.alive()).size()
	if left <= JOINS and (left == 0 or crew.fighting()) and crew._on_land(): chief._notice(g)

# ------------------------------------------------------------ громят
func _smash(g: Garrison.Guard, it: Intent) -> void:
	if g.who == crew.guards[-1].who or hero.global_position.distance_to(home) > EARSHOT: return
	if not _rest.has(g): _rest[g] = _t + randf_range(0.0, 1.5)
	if _t < _rest[g]: return
	if g.who is Archer: it.shot = true; _rest[g] = _t + randf_range(4.0, 6.0)
	elif g.who is HeavyKnight: it.chop = true; _rest[g] = _t + randf_range(2.6, 3.8)
	else: it.swing = true; _rest[g] = _t + randf_range(1.3, 2.4)

## Удар пришёлся по дереву: щепки, пыль, треск.
func _struck(_a: Knight.Act, k: Knight) -> void:
	if crew == null or k is Archer: return
	var g := chief if k is HeavyKnight else crew
	if g.mood_of(k) != Garrison.Mood.CALM: return
	var at := k.global_position + k.facing() * 1.3 + Vector3.UP * 0.9
	Sfx.play("crash", at, -5.0 if k is HeavyKnight else -9.0, 0.85 if k is HeavyKnight else 1.1, 0.12)
	Fx.dust(at, -k.facing(), 6, 1.4, 0.5, 0.7)
	Fx.sparks(at, -k.facing(), Color(0.75, 0.55, 0.32), 8, 3.0, 50.0, 0.5, 0.6)
