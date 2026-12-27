class_name Echo
extends Node
## Что бой делает с самой картой. Слушает всё, что летит, рвётся и горит, и рассказывает об этом одинаково, кто бы ни ударил.
## По этим рассказам ломаются вещи (Things) и остаются следы (Traces). Новой стихии достаточно назвать свои удары здесь.

signal struck(b: Blow)                ## разовый удар или взрыв
signal flamed(m: Mage)                ## десять раз в секунду, пока струя огнемёта бьёт
signal whirled(v: Vortex)             ## и пока крутится вихрь

const TICK := 0.1

class Blow:
	var at := Vector3.ZERO
	var normal := Vector3.ZERO        ## стена, в которую попало; ноль: не в стену
	var radius := 0.2                 ## на сколько метров вокруг достаёт
	var force := 0.0                  ## урон в самой середине
	var fire := false
	var cuts := false                 ## режет, а не рвёт
	var wide := 0.0                   ## половина ширины разреза
	var who: Fighter
	var id := 0                       ## чтобы одним разрезом не задеть одну вещь дважды

static func blow(at: Vector3, radius: float, force: float, fire: bool, who: Fighter) -> Blow:
	var b := Blow.new()
	b.at = at; b.radius = radius; b.force = force; b.fire = fire; b.who = who
	return b

var _t := 0.0
var _known := {}

func _enter_tree() -> void: get_tree().node_added.connect(_meet)
func _exit_tree() -> void: get_tree().node_added.disconnect(_meet)
func _ready() -> void: for f in get_tree().get_nodes_in_group("fighters"): _meet(f)

func _physics_process(dt: float) -> void:
	_t -= dt
	if _t > 0.0: return
	_t += TICK
	for f in get_tree().get_nodes_in_group("fighters"): if f is Mage and (f as Mage).flaming: flamed.emit(f)
	for v in get_tree().get_nodes_in_group("vortexes"): whirled.emit(v)

func _meet(n: Node) -> void:
	if n is Projectile:
		var p := n as Projectile
		p.burst.connect(func(at: Vector3, normal: Vector3, target: Fighter) -> void: _landed(p, at, normal, target))
	elif n is FirePillar:
		var z := n as FirePillar
		z.erupted.connect(func() -> void: struck.emit(blow(z.global_position + Vector3.UP * 0.6, Balance.PILLAR_RADIUS, Balance.PILLAR_DAMAGE, true, z.source)))
	elif n is Vortex:
		var v := n as Vortex
		v.boomed.connect(func(at: Vector3, radius: float) -> void: struck.emit(blow(at, radius, Balance.VORTEX_BOOM_DAMAGE, true, v.bomber)))
	elif n is Fighter: _follow(n as Fighter)

## Бойца слушаем один раз, сколько бы он ни входил в сцену.
func _follow(f: Fighter) -> void:
	if _known.has(f): return
	_known[f] = true
	f.slammed.connect(func(at: Vector3, _n: Vector3) -> void: _hit(at, 0.6, 26.0, f))
	if f is Mage:
		var m := f as Mage
		m.punch_swung.connect(func(_i: int) -> void: _hit(m.chest() + m.facing() * 0.9, 0.6, 8.0, m))
		m.backfired.connect(func(power: float) -> void: struck.emit(blow(m.chest(), 1.2, 30.0 * power, true, m)))
	elif f is Knight:
		var k := f as Knight
		k.blow_fell.connect(func(_a: Knight.Act) -> void: _hit(k.chest() + k.facing() * 1.3, 0.8, 14.0, k))

func _hit(at: Vector3, radius: float, force: float, who: Fighter) -> void: struck.emit(blow(at, radius, force, false, who))

func _landed(p: Projectile, at: Vector3, normal: Vector3, target: Fighter) -> void:
	if p.eaten or p.burnt: return
	var b := blow(at, 0.25, Balance.BOLT_DAMAGE, false, p.source)
	b.id = p.get_instance_id()
	if p.kind == Projectile.Kind.FIREBALL:
		b.radius = Balance.fireball_blast(p.charge) * p.boom
		b.force = Balance.fireball_damage(p.charge)
		b.fire = true
	elif p.cuts():
		b.cuts = true
		b.fire = p.lit
		b.wide = p.radius
		b.force = Balance.BLADE_DAMAGE * p.power
	if target == null and absf(normal.y) < 0.5: b.normal = normal
	struck.emit(b)
