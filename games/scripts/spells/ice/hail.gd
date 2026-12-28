extends Spell
## Град: снежинка на земле под прицелом, потом три секунды туда сыплются глыбы льда. У каждой заранее видна тень.
## Кто стоит, того избивает и морозит, кто вышел, тот цел. Хозяина бьёт так же. Гасит под собой огонь, леденит вихрь.

var _done := false
var _rise: GPUParticles3D

func cost() -> float: return Balance.HAIL_COST
func walk() -> float: return Balance.HAIL_MOVE
func turn() -> float: return 12.0

func begin() -> void:
	_done = false
	_rise = IceShotsFx.rising(mage)
	Sfx.play("hail", mage.muzzle())

func run(_dt: float) -> bool:
	if t < Balance.HAIL_CAST: return false
	if not _done: _done = true; call_down(ground(Balance.HAIL_REACH))
	return t >= Balance.HAIL_CAST + Balance.HAIL_RECOVER

func call_down(at: Vector3) -> Storm:
	var s := _make(at)
	IceShotsFx.hail_noise(s)
	mage.spell_cast.emit(id)
	return s

func _make(at: Vector3) -> Storm:
	var s := Storm.new()
	s.radius = Balance.HAIL_RADIUS * mage.size(Spells.School.ICE)
	s.every = Balance.HAIL_EVERY / pow(mage.size(Spells.School.ICE), 2.0)
	s.left = Balance.HAIL_LASTS * mage.lasts(Spells.School.ICE)
	s.place(mage, id, at)
	IceShotsFx.hail(s)
	return s

func stop(_broken: bool) -> void:
	if _rise: _rise.emitting = false; Fx._die(_rise, 0.6); _rise = null

func warm() -> void:
	var s := _make(Vector3(1, 0, 1))
	s.set_physics_process(false)
	s.dropping.emit(Vector3(1, 0, 1), 0.3)
	s.landed.emit(Vector3(1, 0, 1), false)

# ---------- вид
func hands() -> Array: return [IceFx.of(mage), 0.5 + 1.9 * minf(1.0, t / Balance.HAIL_CAST)]
## Поднимает руки к небу и рывком опускает.
func pose(s: float, _mine: bool) -> Dictionary:
	if _done: return {pos = Vector3(s * 0.27, 0.98, 0.50), dir = Vector3(-s * 0.1, -0.35, 1), palm = Vector3(0, -1, 0.2), bend = 0.26, nod = 0.05, curl = 0.05, k = 40.0}
	var f := smoothstep(0.0, 1.0, minf(1.0, t / Balance.HAIL_CAST))
	return {pos = Vector3(s * lerpf(0.34, 0.24, f), lerpf(1.05, 1.92, f), lerpf(0.30, 0.10, f)), dir = Vector3(-s * 0.15, 1, 0.15), palm = Vector3(-s * 0.35, 0.3, 0.8), pole = Vector3(s, -0.3, 0.1), bend = -0.16 * f, nod = -0.22 * f, curl = 0.2, k = 20.0}

## Сам град. Пока он идёт, это ледяное место: разрез сквозь него леденеет, а порыв его сносит.
class Storm extends Field:
	signal dropping(at: Vector3, time: float)      ## глыба полетела, упадёт сюда через столько
	signal landed(at: Vector3, stone: bool)        ## упала; stone: на камень, а не на землю
	signal ended

	var radius := 2.6
	var every := 0.15                 ## секунд между глыбами
	var left := 3.0                   ## сколько ещё сыпаться после первой глыбы
	var _wait := 0.0
	var _count := 0
	var _luck := randf()
	var _falling: Array[Dictionary] = []
	var _wind := Vector3.ZERO
	var _counted := false
	var _stones := 0

	func _ready() -> void: _wait = Balance.HAIL_DELAY - Balance.HAIL_SHADOW

	func _physics_process(dt: float) -> void:
		age += dt
		if _wind != Vector3.ZERO:
			global_position = Combat.clamp_to_arena(global_position + _wind * dt)
			_wind *= exp(-4.0 * dt)
			if _wind.length() < 0.1: _wind = Vector3.ZERO
		if left > 0.001:
			_wait -= dt
			if _wait <= 0.0:
				_wait += every
				left -= every
				_drop()
		for q in _falling.duplicate():
			q.left -= dt
			if q.left <= 0.0: _falling.erase(q); _land(q.at)
		if left <= 0.001 and _falling.is_empty() and is_in_group("fields"): ended.emit(); gone(1.0)

	## Места случайные, но без пустот и куч: каждое следующее далеко от прежнего.
	func _drop() -> void:
		_count += 1
		var a := (_luck + _count * 0.381966) * TAU
		var r := (radius - Balance.HAIL_BITE) * sqrt(fposmod(_luck * 7.0 + _count * 0.618034, 1.0))
		var at := global_position + Vector3(cos(a), 0, sin(a)) * r
		_falling.append({at = at, left = Balance.HAIL_SHADOW})
		dropping.emit(at, Balance.HAIL_SHADOW)

	func _land(at: Vector3) -> void:
		var top := Combat.ray(self, at + Vector3.UP * 7.0, at + Vector3.UP * 0.1)
		if not top.is_empty():
			Combat.hit_stone(top, Balance.HAIL_DAMAGE, Spells.School.ICE, source)
			landed.emit(top.position, true)
			return
		if Place.now.chasm(at): return                      # улетела в пропасть
		landed.emit(at, false)
		_stones += 1
		if _stones % 3 == 0: IceTrace.leave(source, at, Balance.HAIL_TRACE)
		Combat.cool(self, at, at, Balance.HAIL_BITE, Balance.HAIL_COOLS, source)
		for m in Combat.fighters(self):
			var to := flat(m.global_position - at)
			if not m.alive() or to.length() > Balance.HAIL_BITE + m.hit_radius(): continue
			var h := Hit.make(Hit.Kind.ICE, Balance.HAIL_DAMAGE, source, m.chest() + Vector3.UP * 0.5)
			h.chill = Balance.HAIL_CHILL
			if source.against(m) and not _counted: _counted = true; h.skill = skill
			m.take_hit(h)

	func falling() -> bool: return is_in_group("fields") and age >= Balance.HAIL_DELAY
	func cold() -> bool: return falling()
	func covers(a: Vector3, b: Vector3, wide: float) -> bool: return gap(global_position, a, b) < radius + wide
	func warm(k: float, _who: Mage) -> void: left -= k          # огонь растапливает его в воздухе
	## Раскол: всё, что ещё не упало, взрывается в воздухе над кругом.
	func crack(who: Mage) -> void:
		ended.emit()
		gone(1.0)
		set_physics_process(false)
		Shatter.blast(who, global_position, radius, Balance.HAIL_BLAST, Balance.HAIL_CHILL)
	func crack_worth(m: Fighter) -> float: return Shatter.falls(self, global_position, radius, Balance.HAIL_BLAST, m)
	func blow(dir: Vector3, who: Mage) -> void: _wind = dir * Balance.HAIL_DRIFT * 4.0; source = who

	func danger(me: Vector3, vel: Vector3, size: float) -> float:
		var r := radius + size + 0.25
		var soon := flat(me + vel * 0.35 - global_position).length()
		if soon >= r: return 0.0
		var sum := 2.2 * (1.0 - soon / r) + 1.2
		for q in _falling: if flat(me + vel * q.left - q.at).length() < Balance.HAIL_BITE + size + 0.1: sum += 1.5
		return sum
