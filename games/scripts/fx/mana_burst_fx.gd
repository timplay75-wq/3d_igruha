class_name ManaBurstFx
## Вид раскола: мана сжимается в ладонях, потом расходится кругом по земле и низким куполом. Лёд от неё взрывается.

const SH_FLOOR := preload("res://assets/shaders/mana_burst.gdshader")
const SH_DOME := preload("res://assets/shaders/mana_dome.gdshader")

## Ком маны между ладонями, вокруг него кружат осколки льда: их стягивает внутрь.
static func gather(m: Mage) -> Node3D:
	var v := m.visual()
	if v == null: return null
	var c := Fx._mana_of(m)
	var n := Node3D.new()
	n.name = "ManaKnot"
	n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var core := IceShotsFx._mesh(Fx.orb_mesh(), Fx.shared("knot%s" % c.to_html(), func() -> StandardMaterial3D: return Fx._bright(c.lerp(Color.WHITE, 0.55), 2.6)) as Material)
	core.scale = Vector3.ONE * 0.09
	n.add_child(core)
	n.add_child(IceShotsFx._mesh(Fx.quad(Vector2(1.5, 1.5)), Fx.mat(Fx.SH_GLOW, {color = c, energy = 1.8})))
	for i in 6:
		var s := IceShotsFx._mesh(IceFx.splinter(), IceFx.ice_shared(IceFx.of(m), 1.6))
		s.scale = Vector3.ONE * 0.2
		n.add_child(s)
	var l := OmniLight3D.new()
	l.light_color = c
	l.omni_range = 4.5
	n.add_child(l)
	v.add_child(n)
	return n

static func hold(n: Node3D, mid: Vector3, k: float, _dt: float) -> void:
	if n == null: return
	k = clampf(k, 0.0, 1.0)
	n.global_position = mid
	(n.get_child(0) as Node3D).scale = Vector3.ONE * lerpf(0.04, 0.15, k)
	(n.get_child(1) as Node3D).scale = Vector3.ONE * lerpf(0.4, 1.3, k)
	for i in 6:
		var a := TAU * i / 6.0 + k * 7.0
		(n.get_child(2 + i) as Node3D).position = Vector3(cos(a), sin(a * 2.0) * 0.4, sin(a)) * lerpf(0.85, 0.16, k * k)
	(n.get_child(8) as OmniLight3D).light_energy = 4.0 * k

## Каст сбили: мана рассыпалась искрами.
static func lost(at: Vector3, m: Mage) -> void:
	Fx.sparks(at, Vector3.UP, Fx._mana_of(m), 12, 4.0, 90.0)
	Fx.glow(at, Fx._mana_of(m), 1.2, 0.2, 2.0)

static func burst(w: Shatter.Wave) -> void:
	var c := Fx._mana_of(w.source)
	var far := w.far
	var at := w.global_position
	var time := far / Balance.SHATTER_SPEED
	var luck := randf()
	var sheet := IceShotsFx._mesh(IceShotsFx._plane(), Fx.mat(SH_FLOOR, {color = c, size = far + 1.0, luck = luck}))
	sheet.scale = Vector3(far + 1.0, 1, far + 1.0)
	Fx._add(sheet, at + Vector3.UP * 0.06)
	var fm := sheet.material_override as ShaderMaterial
	var dome := IceShotsFx._mesh(Fx.orb_mesh(), Fx.mat(SH_DOME, {color = c, luck = luck}))
	dome.scale = Vector3.ONE * 0.3
	Fx._add(dome, at + Vector3.UP * 0.2)
	var dm := dome.material_override as ShaderMaterial
	var tw := sheet.create_tween()
	tw.tween_method(func(k: float) -> void:
		fm.set_shader_parameter("front", k * far)
		dome.scale = Vector3(k * far + 0.3, minf(k * far * 0.45 + 0.4, 2.4), k * far + 0.3)
		dm.set_shader_parameter("fade", (1.0 - k) * 0.9), 0.0, 1.0, time)
	tw.tween_callback(dome.queue_free)
	tw.tween_method(func(k: float) -> void: fm.set_shader_parameter("front", far + (1.0 - k)); fm.set_shader_parameter("fade", k), 1.0, 0.0, 0.4)
	tw.tween_callback(sheet.queue_free)
	var chest := at + Vector3.UP * Balance.CHEST
	Fx.glow(chest, c.lerp(Color.WHITE, 0.4), 4.0, 0.2, 3.2)
	Fx.light(chest, c, 8.0, far + 2.0, 0.45)
	Fx.sparks(chest, Vector3.UP, c.lerp(Color.WHITE, 0.3), 26, 11.0, 95.0, 1.2, 0.5)
	Fx.dust(at + Vector3.UP * 0.05, Vector3.UP, 10, 5.0, 0.9, 0.5)
	Fx.add_shake(0.30)
	var ice := IceFx.of(w.source)
	w.met.connect(func(m: Fighter, cold: float) -> void: IceShotsFx._break_cold(m, at, ice, cold); if cold > 0.3: pop(m.global_position, Balance.SHATTER_BODY_FAR, ice))
	w.scattered.connect(func(where: Vector3) -> void: pop(Field.flat(where), 2.2, ice))
	w.burst.connect(func(q: Field) -> void:
		if q is IceTrace: pop(q.global_position, (q as IceTrace).far(w.source), ice)
		elif q is IceSpikes: pop(q.global_position, (q as IceSpikes).radius + 0.5, ice)
		elif q is IceWall:
			var wall := q as IceWall
			for i in 3: pop(wall.global_position + wall.along * wall.half * (i - 1.0) * 0.65, 1.8, ice, i != 1)
		elif q is FrostStrip:
			var f := q as FrostStrip
			var n := maxi(2, roundi(f.done / 2.2))
			for i in n: var u := f.done * (i + 0.5) / n; pop(f.global_position + f.way * u, f.half(u) + 0.3, ice, i > 0)
		elif q.skill == "hail": pop(q.global_position, 2.4, ice))

## Взрыв льда на земле: вспышка, веер осколков, морозный обод и пар.
static func pop(at: Vector3, far: float, c: Color, quiet := false) -> void:
	var k := clampf(far / 1.6, 0.6, 1.5)
	var up := Field.flat(at) + Vector3.UP * 0.25
	IceFx.shards(up, Vector3.UP, c, int(16 * k), 8.5 * k, 74.0, 0.42 * k, 0.65)
	IceFx.mist(up, 0.55 * far, 7, 0.7, c, 0.24)
	Fx.glow(up + Vector3.UP * 0.2, c.lerp(Color.WHITE, 0.5), 2.0 * far, 0.18, 3.0)
	Fx.ring(at, far, c.lerp(Color.WHITE, 0.25), 0.28, 2.8)
	Fx.add_shake(0.10 * k)
	if quiet: return
	Fx.light(up + Vector3.UP * 0.4, c, 4.0 * k, 3.5 * far, 0.3)
	Sfx.play("ice_smash", up, lerpf(-8.0, 0.0, clampf(k - 0.4, 0.0, 1.0)), randf_range(1.05, 1.3))
