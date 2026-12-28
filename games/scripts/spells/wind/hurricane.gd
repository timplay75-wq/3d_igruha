extends Spell
## Ураган: держишь, и вокруг раскручивается буря (WindStorm). Сам стоишь в её глазу и ходишь медленно. Отпустил: всех внутри швыряет наружу.
## Сбивает его только сильный удар, тогда буря просто гаснет.

var storm: WindStorm
var let_go := INF                     ## когда отпустил: руки ещё миг летят в стороны

func cost() -> float: return Balance.HURRICANE_COST
func price() -> String: return "%d маны и %d в секунду" % [roundi(Balance.HURRICANE_COST), roundi(Balance.HURRICANE_DRAIN)]
func grows() -> bool: return true
func walk() -> float: return Balance.HURRICANE_MOVE
func charging() -> float: return storm.spin if storm else -1.0
func field() -> Field: return storm
func stands(h: Hit) -> bool: return h.amount < Balance.HURRICANE_BREAK

func begin() -> void:
	let_go = INF
	storm = WindStorm.new()
	storm.place(mage, id, mage.global_position)
	match mage.gale(true):
		1: storm.heat = 1.0
		-1: storm.frost = 1.0
	WindFx.storm(storm)
	mage.spell_cast.emit(id)

func run(dt: float) -> bool:
	if storm:
		mage.mana = maxf(0.0, mage.mana - Balance.HURRICANE_DRAIN * mage.thrift(Spells.School.WIND) * dt)
		if (held() or t < Balance.HURRICANE_LEAST) and mage.mana > 0.0 and mage.control: return false
		let_go = t
		_end(false)
	return t >= let_go + Balance.HURRICANE_RECOVER

func stop(broken: bool) -> void: _end(broken)

func _end(broken: bool) -> void:
	if storm == null: return
	if broken: storm.fade()
	else: storm.release()
	storm = null

func reset() -> void:
	if storm: storm.queue_free()
	storm = null

func warm() -> void:
	for k in 3:
		var s := WindStorm.new()
		s.place(mage, id, mage.global_position)
		s.spin = 1.0; s.over = true
		if k == 1: s.heat = 1.0
		elif k == 2: s.frost = 1.0
		WindFx.storm(s)

# ------------------------------------------------------------ вид
## Руки разведены и ходят кругами, чем туже закручено, тем выше. Отпустил: разлетаются в стороны.
func pose(s: float, _mine: bool) -> Dictionary:
	if storm == null: return {pos = Vector3(s * 0.66, 1.18, 0.16), dir = Vector3(s, 0.1, 0.2), palm = Vector3(0, -0.6, 0.8), curl = 0.0, bend = 0.16, k = 46.0}
	var a := t * 9.0 + (0.0 if s > 0.0 else PI)
	var up := lerpf(1.22, 1.62, storm.spin)
	return {pos = Vector3(s * 0.50 + cos(a) * 0.10, up + sin(a) * 0.08, 0.14 + sin(a) * 0.10), dir = Vector3(s * 0.5, 0.85, 0.15), palm = Vector3(-s * 0.7, 0.3, 0.5), curl = 0.1, twist = sin(t * 4.5) * 0.16, bend = -0.10 * storm.spin, nod = -0.10, k = 20.0}

func hands() -> Array: return [WindFx.hue(mage), 1.4 + 2.2 * (storm.spin if storm else 0.4)]
