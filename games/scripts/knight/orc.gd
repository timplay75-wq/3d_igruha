class_name Orc
extends HeavyKnight
## Орк: выше и тяжелее всех, с длинным зазубренным тесаком. Сбить его удар трудно: нужно много урона почти подряд (ORC_POISE).
## Взмах, удар сверху, рубка с шагом из трёх ударов, а того, кто вплотную, отпихивает кулаком.
## Издалека прыгает: бьёт по кругу там, где приземлился, и ломает мана-щит, а потом вытаскивает тесак и открыт.
## Или режет воздух на месте: следы повисают перед ним, потом по очереди летят туда, где сейчас герой (AirCut).

signal loosed(p: Arrow)
signal carved(i: int)                  ## прорезал воздух, след повис
signal slammed_down(at: Vector3)       ## приземлился и ударил

const AHEAD := 0.9                     ## тесак бьёт в землю в стольких метрах перед ним

var cut := 0                           ## который удар рубки идёт
var hung := 0                          ## сколько следов уже прорезал
var sent := 0                          ## и сколько из них улетело
var _poise := 0.0
var _far := 0.0                        ## длина этого прыжка
var _slammed := false

func sort() -> String: return "orc"

func _measure() -> void:
	super()
	hp_max = Balance.ORC_HP
	swift = Balance.KNIGHT_SWIFT * Balance.ORC_SWIFT
	lunge_rest = Balance.ORC_LEAPS
	heft = Balance.ORC_HEFT
	hard_share = 0.25
	mercy = Balance.ORC_OWN
	wits = 0.7

func hit_radius() -> float: return Balance.ORC_RADIUS
func tall() -> float: return Balance.ORC_TALL

func reset(at: Vector3, look: Vector3) -> void:
	_poise = 0.0
	super(at, look)

func _set_act(a: Act) -> void:
	cut = 0
	hung = 0
	sent = 0
	_slammed = false
	super(a)

func _live(dt: float) -> void:
	_poise = maxf(0.0, _poise - Balance.ORC_POISE_BACK * dt)
	super(dt)

# ------------------------------------------------------------ сбить его
func _shrugs(_h: Hit) -> bool: return _poise < Balance.ORC_POISE

func _flinch(h: Hit) -> void:
	if h.drips(): return
	_poise += h.amount
	if _shrugs(h): return
	h.stagger = maxf(h.stagger, Balance.ORC_REELS)
	super(h)
	_poise = 0.0

# ------------------------------------------------------------ прыжок
## В воздухе ли он: 0 только оторвался, 1 приземлился. Меньше нуля: стоит на земле.
func flight() -> float: return (act_time - _blow.windup) / _blow.lasts if act == Act.LUNGE and _fell and not _slammed else -1.0

func _leap() -> float:
	var to := Place.flat(intent.aim - global_position)
	return clampf(minf(to.length() - AHEAD, Combat.free_distance(self, chest(), facing(), _blow.far + 1.0) - hit_radius() - 0.1), 0.2, _blow.far)

## Куда придётся удар.
func lands_at() -> Vector3:
	var left := _leap() if not _fell else _far * (1.0 - clampf(flight(), 0.0, 1.0)) if not _slammed else 0.0
	return Place.flat(global_position) + facing() * (left + minf(AHEAD, maxf(0.0, Combat.free_distance(self, chest(), facing(), left + AHEAD) - left - 0.1)))

func _dart() -> Vector3: return _way * _far / float(_blow.lasts) if act == Act.LUNGE else super()

func strikes_in(m: Fighter) -> float:
	if act != Act.LUNGE: return super(m)
	if _slammed or Place.flat(m.global_position - lands_at()).length() - m.hit_radius() > _blow.reach: return INF
	return maxf(0.0, _blow.windup + _blow.lasts - act_time)

func _slam() -> void:
	_slammed = true
	_left = 0.0
	var at := lands_at()
	var mid := at + Vector3.UP * Balance.CHEST
	slammed_down.emit(at)
	Combat.strike(self, chest(), _way, _blow.reach, _blow.damage, Spells.School.MANA)
	for m in Combat.fighters(self):
		if m == self or not m.alive() or _got.has(m) or not Balance.KNIGHT_HITS_OWN and not against(m): continue
		var to := Place.flat(m.global_position - at)
		if to.length() - m.hit_radius() > _blow.reach or Combat.wall_between(self, mid, m.chest()): continue
		_got.append(m)
		var way := to.normalized() if to.length() > 0.1 else _way
		var h := Hit.make(Hit.Kind.SWORD, _blow.damage, self, m.chest() - way * m.hit_radius())
		h.push = way * _blow.push
		h.stagger = _blow.stagger
		h.heavy = true
		blow_landed.emit(m, Act.LUNGE)
		m.take_hit(h)

# ------------------------------------------------------------ удары
func _strike() -> void:
	# рубка: удар прошёл, шаг и следующий с другой стороны. Между ними он доворачивает
	if act == Act.FLURRY and _fell and act_time >= _blow.windup + _blow.lasts and cut + 1 < _blow.cuts:
		cut += 1
		act_time = _blow.windup - _blow.gap
		_fell = false
		_got.clear()
	if act == Act.CUTS and hung < _blow.carve.size() and act_time >= _blow.carve[hung]:
		hung += 1
		carved.emit(hung - 1)
	var was := _fell
	super()
	if act == Act.LUNGE and _fell and not was: _far = _leap(); _left = _far
	elif act == Act.LUNGE and _fell and not _slammed and act_time >= _blow.windup + _blow.lasts: _slam()
	elif act == Act.CUTS and _fell and sent < hung and act_time >= _blow.windup + _blow.gap * sent:
		sent += 1
		loosed.emit(AirCut.send(self, _blow, sent - 1))

func _cut() -> void: if act != Act.LUNGE and act != Act.CUTS: super()

## Первый удар рубки справа, второй слева, третий снова справа, самый сильный.
func _edge(h: Hit, _m: Fighter) -> void:
	if act == Act.FLURRY and cut + 1 == _blow.cuts: h.amount *= _blow.last; h.push *= 2.0; h.stagger *= 2.5
