class_name IceBreath
extends Spell
## Ледяное дыхание: держишь, и изо рта бьёт широкая струя морозного тумана. Огнемёт наоборот: короче, шире, ранит мало, зато студит всех разом.
## Поворачивается медленно. По пути гасит огонь, леденит вихрь и ветер, крепит ледяную стену.

var cone: Cone                        ## сама струя, пока он дышит
var _next := 0.0
var _counted := false                 ## это попадание уже посчитано: за одно нажатие одно
var _look: BreathFx.Breath
var _hum: AudioStreamPlayer3D

func cost() -> float: return Balance.BREATH_START
func price() -> String: return "%d маны в секунду" % roundi(Balance.BREATH_COST)
func grows() -> bool: return true
func walk() -> float: return Balance.BREATH_MOVE
func field() -> Field: return cone
func turn() -> float: return deg_to_rad(Balance.BREATH_TURN) if cone else 12.0

## Докуда достаёт в чистом поле и на сколько градусов расходится в каждую сторону.
func reach() -> float: return Balance.BREATH_RANGE * mage.size(Spells.School.ICE) * (Balance.BREATH_DEEP.x if mage.deep() else 1.0)
func angle() -> float: return Balance.BREATH_ANGLE + (Balance.BREATH_DEEP.y if mage.deep() else 0.0)

## Совсем без маны вышел бы один вздох: ждём, пока накопится хотя бы на полсекунды.
func zone() -> Dictionary: return {far = reach(), angle = angle(), left = maxf(0.0, Balance.BREATH_WINDUP - t), cost = 20.0} if cone == null else {}
func ready() -> bool:
	if mage.mana >= Balance.BREATH_START * 3.0: return true
	mage._lack(Spells.number(id) as Mage.Skill)
	return false

func begin() -> void:
	_look = BreathFx.Breath.start(mage)
	Sfx.play("ice_breath_in", mage.muzzle(), -4.0)

func run(dt: float) -> bool:
	if t < Balance.BREATH_WINDUP: return false
	if cone == null: _start()
	mage.mana = maxf(0.0, mage.mana - Balance.BREATH_COST * mage.thrift(Spells.School.ICE) * dt)
	cone.aim(mage, Combat.jets_meet(mage, reach()), angle())
	if _look: _look.reach(cone)
	_next -= dt
	if _next <= 0.0: _next += Balance.BREATH_TICK; _bite()
	return mage.mana <= 0.0 or not mage.control or not held() and t > Balance.BREATH_WINDUP + 0.25

func _start() -> void:
	_next = 0.0
	_counted = false
	cone = Cone.new()
	cone.place(mage, id, Vector3.ZERO)
	if _hum == null and mage.visual(): _hum = Sfx.loop("ice_breath_loop", mage.visual())
	if _hum: _hum.create_tween().tween_property(_hum, "volume_linear", 1.0, 0.12)
	Sfx.play("ice_breath", mage.muzzle())
	mage.spell_cast.emit(id)

func _bite() -> void:
	Combat.cool(mage, cone.a + mage.facing() * 0.9, cone.b + mage.facing() * 0.2, 0.8, Balance.BREATH_COOLS * Balance.BREATH_TICK, mage)
	for m in Combat.fighters(mage):
		if m == mage or not m.alive() or not mage._in_cone(m.global_position, m.hit_radius(), cone.far, angle()): continue
		var h := hit(Hit.Kind.ICE, Balance.BREATH_DPS * Balance.BREATH_TICK, m, mage.global_position)
		h.breaks_cast = false
		h.chill = Balance.BREATH_CHILL * Balance.BREATH_TICK
		h.push = Field.flat(m.global_position - mage.global_position).normalized() * 0.25
		if _counted: h.skill = ""
		elif mage.against(m): _counted = true
		m.take_hit(h)

func stop(_broken: bool) -> void:
	if _look: _look.end(); _look = null
	if cone == null: return
	cone.gone(0.0)
	cone = null
	if _hum: _hum.create_tween().tween_property(_hum, "volume_linear", 0.0, 0.22)
	mage.rest(0.12)

