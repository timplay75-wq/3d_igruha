class_name Things
extends Node3D
## Вещи, которые можно сломать: столы, ящики, бочки, скамьи, полки. Красные бочки взрываются от огня и швыряют всех вокруг.
## Разлетаются те же доски, из которых вещь собрана: сетка режется на куски один раз при загрузке.
## Подходит любой карте: вещи узнаются по имени сетки до первого «_» (Crate_3, Boom_1).

signal broke(t: Thing)
signal lit(t: Thing)                  ## загорелся фитиль красной бочки
signal boomed(at: Vector3, radius: float)

## Насколько высоко вещь мешает пройти. Выше груди (1.15) ловит и выстрелы, ниже пропускает их над собой. Ноль: сквозь неё ходят.
const HEIGHTS := {"Crate": 1.3, "Barrel": 1.3, "Boom": 1.3, "Shelf": 2.0, "Rack": 1.6, "Dummy": 1.6, "Table": 0.8, "Bench": 0.45, "Sack": 0.5, "Chair": 0.0}
## Сколько урона держит. Кого здесь нет, того не сломать. Красная бочка от огня взрывается сразу.
const TOUGH := {"Crate": 20.0, "Barrel": 20.0, "Boom": 26.0, "Table": 34.0, "Bench": 14.0, "Shelf": 34.0, "Rack": 26.0, "Chair": 8.0}
const BITS := {"Crate": 13, "Barrel": 13, "Boom": 12, "Table": 14, "Bench": 4, "Shelf": 22, "Rack": 9, "Chair": 4}

const BLAST := 3.4                    ## на сколько метров достаёт взрыв бочки
const DAMAGE := 36.0                  ## в середине, к краю меньше
const EDGE := 0.35
const PUSH := 20.0                    ## и далеко швыряет
const STUN := 0.55
const FUSE := 0.55                    ## столько горит фитиль, если бочку зацепило пламенем
const QUICK := 0.13                   ## и столько, если её накрыло взрывом
const CATCHES := 0.8                  ## горящий человек ближе этого поджигает бочку
const MOST := 120                     ## обломков на полу, старые пропадают
const FLOOR := 1 << 5                 ## свой пол для обломков: по нему никто не ходит

class Thing:
	var id := ""
	var kind := ""
	var mesh: MeshInstance3D
	var body: StaticBody3D            ## пусто: сквозь вещь ходят
	var shape: CollisionShape3D
	var at := Vector3.ZERO            ## середина на полу
	var half := Vector2.ZERO          ## половины сторон
	var mid := Vector3.ZERO           ## середина в её собственных осях
	var hp := 0.0
	var fuse := -1.0
	var by: Fighter                   ## кто поджёг
	var gone := false
	var met := 0                      ## какой разрез её уже задел
	var spark: Node3D
	func size() -> float: return (half.x + half.y) * 0.5
	## Сколько метров от точки до края вещи, высота не в счёт.
	func far(p: Vector3) -> float:
		var q := mesh.global_transform.affine_inverse() * p - mid
		return Vector2(maxf(0.0, absf(q.x) - half.x), maxf(0.0, absf(q.z) - half.y)).length()

var place: Place
var echo: Echo
var all: Array[Thing] = []
var _shards := {}                     ## сетка -> куски
var _bits: Array[RigidBody3D] = []
var _tick := 0.0

## Находит на карте вещи и делает их твёрдыми.
func adopt(p: Place, e: Echo) -> void:
	place = p
	echo = e
	for n in p.find_children("*", "MeshInstance3D", true, false):
		var m := n as MeshInstance3D
		var kind := str(m.name).get_slice("_", 0)
		if HEIGHTS.has(kind) and str(m.name).contains("_") and str(m.name) != "Chair_mage": _add(m, kind)
	e.struck.connect(_on_struck)
	e.flamed.connect(_on_flame)
	e.whirled.connect(_on_whirl)
	var b := StaticBody3D.new()
	b.collision_layer = FLOOR
	b.collision_mask = 0
	var c := CollisionShape3D.new()
	c.shape = WorldBoundaryShape3D.new()
	b.add_child(c)
	add_child(b)
	if DisplayServer.get_name() == "headless": return
	for t in all: if TOUGH.has(t.kind) and not _shards.has(t.mesh.mesh): _shards[t.mesh.mesh] = shards(t.mesh.mesh, BITS[t.kind])

