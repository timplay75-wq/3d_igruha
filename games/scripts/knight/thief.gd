class_name Thief
extends Knight
## Вор с кинжалами. Быстрый и хилый, бьёт часто и слабо, но каждый удар сбивает каст.
## Два рывка подряд, потом несколько секунд ни одного: тогда его и ловить. Неуязвимости в рывке нет.
## Сильный (veteran) живучее, его кинжал отравлен, а под ноги он бьёт дымовую шашку и на пару секунд почти пропадает из виду.

signal vanished
signal showed                          ## снова видно

@export var veteran := false

var charges := Balance.THIEF_HOPS
var smoke_in := 0.0                   ## через сколько снова может бросить шашку
var hidden_left := 0.0

var _refill := 0.0

func sort() -> String: return "thief_strong" if veteran else "thief"

func _measure() -> void:
	super()
	hp_max = Balance.THIEF_STRONG_HP if veteran else Balance.THIEF_HP
	swift *= Balance.THIEF_STRONG_SWIFT if veteran else Balance.THIEF_SWIFT
	hop_every = 0.0
	hard_share = 0.0
	wits = 0.9 if veteran else 0.7          # поле он читает лучше простого рыцаря

func reset(at: Vector3, look: Vector3) -> void:
	charges = Balance.THIEF_HOPS
	_refill = 0.0
	smoke_in = 2.5
	hidden_left = 0.0
	super(at, look)

func hard_blow() -> Act: return Act.SWING
func unseen() -> bool: return hidden_left > 0.0
func can_hop() -> bool: return charges > 0 and bound_left <= 0.0 and (act == Act.NONE or act == Act.SWING and winding() and not locked())
func can_smoke() -> bool: return veteran and Balance.SMOKE_TIME > 0.0 and smoke_in <= 0.0 and act == Act.NONE

func _live(dt: float) -> void:
	if charges < Balance.THIEF_HOPS:
		_refill -= dt
		if _refill <= 0.0: charges = Balance.THIEF_HOPS
	smoke_in = maxf(0.0, smoke_in - dt)
	if unseen():
		hidden_left -= dt
		if hidden_left <= 0.0: _show()
	super(dt)
	if act == Act.SMOKE and act_time >= Balance.SMOKE_THROW:
		smoke_in = Balance.SMOKE_EVERY
		hidden_left = Balance.SMOKE_TIME
		_set_act(Act.NONE)
		vanished.emit()

func _start() -> void:
	if intent.smoke and can_smoke(): _set_act(Act.SMOKE)
	else: super()

func _set_act(a: Act) -> void:
	# замахнулся или получил так, что пошатнулся: снова виден
	if unseen() and a in [Act.SWING, Act.STAGGER, Act.DEAD]: _show()
	super(a)

func _show() -> void:
	hidden_left = 0.0
	showed.emit()

func _hop() -> void:
	super()
	charges -= 1
	_refill = Balance.THIEF_REST

func _edge(h: Hit, m: Fighter) -> void: if veteran and against(m) and Balance.POISON_DPS > 0.0: h.poison = Balance.POISON_TIME
