class_name IceBeam
extends Spell
## Ледяной луч: держишь, и он бьёт в первого, кто на пути. Урона мало, зато за две секунды подряд замораживает.
## Поворачивается медленно, поэтому от него можно убежать вокруг. По пути гасит огонь, леденит вихрь и крепит лёд.

var _on := false                      ## луч уже бьёт, а не только замах
var _next := 0.0
var _drip := 0                        ## укусы луча: каждый пятый оставляет след
var _far := 0.0                       ## докуда достаёт сейчас, м
var _stone := {}                      ## во что упёрся, если это камень
var _met: Fighter                     ## или в кого
var _counted := false                 ## это попадание уже посчитано: луч за одно нажатие один
var _line: Line
var _ray: IceShotsFx.Beam
var _hum: AudioStreamPlayer3D

func cost() -> float: return Balance.ICE_BEAM_START
func price() -> String: return "%d маны в секунду" % roundi(Balance.ICE_BEAM_COST)
func grows() -> bool: return true
func walk() -> float: return Balance.ICE_BEAM_MOVE
func field() -> Field: return _line
func turn() -> float: return deg_to_rad(Balance.ICE_BEAM_TURN) if _on else 12.0

## Докуда достаёт и как далеко от середины до края: режим и холод вокруг меняют и то и другое.
func reach() -> float: return Balance.ICE_BEAM_RANGE * mage.size(Spells.School.ICE)
func wide() -> float: return Balance.ICE_BEAM_WIDE * thick()
func thick() -> float: return mage.size(Spells.School.ICE) * (Balance.ICE_BEAM_DEEP if mage.deep() else 1.0)

## Совсем без маны луч только мигнул бы: ждём, пока накопится хотя бы на полсекунды.
func ready() -> bool:
	if mage.mana >= Balance.ICE_BEAM_START * 3.0: return true
	mage._lack(Spells.number(id) as Mage.Skill)
	return false

func run(dt: float) -> bool:
	if t < Balance.ICE_BEAM_WINDUP: return false
	if not _on: _start()
	mage.mana = maxf(0.0, mage.mana - Balance.ICE_BEAM_COST * mage.thrift(Spells.School.ICE) * dt)
	_aim()
	_next -= dt
	if _next <= 0.0: _next += Balance.ICE_BEAM_TICK; _bite()
	return mage.mana <= 0.0 or not mage.control or not held() and t > Balance.ICE_BEAM_WINDUP + 0.2

func _start() -> void:
	_on = true
	_next = 0.0
	_counted = false
	_line = Line.new()
	_line.place(mage, id, Vector3.ZERO)
	_ray = IceShotsFx.Beam.start(mage)
	if _hum == null and mage.visual(): _hum = Sfx.loop("ice_beam_loop", mage.visual())
	if _hum: _hum.create_tween().tween_property(_hum, "volume_linear", 1.0, 0.15)
	Sfx.play("ice_beam", mage.muzzle())
	mage.spell_cast.emit(id)

## Где луч кончается: камень, стена или первый живой на пути.
func _aim() -> void:
	var from := mage.chest()
	var dir := mage.facing()
	var far := reach()
	_stone = Combat.ray(mage, from, from + dir * far)
	_far = far if _stone.is_empty() else from.distance_to(_stone.position)
	_met = null
	for m in Combat.fighters(mage):
		if m == mage or not m.alive(): continue
		var to := Field.flat(m.global_position - from)
		var along := to.dot(dir)
		var off := (to - dir * along).length()
		var r := m.hit_radius() + wide()
		if along <= 0.0 or off >= r: continue
		var d := along - sqrt(r * r - off * off)
		if d < _far: _far = maxf(d, 0.3); _met = m
	if _met: _stone = {}
	var stop := Combat.jets_meet(mage, _far)
	if stop < _far: _far = stop; _met = null; _stone = {}
	_line.half = wide()
	_line.a = from
	_line.b = from + dir * _far
	if _ray: _ray.wide = thick(); _ray.reach(_far, _met, _stone.get("normal", Vector3.ZERO))