func _add(m: MeshInstance3D, kind: String) -> void:
	var t := Thing.new()
	var box := m.mesh.get_aabb()
	t.id = str(m.name); t.kind = kind; t.mesh = m
	t.mid = Vector3(box.get_center().x, 0, box.get_center().z)
	t.half = Vector2(box.size.x, box.size.z) * 0.5
	if kind == "Dummy": t.half = Vector2(0.3, 0.3)
	t.at = Place.flat(m.global_transform * t.mid)
	t.hp = TOUGH.get(kind, INF)
	all.append(t)
	var tall: float = HEIGHTS[kind]
	if tall <= 0.0: return
	var s := BoxShape3D.new()
	s.size = Vector3(t.half.x * 2.0, tall, t.half.y * 2.0)
	t.shape = CollisionShape3D.new()
	t.shape.shape = s
	t.shape.position = t.mid + Vector3.UP * tall * 0.5
	t.body = StaticBody3D.new()
	t.body.collision_layer = Combat.LAYER_WORLD
	t.body.collision_mask = 0
	t.body.add_child(t.shape)
	m.add_child(t.body)

## Новый бой: всё снова целое, обломков нет.
func mend() -> void:
	for b in _bits: if is_instance_valid(b): b.queue_free()
	_bits.clear()
	for t in all:
		t.hp = TOUGH.get(t.kind, INF)
		t.fuse = -1.0
		t.met = 0
		if t.spark: t.spark.queue_free(); t.spark = null
		if not t.gone: continue
		t.gone = false
		t.mesh.show()
		if t.body: t.body.collision_layer = Combat.LAYER_WORLD

## Все, кого не считать стеной: вещь за вещью взрыв тоже достаёт.
func bodies() -> Array[RID]:
	var out: Array[RID] = []
	for t in all: if t.body: out.append(t.body.get_rid())
	return out

func _walled(from: Vector3, to: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, to, Combat.LAYER_WORLD, bodies())
	return not get_world_3d().direct_space_state.intersect_ray(q).is_empty()

# ------------------------------------------------------------ что её задело
func _on_struck(b: Echo.Blow) -> void:
	for t in all:
		if t.gone or not TOUGH.has(t.kind) or b.id != 0 and b.id == t.met: continue
		var d := t.far(b.at)
		if d > b.radius or b.radius > 0.5 and _walled(b.at, t.at + Vector3.UP * 0.7): continue
		hurt(t, b.force * (lerpf(1.0, 0.45, d / b.radius) if b.radius > 1.0 else 1.0), b.fire, b.who, b.at)

func _on_flame(m: Mage) -> void:
	for t in all:
		if t.gone or not TOUGH.has(t.kind): continue
		var to := t.at - Place.flat(m.global_position)
		var d := to.length()
		if t.far(m.global_position) > minf(Balance.FLAME_RANGE, m.flame_reach + 0.35) + 0.1: continue
		if d > t.size() and rad_to_deg(m.facing().angle_to(to)) > Balance.FLAME_ANGLE + rad_to_deg(asin(minf(1.0, t.size() / d))): continue
		if _walled(m.chest(), t.at + Vector3.UP * 0.9): continue
		hurt(t, Balance.FLAME_DPS * Echo.TICK * 1.3, true, m, m.global_position)

func _on_whirl(v: Vortex) -> void:
	for t in all: if not t.gone and TOUGH.has(t.kind) and t.far(v.global_position) < v.radius() * 0.9: hurt(t, v.damage() * Echo.TICK * 3.0, v.heat > 0.3, v.source, v.global_position)

func hurt(t: Thing, amount: float, fire: bool, who: Fighter, from: Vector3) -> void:
	if t.gone: return
	if t.kind == "Boom" and fire: light(t, QUICK if amount > 6.0 else FUSE, who); return
	t.hp -= amount
	if t.hp <= 0.0: _smash(t, from, amount, fire)
	elif amount > 4.0: _shudder(t, from)

func _physics_process(dt: float) -> void:
	# разрез летит дальше, даже если задел ящик краем
	for q in get_tree().get_nodes_in_group("projectiles"):
		var p := q as Projectile
		if not p.cuts(): continue
		var id := p.get_instance_id()
		for t in all: if not t.gone and TOUGH.has(t.kind) and t.met != id and t.far(p.global_position) < p.radius * 0.8: t.met = id; hurt(t, Balance.BLADE_DAMAGE * p.power, p.lit, p.source, p.global_position)
	for t in all:
		if t.fuse < 0.0: continue
		t.fuse -= dt
		if t.fuse <= 0.0: _explode(t)
	_tick -= dt
	if _tick > 0.0: return
	_tick = 0.2
	_settle()
	# горящий пробежал мимо бочки
	for f in Combat.fighters(self):
		if f.burn_left <= 0.0 or not f.alive(): continue
		for t in all: if t.kind == "Boom" and not t.gone and t.fuse < 0.0 and t.far(f.global_position) < CATCHES: light(t, FUSE, f._burn_src if f._burn_src else f)