func warm() -> void:
	var b := BreathFx.Breath.start(mage)
	if b == null: return
	var c := Cone.new()
	c.place(mage, id, Vector3.ZERO)
	c.aim(mage, reach(), angle())
	b.reach(c)
	c.gone(0.0)
	for i in 12: await mage.get_tree().process_frame
	if is_instance_valid(b): b.end()

## Пока он дышит, струя лежит в мире как ледяное: разрез сквозь неё леденеет, вихрь стынет, а враги видят, где не стоять.
class Cone extends Field:
	const RAYS := 7                   ## камень обрезает струю по частям: за колонной тихо, а по бокам от неё метёт
	var a := Vector3.ZERO             ## откуда бьёт
	var b := Vector3.ZERO             ## и конец её середины
	var dir := Vector3.FORWARD
	var far := 1.0                    ## докуда в чистом поле
	var deg := 26.0
	var rays := PackedFloat32Array()  ## докуда на самом деле, слева направо
	var _edge := PackedVector2Array()

	func aim(m: Mage, reach: float, angle: float) -> void:
		a = m.chest()
		dir = m.facing()
		far = reach
		deg = angle
		rays.resize(RAYS)
		_edge = PackedVector2Array([_on_floor(a)])
		for i in RAYS:
			var way := dir.rotated(Vector3.UP, deg_to_rad(lerpf(deg, -deg, i / (RAYS - 1.0))))
			rays[i] = Combat.free_distance(m, a, way, far)
			_edge.append(_on_floor(a + way * rays[i]))
		b = a + dir * rays[RAYS / 2]

	func _on_floor(p: Vector3) -> Vector2: return Vector2(p.x, p.z)
	func cold() -> bool: return true
	func covers(from: Vector3, to: Vector3, wide: float) -> bool:
		var p := _on_floor(from)
		var q := _on_floor(to)
		if _edge.is_empty(): return false
		if Geometry2D.is_point_in_polygon(p, _edge) or Geometry2D.is_point_in_polygon(q, _edge): return true
		for i in _edge.size():
			var near := Geometry2D.get_closest_points_between_segments(p, q, _edge[i], _edge[(i + 1) % _edge.size()])
			if near[0].distance_to(near[1]) < wide: return true
		return false

	func danger(me: Vector3, vel: Vector3, size: float) -> float:
		if flat(me - a).length() < 0.7: return 0.0                   # сам хозяин
		var to := flat(me + vel * 0.3 - a)
		var along := to.dot(dir)
		if along <= 0.0 or to.length() > far + size + 0.5: return 0.0
		var r := along * tan(deg_to_rad(deg)) + size + 0.4
		var off := (to - dir * along).length()
		return 2.6 * (1.0 - off / r) + 0.6 if off < r else 0.0
	func way_out(me: Vector3) -> Vector3:
		var side := dir.cross(Vector3.UP)
		var s := 1.0 if flat(me - a).dot(side) >= 0.0 else -1.0
		return (side * s + dir * (0.6 if flat(me - a).length() > far * 0.6 else 0.0)).normalized()

# ---------- вид
func hands() -> Array: return [IceFx.of(mage), 0.5]
## Набирает воздуха, откинувшись и разводя руки, потом подаётся вперёд всем телом: бьёт изо рта, руки отлетают назад.
func pose(s: float, _mine: bool) -> Dictionary:
	if cone == null:
		var f := smoothstep(0.0, 1.0, t / Balance.BREATH_WINDUP)
		return {pos = Vector3(s * lerpf(0.26, 0.46, f), lerpf(1.10, 1.30, f), lerpf(0.28, 0.02, f)), dir = Vector3(s * 0.5, 0.6, 0.4), palm = Vector3(-s * 0.2, -0.2, 1), pole = Vector3(s, -0.7, -0.6), bend = -0.24 * f, nod = -0.22 * f, curl = 0.25, k = 24.0}
	var shake := Vector3(sin(t * 43.0 + s), sin(t * 37.0), sin(t * 51.0)) * 0.008
	return {pos = Vector3(s * 0.50, 0.98, -0.26) + shake, dir = Vector3(s * 0.55, -0.35, -0.75), palm = Vector3(-s * 0.2, -0.5, 0.8), pole = Vector3(s, 0.1, -0.8), bend = 0.40, nod = -0.34, sink = 0.05, curl = 0.15, k = 26.0}