func _bite() -> void:
	for q in Combat.fields(mage): if q is RingWave and q.source != mage and (q as RingWave).running() and Field.flat(q.global_position - mage.global_position).length() > 1.0: (q as RingWave).pierce(mage.global_position, wide() + 0.55)
	Combat.cool(mage, _line.a, _line.b + mage.facing() * 0.4, wide(), Balance.ICE_BEAM_COOLS * Balance.ICE_BEAM_TICK, mage)
	_drip += 1
	if _drip % 5 == 0: IceTrace.leave(mage, _line.b, Balance.BEAM_TRACE, true)      # под тем местом, куда он упёрся
	if _met == null: return
	var h := hit(Hit.Kind.ICE, Balance.ICE_BEAM_DPS * Balance.ICE_BEAM_TICK, _met, mage.global_position)
	h.breaks_cast = false
	h.chill = Balance.ICE_BEAM_CHILL * Balance.ICE_BEAM_TICK
	h.push = mage.facing() * 0.2
	if _counted: h.skill = ""
	elif mage.against(_met): _counted = true
	_met.take_hit(h)

func stop(_broken: bool) -> void:
	if not _on: return
	_on = false
	_line.gone(0.0)
	_line = null
	_met = null
	if _ray: _ray.end(); _ray = null
	if _hum: _hum.create_tween().tween_property(_hum, "volume_linear", 0.0, 0.18)
	mage.rest(0.12)

func warm() -> void:
	var b := IceShotsFx.Beam.start(mage)
	if b == null: return
	b.reach(4.0, null, Vector3.BACK)
	for i in 12: await mage.get_tree().process_frame
	b.queue_free()

## Пока луч бьёт, он лежит в мире как ледяное: разрез сквозь него леденеет, а враги видят, где не стоять.
class Line extends Field:
	var a := Vector3.ZERO
	var b := Vector3.ZERO
	var half := Balance.ICE_BEAM_WIDE
	func cold() -> bool: return true
	func covers(from: Vector3, to: Vector3, wide: float) -> bool:
		var q := Geometry2D.get_closest_points_between_segments(Vector2(a.x, a.z), Vector2(b.x, b.z), Vector2(from.x, from.z), Vector2(to.x, to.z))
		return q[0].distance_to(q[1]) < wide + half
	func danger(me: Vector3, vel: Vector3, size: float) -> float:
		if flat(me - a).length() < 0.7: return 0.0                   # сам хозяин
		var off := gap(me + vel * 0.3, a, b + flat(b - a).normalized() * 1.2)
		var r := size + half + 0.5
		return 2.6 * (1.0 - off / r) + 0.5 if off < r else 0.0
	func way_out(me: Vector3) -> Vector3:
		var dir := flat(b - a).normalized()
		var side := dir.cross(Vector3.UP)
		return side * (1.0 if flat(me - a).dot(side) >= 0.0 else -1.0)

# ---------- вид
func hands() -> Array: return [IceFx.of(mage), 1.2 if _on else 0.4 + 1.6 * t / Balance.ICE_BEAM_WINDUP]
## Собирает холод у бедра, потом обе ладони вперёд, одна над другой: луч бьёт между ними.
func pose(s: float, _mine: bool) -> Dictionary:
	if not _on:
		return {pos = Vector3(-0.20 + s * 0.05, 1.02 + s * 0.12, 0.16), dir = Vector3(-0.3, s * 0.3, 0.9), palm = Vector3(0.1, -s, 0.3), twist = -0.45, bend = 0.06, curl = 0.3, k = 26.0}
	var shake := Vector3(sin(t * 61.0 + s), sin(t * 53.0), 0.0) * 0.008
	return {pos = Vector3(s * 0.035, 1.17 + s * 0.13, 0.50) + shake, dir = Vector3(-s * 0.15, s * 0.75, 0.6), palm = Vector3(0, -s * 0.15, 1), pole = Vector3(s, -0.6, -0.2), twist = 0.0, bend = 0.10, curl = 0.05, k = 40.0}