# ------------------------------------------------------------ красная бочка
func light(t: Thing, time: float, who: Fighter) -> void:
	if t.gone: return
	if t.fuse >= 0.0: t.fuse = minf(t.fuse, time); return
	t.fuse = time
	t.by = who
	lit.emit(t)
	if time > QUICK: _show_fuse(t)

func _explode(t: Thing) -> void:
	_vanish(t)
	var at := t.at + Vector3.UP * 0.75
	Combat.explode(self, at, BLAST, DAMAGE, Hit.Kind.BARREL, t.by, null, PUSH, STUN, 1.0, EDGE)
	boomed.emit(at, BLAST)
	place.sounded.emit(at, 14.0)
	echo.struck.emit(Echo.blow(at, BLAST, 60.0, true, t.by))
	broke.emit(t)
	if DisplayServer.get_name() == "headless": return
	Fx.explosion(at, BLAST, 1.0)
	Fx.fire_burst(at, 1.2, 14, 9.0, 0.7, 5.0)
	Sfx.play("boom_big", at, 2.0, 0.86)
	Sfx.play("crash", at, 1.0, 0.9)
	_fly(t, at - Vector3.UP * 0.6, 9.5, true)

func _smash(t: Thing, from: Vector3, force: float, fire: bool) -> void:
	_vanish(t)
	place.sounded.emit(t.at, 6.0)
	broke.emit(t)
	if DisplayServer.get_name() == "headless": return
	Sfx.play("crash", t.at + Vector3.UP * 0.6, -1.0, {"Bench": 1.25, "Chair": 1.35, "Table": 0.85, "Shelf": 0.8}.get(t.kind, 1.0))
	Fx.dust(t.at + Vector3.UP * 0.4, Vector3.UP, 9, 2.4, 1.1, 0.7)
	_fly(t, from, clampf(2.2 + force * 0.09, 2.5, 7.5), fire)

func _vanish(t: Thing) -> void:
	t.gone = true
	t.fuse = -1.0
	if t.spark: t.spark.queue_free(); t.spark = null
	t.mesh.hide()
	if t.body == null: return
	t.body.collision_layer = 0
	place.opened(t.shape)

# ------------------------------------------------------------ вид
## Вздрогнула, но цела.
func _shudder(t: Thing, from: Vector3) -> void:
	if DisplayServer.get_name() == "headless": return
	var away := (t.at - Place.flat(from)).normalized()
	Fx.dust(t.at + Vector3.UP * 0.7 - away * t.size() * 0.7, -away, 4, 1.6, 0.6, 0.45)
	var home := t.mesh.position
	if t.mesh.has_meta("home"): home = t.mesh.get_meta("home")
	else: t.mesh.set_meta("home", home)
	var tw := t.mesh.create_tween()
	tw.tween_property(t.mesh, "position", home + away * 0.05, 0.04)
	tw.tween_property(t.mesh, "position", home - away * 0.025, 0.06)
	tw.tween_property(t.mesh, "position", home, 0.08)

func _show_fuse(t: Thing) -> void:
	if DisplayServer.get_name() == "headless": return
	t.spark = Node3D.new()
	add_child(t.spark)
	t.spark.global_position = t.at + Vector3.UP * 1.05
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 38.0
	pm.initial_velocity_min = 1.5
	pm.initial_velocity_max = 4.5
	pm.gravity = Vector3(0, -6, 0)
	pm.scale_min = 0.5
	pm.scale_max = 1.1
	pm.particle_flag_align_y = true
	t.spark.add_child(Fx.particles(36, 0.35, Fx.quad(Vector2(0.05, 0.34)), Fx.spark_mat(Fx.FIRE), pm))
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.5, 0.18)
	l.omni_range = 4.5
	l.light_energy = 1.0
	t.spark.add_child(l)
	l.create_tween().tween_property(l, "light_energy", 9.0, FUSE).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
	Fx.glow(t.at + Vector3.UP * 1.05, Fx.FIRE, 1.4, FUSE, 1.6)
	Sfx.play("fuse", t.at + Vector3.UP)

## Доски летят от удара. Лежат до конца боя, мимо них ходят.
func _fly(t: Thing, from: Vector3, speed: float, hot: bool) -> void:
	var n := 0
	for s: Dictionary in _shards.get(t.mesh.mesh, []):
		var b := RigidBody3D.new()
		b.collision_layer = 0
		b.collision_mask = Combat.LAYER_WORLD | FLOOR
		b.linear_damp = 0.3
		b.angular_damp = 1.2
		var m := MeshInstance3D.new()
		m.mesh = s.mesh
		m.material_override = t.mesh.material_override
		b.add_child(m)
		var c := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = (s.size as Vector3 * 0.85).max(Vector3.ONE * 0.05)
		c.shape = box
		b.add_child(c)
		b.transform = t.mesh.global_transform * Transform3D(Basis.IDENTITY, s.at)
		add_child(b)
		b.reset_physics_interpolation()
		var out := Place.flat(b.position - from)
		out = out.normalized() if out.length() > 0.05 else Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU)
		b.linear_velocity = out.rotated(Vector3.UP, randf_range(-0.5, 0.5)) * speed * randf_range(0.35, 1.0) + Vector3.UP * randf_range(1.6, 2.0 + speed * 0.55)
		b.angular_velocity = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * (4.0 + speed)
		b.set_meta("born", Time.get_ticks_msec())
		_bits.append(b)
		n += 1
		if hot and n % 4 == 1: _burn(b)
	while _bits.size() > MOST:
		var old: RigidBody3D = _bits.pop_front()
		if is_instance_valid(old): old.queue_free()

