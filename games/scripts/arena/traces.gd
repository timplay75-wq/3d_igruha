class_name Traces
extends Node3D
## Следы боя: копоть от огня на стенах, колоннах и полу, разрезы от ветра. Сами стены всегда целы, а следы остаются, пока не выйдешь в меню.

const SOOT := preload("res://assets/textures/soot.png")
const SOOT_GLOW := preload("res://assets/textures/soot_glow.png")
const CUT := preload("res://assets/textures/cut.png")
const CUT_GLOW := preload("res://assets/textures/cut_glow.png")
const CUT_N := preload("res://assets/textures/cut_n.png")
const MOST := 70                      ## следов на карте, старые бледнеют
const RAYS := 14                      ## столько лучей ищут стены вокруг взрыва
const COOLS := 2.6                    ## столько тлеют угли

var things: Things                    ## вещи копотью не считаем: их может и не стать
var _all: Array[Decal] = []
var _smear := {}                      ## маг -> пятно, которое сейчас жжёт его струя

func follow(e: Echo, t: Things) -> void:
	things = t
	if DisplayServer.get_name() == "headless": return
	e.struck.connect(_on_struck)
	e.flamed.connect(_on_flame)
	e.whirled.connect(_on_whirl)

func wipe() -> void:
	for d in _all: if is_instance_valid(d): d.queue_free()
	_all.clear()
	_smear.clear()

func count() -> int: return _all.size()

# ------------------------------------------------------------ откуда следы
func _ray(from: Vector3, to: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to, Combat.LAYER_WORLD, things.bodies() if things else [] as Array[RID])
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	return r if not r.is_empty() and absf((r.normal as Vector3).y) < 0.5 else {}

func _on_struck(b: Echo.Blow) -> void:
	if b.cuts and not b.fire: _slash(b); return
	if b.cuts: _slash(b)
	if not b.fire or b.radius < 0.8: return
	# по пятну на каждую стену, до которой дотянулся огонь
	var got: Array[Dictionary] = []
	for i in RAYS:
		var r := _ray(b.at, b.at + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / RAYS) * b.radius * 0.92)
		if r.is_empty(): continue
		r.far = b.at.distance_to(r.position)
		var twin := got.filter(func(q: Dictionary) -> bool: return (q.normal as Vector3).dot(r.normal) > 0.8 and absf(((q.position as Vector3) - r.position).dot(r.normal)) < 0.5)
		if twin.is_empty(): got.append(r)
		elif r.far < twin[0].far: got[got.find(twin[0])] = r
	for r in got:
		var wide := 2.0 * sqrt(maxf(0.1, b.radius * b.radius - r.far * r.far)) * 0.62
		soot(r.position, r.normal, clampf(wide, 0.9, 3.4), 1.0 - 0.6 * r.far / b.radius)
	ground(b.at, b.radius * 0.95)

func _slash(b: Echo.Blow) -> void:
	if b.normal == Vector3.ZERO: return
	var r := _ray(b.at + b.normal * 0.4, b.at - b.normal * 0.8)
	if r.is_empty(): return
	cut(r.position, r.normal, clampf(b.wide * 1.9, 0.9, 2.8), Fx.FIRE if b.fire else Fx.wind_of(b.who as Mage))

## Струя жжёт одно место: пятно растёт и темнеет. Перевёл струю дальше: рядом начинается новое.
func _on_flame(m: Mage) -> void:
	var r := _ray(m.chest(), m.chest() + m.facing() * Balance.FLAME_RANGE)
	if r.is_empty() or m.chest().distance_to(r.position) > m.flame_reach + 0.2: return
	var d: Decal = _smear.get(m)
	if d == null or not is_instance_valid(d) or Place.flat(d.position).distance_to(Place.flat(r.position)) > 0.75:
		d = soot(r.position, r.normal, 1.3, 0.35)
		_smear[m] = d
	d.albedo_mix = minf(1.0, d.albedo_mix + 0.07)
	d.size = Vector3(minf(2.6, d.size.x + 0.05), d.size.y, minf(3.0, d.size.z + 0.07))
	d.emission_energy = 2.4
	_cool(d)

