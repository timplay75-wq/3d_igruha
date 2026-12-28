class_name ShieldKnight
extends Knight
## Рыцарь со щитом. Щит закрывает только спереди: магия проходит ослабленной, удары вблизи почти не проходят, а то, что он удержал, его не сбивает и не поджигает.
## На взмахе мечом он щит отводит и открыт. Сильный удар, порыв и сверло отбрасывают щит в сторону на полторы секунды.
## Столб из-под ног, вихрь и камень за спиной щит не держит.

signal blocked(h: Hit)                ## пришлось в щит
signal opened(h: Hit)                 ## щит отбросило

const PAST := [Hit.Kind.PILLAR, Hit.Kind.VORTEX, Hit.Kind.SLAM, Hit.Kind.BURN, Hit.Kind.POISON]   ## это щит не держит, откуда бы ни пришло

var _open_until := 0.0

func sort() -> String: return "shield"

func _measure() -> void:
	super()
	hp_max = Balance.BUCKLER_HP
	swift *= Balance.BUCKLER_SWIFT
	lunge_rest = Balance.BUCKLER_LUNGES
	hard_share = 0.5
	hops = false

func reset(at: Vector3, look: Vector3) -> void:
	_open_until = 0.0
	super(at, look)

func hard_blow() -> Act: return Act.BASH
func _turn_rate() -> float: return Balance.BUCKLER_TURN if guarding() else super()

## Щит сейчас перед ним.
func guarding() -> bool: return alive() and act in [Act.NONE, Act.LUNGE, Act.BASH] and not flung()
## Щит отброшен.
func flung() -> bool: return clock < _open_until

func holds(from: Vector3) -> bool:
	var to := from - global_position
	to.y = 0
	return guarding() and to.length() > 0.05 and rad_to_deg(facing().angle_to(to)) <= Balance.BUCKLER_ANGLE

func _guard(h: Hit) -> float:
	if h.ground or h.kind in PAST or not holds(h.pos): return h.amount
	if h.heavy or h.kind == Hit.Kind.GUST or h.amount >= Balance.BUCKLER_BREAK_AT:
		_open_until = clock + Balance.BUCKLER_OPEN
		h.stagger = maxf(h.stagger, Balance.BUCKLER_REEL)
		h.breaks_cast = true
		opened.emit(h)
		return h.amount * Balance.BUCKLER_LEAK
	h.held = true
	h.push *= 0.5
	h.stagger = 0.0
	h.breaks_cast = false
	h.burns = false
	blocked.emit(h)
	return h.amount * (Balance.BUCKLER_LETS_MELEE if h.kind == Hit.Kind.PUNCH or h.kind == Hit.Kind.SWORD else Balance.BUCKLER_LETS)