## Горящая доска: язычок пламени, который быстро гаснет.
func _burn(b: Node3D) -> void:
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 14.0
	pm.initial_velocity_min = 0.4
	pm.initial_velocity_max = 1.1
	pm.gravity = Vector3(0, 1.2, 0)
	pm.scale_min = 0.22
	pm.scale_max = 0.5
	pm.scale_curve = Fx.shared("cv_bit", func() -> CurveTexture: return Fx.curve([Vector2(0, 1), Vector2(1, 0.2)])) as CurveTexture
	var p := Fx.particles(12, 0.45, Fx.quad(Vector2.ONE), Fx.fire_mat(1.5, 0.25), pm)
	b.add_child(p)
	get_tree().create_timer(randf_range(1.6, 3.2), false).timeout.connect(func() -> void: if is_instance_valid(p): p.emitting = false)

## Улёгшиеся доски больше не считаем.
func _settle() -> void:
	for b in _bits:
		if not is_instance_valid(b) or b.freeze or Time.get_ticks_msec() - int(b.get_meta("born")) < 2500: continue
		if b.linear_velocity.length() > 0.25 and Time.get_ticks_msec() - int(b.get_meta("born")) < 6000: continue
		b.freeze = true
		(b.get_child(1) as CollisionShape3D).disabled = true

# ------------------------------------------------------------ куски
## Режет сетку на части, из которых её собрали: доски, клёпки, обручи, книги. Мелочь остаётся на ближайшей крупной.
static func shards(src: Mesh, most: int) -> Array[Dictionary]:
	var a := src.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var norm: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var paint: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var up := PackedInt32Array()
	up.resize(v.size())
	var same := {}
	for i in v.size():
		var key := Vector3i((v[i] * 2000.0).round())
		if not same.has(key): same[key] = i
		up[i] = same[key]
	for t in range(0, idx.size(), 3):
		var r := _top(up, idx[t])
		up[_top(up, idx[t + 1])] = r
		up[_top(up, idx[t + 2])] = r
	var parts := {}                                                     # корень -> [треугольники, коробка]
	for t in range(0, idx.size(), 3):
		var r := _top(up, idx[t])
		if not parts.has(r): parts[r] = [[], AABB(v[idx[t]], Vector3.ZERO)]
		var box: AABB = parts[r][1]
		for k in 3: (parts[r][0] as Array).append(idx[t + k]); box = box.expand(v[idx[t + k]])
		parts[r][1] = box
	# коробка внутри ящика и нутро бочки целиком не летят
	var whole := src.get_aabb().size
	var room := whole.x * whole.y * whole.z
	var list := parts.values().filter(func(p: Array) -> bool: var s := (p[1] as AABB).size; return s.x * s.y * s.z < room * 0.42)
	if list.is_empty(): list = parts.values()
	list.sort_custom(func(p: Array, q: Array) -> bool: return (p[1] as AABB).get_longest_axis_size() * (p[1] as AABB).size.length() > (q[1] as AABB).get_longest_axis_size() * (q[1] as AABB).size.length())
	var heads := list.slice(0, most)
	for p: Array in list.slice(most):
		var near: Array = heads[0]
		for h: Array in heads: if (h[1] as AABB).get_center().distance_to((p[1] as AABB).get_center()) < (near[1] as AABB).get_center().distance_to((p[1] as AABB).get_center()): near = h
		(near[0] as Array).append_array(p[0])
	var out: Array[Dictionary] = []
	for h: Array in heads:
		var mid := (h[1] as AABB).get_center()
		var pts := PackedVector3Array(); var ns := PackedVector3Array(); var cs := PackedColorArray()
		for i: int in h[0]: pts.append(v[i] - mid); ns.append(norm[i]); cs.append(paint[i])
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = pts; arr[Mesh.ARRAY_NORMAL] = ns; arr[Mesh.ARRAY_COLOR] = cs
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		out.append({mesh = m, at = mid, size = (h[1] as AABB).size})
	return out

static func _top(up: PackedInt32Array, i: int) -> int:
	while up[i] != i: i = up[i]
	return i