## Вихрь на ходу царапает стены, огненный коптит.
func _on_whirl(v: Vortex) -> void:
	if randf() > 0.4: return
	var from := v.global_position + Vector3.UP * randf_range(0.5, 2.1)
	var r := _ray(from, from + Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * (v.radius() + 0.35))
	if r.is_empty(): return
	if v.heat > 0.3: soot(r.position, r.normal, randf_range(0.8, 1.4), 0.5)
	else: cut(r.position, r.normal, randf_range(0.6, 1.2), Fx.wind_of(v.source))

# ------------------------------------------------------------ сами следы
## Ось y следа смотрит из стены, «вниз» у картинки вниз по стене.
func _decal(at: Vector3, n: Vector3, size: Vector3, tilt: float) -> Decal:
	var d := Decal.new()
	var x := Vector3.UP.cross(n).normalized() if absf(n.y) < 0.9 else Vector3.RIGHT
	d.basis = Basis(x, n, x.cross(n)).rotated(n, tilt)
	d.position = at
	d.size = size
	d.upper_fade = 0.02
	d.lower_fade = 0.02
	d.cull_mask = 1
	d.distance_fade_enabled = true
	d.distance_fade_begin = 30.0
	d.distance_fade_length = 6.0
	add_child(d)
	d.reset_physics_interpolation()
	_all.append(d)
	if _all.size() > MOST: _fade(_all.pop_front())
	return d

func _fade(d: Decal) -> void:
	if not is_instance_valid(d): return
	var tw := d.create_tween()
	tw.tween_property(d, "albedo_mix", 0.0, 1.5)
	tw.tween_callback(d.queue_free)

## Свечение гаснет. Новое тепло начинает отсчёт заново.
func _cool(d: Decal, time := COOLS) -> void:
	if d.has_meta("cool"): (d.get_meta("cool") as Tween).kill()
	var tw := d.create_tween()
	tw.tween_property(d, "emission_energy", 0.0, time).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	d.set_meta("cool", tw)

func soot(at: Vector3, n: Vector3, wide: float, dark: float) -> Decal:
	var d := _decal(at + Vector3.UP * wide * 0.12, n, Vector3(wide * randf_range(0.9, 1.1) * (1.0 if randf() < 0.5 else -1.0), 1.1, wide * 1.15), randf_range(-0.25, 0.25))
	d.size = d.size.abs()
	d.texture_albedo = SOOT
	d.texture_emission = SOOT_GLOW
	d.albedo_mix = clampf(dark, 0.25, 1.0)
	d.normal_fade = 0.25
	d.emission_energy = 5.0 * dark
	_cool(d)
	return d

func cut(at: Vector3, n: Vector3, long: float, c: Color) -> Decal:
	var d := _decal(at, n, Vector3(long, 0.9, long * 0.30), randf_range(-0.32, 0.32))
	d.texture_albedo = CUT
	d.texture_normal = CUT_N
	d.texture_emission = CUT_GLOW
	d.normal_fade = 0.2
	d.modulate = c.lerp(Color.WHITE, 0.4)
	d.emission_energy = 5.0
	_cool(d, 0.8)
	d.create_tween().tween_property(d, "modulate", Color.WHITE, 0.8)
	return d

## На полу пятно остаётся бледнее свежего, поэтому поверх обычной копоти взрыва.
func ground(at: Vector3, radius: float) -> void:
	var d := _decal(Place.flat(at), Vector3.UP, Vector3(radius * 2.0, 0.8, radius * 2.0), randf() * TAU)
	d.texture_albedo = Fx.SCORCH
	d.texture_emission = SOOT_GLOW
	d.albedo_mix = 0.62
	d.emission_energy = 2.2
	_cool(d)
