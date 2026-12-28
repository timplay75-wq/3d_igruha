class_name IceTrace
extends Field
## След от ледяного снаряда: пятно инея с кристалликами. Сам пропадает, а раскол его взрывает.
## Мелкий след ни на что не влияет, крупный ещё и держит за ноги, как слабая наледь. Два рядом срастаются в один побольше.

signal grew                            ## сросся с новым
signal melted(k: float)
signal ended(burst: bool)              ## взорван или растаял сам

var radius := 0.4
var life := 1.0                        ## сколько ещё пролежит
var slows := false                     ## за ноги держит
var kept := false                      ## лежит у стены: в счёт следов не идёт и с другими не срастается
var over := false

## Оставить след на земле под точкой at. Над пропастью и в лаве следа не будет: null.
static func leave(who: Mage, at: Vector3, size: float, holds := false, stays := Balance.TRACE_LIFE) -> IceTrace:
	if who == null or not Balance.ICE_TRACES or size <= 0.0: return null
	at = flat(at)
	if Place.now and (Place.now.chasm(at) or Place.now.heat(at) < 0.2 or Place.now.over(at, 0.0) > 0.0): return null
	size *= who.size(Spells.School.ICE)
	var mine: Array[IceTrace] = []
	for q in Combat.fields(who): if q is IceTrace and q.source == who and not (q as IceTrace).kept: mine.append(q as IceTrace)
	for q in mine:
		if q.global_position.distance_to(at) > (q.radius + size) * 0.6: continue
		q.radius = maxf(q.radius, minf(Balance.TRACE_MOST, sqrt(q.radius * q.radius + size * size * 0.5)))
		q.life = maxf(q.life, stays)
		q.slows = q.slows or holds
		q.grew.emit()
		return q
	if mine.size() >= Balance.TRACES: mine[0].end(false)
	return _lay(who, at, size, holds, stays)

## Слабая наледь вокруг стены: живёт, пока живёт стена.
static func skirt(w: IceWall) -> void:
	var n := maxi(2, roundi(w.half * 2.0 / 1.2))
	for i in n:
		var q := _lay(w.source, flat(w.global_position + w.along * w.half * (2.0 * (i + 0.5) / n - 1.0)), Balance.WALL_SKIRT, true, w.life)
		q.kept = true
		w.ended.connect(func(_how: IceWall.End, _from: Vector3) -> void: if is_instance_valid(q): q.life = minf(q.life, 1.5))

static func _lay(who: Mage, at: Vector3, size: float, holds: bool, stays: float) -> IceTrace:
	var q := IceTrace.new()
	q.radius = size
	q.slows = holds
	q.life = stays
	q.place(who, "shatter", at)
	IceTraceFx.lay(q)
	return q

func _physics_process(dt: float) -> void:
	if over: return
	age += dt
	life -= dt
	if life <= 0.0: end(false); return
	if not slows: return
	for m in Combat.fighters(self):
		if m.alive() and m.control and flat(m.global_position - global_position).length() < radius + 0.1: FrostStrip.grip(m, source, Balance.TRACE_HOLDS, dt)

func end(burst: bool) -> void:
	if over: return
	over = true
	ended.emit(burst)
	gone(1.2)

# ------------------------------------------------------------ что с ним делают
func cold() -> bool: return slows and not over
func breaks() -> bool: return not over
func covers(a: Vector3, b: Vector3, wide: float) -> bool: return not over and gap(global_position, a, b) < radius + wide
func warm(k: float, _who: Mage) -> void:
	if over: return
	life -= k * Balance.TRACE_MELTS
	melted.emit(k)
	if life <= 0.0: end(false)

func crack(who: Mage) -> void:
	if over: return
	end(true)
	Shatter.blast(who, global_position, far(who), Balance.TRACE_BLAST.x + Balance.TRACE_BLAST.y * radius, Balance.TRACE_CHILL)
func far(who: Mage) -> float: return (radius + Balance.TRACE_REACH) * (Balance.SHATTER_DEEP if who.deep() else 1.0)
func crack_worth(m: Fighter) -> float: return Shatter.falls(self, global_position, far(source), Balance.TRACE_BLAST.x + Balance.TRACE_BLAST.y * radius, m)

func danger(me: Vector3, vel: Vector3, size: float) -> float:
	return 0.6 if slows and not over and flat(me + vel * 0.3 - global_position).length() < radius + size * 0.5 else 0.0
