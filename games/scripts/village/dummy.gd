class_name Dummy
extends Fighter
## Манекен: стоит на месте, урон принимает по обычным правилам, но не падает. Здоровье тратится, а без ударов возвращается.
## Со щитом держит удары спереди точно как рыцарь со щитом (ShieldKnight.meet).

signal blocked(h: Hit)
signal opened(h: Hit)

const QUIET := 3.0                    ## столько тишины, и серия ударов кончилась

var buckler := false                  ## со щитом
var last := 0.0                       ## последний удар
var sum := 0.0                        ## урон за серию
var hits := 0
var long := 0.0                       ## сколько серия длится
var _hit_at := -9.0
var _from := 0.0
var _open_until := 0.0

func _ready() -> void:
	super()
	var s := CapsuleShape3D.new()
	s.radius = Balance.BODY_RADIUS
	s.height = 1.8
	var c := CollisionShape3D.new()
	c.shape = s
	c.position.y = 0.92
	add_child(c)
	hp_max = 100.0
	hp = hp_max
	endless_hp = true
	control = true                                                    # иначе удары его не берут
	hurt.connect(_count)
	if DisplayServer.get_name() != "headless": add_child(DummyLook.new())

func _slide(_dt: float) -> void: _push = Vector3.ZERO; velocity = Vector3.ZERO
func shove(_v: Vector3) -> void: pass

func flung() -> bool: return clock < _open_until
func holds(from: Vector3) -> bool:
	var to := from - global_position
	to.y = 0
	return buckler and not flung() and to.length() > 0.05 and rad_to_deg(facing().angle_to(to)) <= Balance.BUCKLER_ANGLE

func _guard(h: Hit) -> float:
	var held := holds(h.pos)
	var out := ShieldKnight.meet(h, held)
	if h.held: blocked.emit(h)
	elif ShieldKnight.flings(h, held):
		_open_until = clock + Balance.BUCKLER_OPEN
		opened.emit(h)
	return out

func _count(_h: Hit, dealt: float) -> void:
	if clock - _hit_at > QUIET: sum = 0.0; hits = 0; _from = clock
	_hit_at = clock
	last = dealt
	sum += dealt
	hits += 1
	long = clock - _from

func rate() -> float: return sum / maxf(long, 1.0)
## Насколько ещё видно итог серии: 1 только что били, 0 забыто.
func fresh() -> float: return clampf(QUIET + 1.0 - (clock - _hit_at), 0.0, 1.0)
