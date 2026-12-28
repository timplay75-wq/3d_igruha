class_name IceTraceFx
## Вид ледяного следа: пятнышко инея и несколько низких кристалликов. Перед концом бледнеет и уходит в камень.

static func lay(q: IceTrace) -> void:
	var c := IceFx.of(q.source)
	var spot := IceGroundFx.rime(Vector2.ONE * 1.25, c, {grow = 0.3, solid = 0.75 if q.slows else 0.5, rim = 0.0 if q.kept else 0.8})
	spot.position.y = 0.022 + randf() * 0.008
	spot.rotation.y = randf() * TAU
	q.add_child(spot)
	var m := spot.material_override as ShaderMaterial
	var teeth := Node3D.new()
	q.add_child(teeth)
	var fill := func() -> void:
		spot.scale = Vector3(q.radius, 1.0, q.radius) * 1.25
		m.set_shader_parameter("half", Vector2.ONE * q.radius * 1.25)
		m.set_shader_parameter("solid", 0.75 if q.slows else 0.5)
		while teeth.get_child_count() < (0 if q.kept else clampi(roundi(q.radius * 7.0), 2, 8)):
			var k := IceShotsFx._mesh(IceFx.crystal(randi() % 6), IceFx.ice_shared(c, 1.0))
			var a := randf() * TAU
			var out := Vector3(cos(a), 0, sin(a))
			var h := randf_range(0.16, 0.34) * (1.25 if q.slows else 1.0)
			k.position = out * q.radius * randf_range(0.1, 0.65)
			k.basis = Basis(out.cross(Vector3.UP).normalized(), -randf_range(0.1, 0.6)) * Basis(Vector3.UP, randf() * TAU) * Basis.from_scale(Vector3(h, h, h))
			teeth.add_child(k)
	fill.call()
	q.grew.connect(fill)
	var born := q.create_tween()
	born.tween_method(IceGroundFx._to(m, "grow"), 0.3, 1.0, 0.18)
	born.parallel().tween_property(teeth, "scale", Vector3.ONE, 0.16).from(Vector3(1, 0.05, 1)).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	var tick := Fx.Ticker.new()
	tick.each = func(_dt: float) -> void:
		if q.over: return
		var k := clampf(q.life / 1.5, 0.0, 1.0)
		m.set_shader_parameter("fade", k)
		teeth.position.y = -0.3 * (1.0 - k)
	q.add_child(tick)
	q.ended.connect(func(burst: bool) -> void:
		if burst: spot.hide(); teeth.hide(); return
		var tw := q.create_tween()
		tw.tween_method(IceGroundFx._to(m, "fade"), clampf(q.life / 1.5, 0.0, 1.0), 0.0, 0.3)
		tw.parallel().tween_property(teeth, "position:y", -0.4, 0.3))

static func warm(who: Mage) -> void:
	var q := IceTrace._lay(who, Vector3(1, 0, -1), 0.5, true, 0.1)
	q.kept = true
	ManaBurstFx.pop(Vector3(1, 0, -1), 1.0, IceFx.of(who), true)
