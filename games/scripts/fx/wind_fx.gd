class_name WindFx
## Эффекты сильного ветра: разрез воздуха, ураган, шаг ветра и то, как ветер горит и леденеет. Общие кирпичики в Fx и IceFx.

const SH_SLIT := preload("res://assets/shaders/slit.gdshader")
const SH_SHADE := preload("res://assets/shaders/shade.gdshader")

# ------------------------------------------------------------ разрез воздуха
## Черта в воздухе вдоль along: ей рисуется и рассечение, и след на том, кого рассекло. params: поля шейдера slit.
static func slit(at: Vector3, along: Vector3, params: Dictionary) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = Fx.quad(Vector2.ONE)
	m.material_override = Fx.mat(SH_SLIT, params)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.extra_cull_margin = 6.0
	m.basis = Basis(along, Vector3.UP, along.cross(Vector3.UP))
	Fx._add(m, at)
	return m

static func _dial(m: MeshInstance3D, what: String) -> Callable:
	return func(k: float) -> void: (m.material_override as ShaderMaterial).set_shader_parameter(what, k)

## Рассечение: на уровне груди вспыхивает черта, раскрывается веретеном от конца до конца и смыкается. На земле под ней тень: видно место.
static func rift(r: Rift) -> void:
	var c := Fx.wind_of(r.source)
	var at := r.global_position + Vector3.UP * Balance.CHEST
	var line := slit(at, r.along, {color = c, far = Balance.RIFT_LONG, energy = 9.0, reach = 0.05, halo = 0.5})
	var shade := MeshInstance3D.new()
	shade.mesh = Fx.shared("plane2", func() -> PlaneMesh: var q := PlaneMesh.new(); q.size = Vector2(2, 2); return q)
	shade.material_override = Fx.mat(SH_SHADE, {opacity = 0.0})
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shade.basis = Basis(r.along, Vector3.UP, r.along.cross(Vector3.UP)) * Basis.from_scale(Vector3(Balance.RIFT_LONG * 0.5, 1.0, Balance.RIFT_THICK))
	Fx._add(shade, Vector3(at.x, 0.03, at.z))
	var tw := line.create_tween().set_parallel()
	tw.tween_method(_dial(line, "reach"), 0.05, 1.0, 0.06).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_method(_dial(line, "energy"), 9.0, 3.5, 0.14).set_delay(0.04)
	tw.tween_method(_dial(line, "halo"), 0.5, 0.15, 0.14).set_delay(0.04)
	shade.create_tween().tween_method(_dial(shade, "opacity"), 0.0, 0.5, 0.08)
	for n: Node in [line, shade]: r.tree_exiting.connect(n.queue_free)
	r.struck.connect(func(got: Array[Fighter]) -> void:
		var hue := Fx.FIRE if r.lit else c
		tw.kill()
		for q: Array in [["color", hue], ["reach", 1.0], ["energy", 5.0]]: (line.material_override as ShaderMaterial).set_shader_parameter(q[0], q[1])
		var go := line.create_tween()
		go.tween_method(_dial(line, "open"), 0.0, 0.28, 0.045).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		go.tween_interval(0.05)
		go.tween_method(_dial(line, "open"), 0.28, 0.0, 0.13).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		go.tween_method(_dial(line, "fade"), 1.0, 0.0, 0.12)
		go.tween_callback(line.queue_free)
		var out := line.create_tween().set_parallel()
		out.tween_method(_dial(line, "halo"), 0.32, 0.08, 0.28)
		out.tween_method(_dial(line, "energy"), 5.0, 2.5, 0.3)
		var down := shade.create_tween()
		down.tween_interval(0.12)
		down.tween_method(_dial(shade, "opacity"), 0.5, 0.0, 0.2)
		down.tween_callback(shade.queue_free)
		Fx.light(at, hue, 7.0, 7.0, 0.26)
		for i in 5:
			var p := at + r.along * Balance.RIFT_LONG * 0.21 * (i - 2)
			Fx.sparks(p, r.along * (1.0 if i >= 2 else -1.0), hue, 6, 13.0, 7.0, 1.0, 0.24, 0.0)
			if r.lit: Fx.fire_burst(p, 0.5, 7, 2.5, 0.45)
		Fx.add_shake(0.22)
		for m in got: cut(m, r.along, hue, r.lit))

## Кого рассекло: ровная черта сквозь тело вдоль разреза, и время на миг встаёт.
static func cut(m: Fighter, along: Vector3, c: Color, lit: bool) -> void:
	var g := slit(m.chest(), along, {color = c.lerp(Color.WHITE, 0.4), far = 2.4, energy = 6.0, thin = 0.024, halo = 0.14})
	var tw := g.create_tween()
	tw.tween_method(_dial(g, "reach"), 0.3, 1.0, 0.05)
	tw.tween_method(_dial(g, "fade"), 1.0, 0.0, 0.16).set_ease(Tween.EASE_IN)
	tw.tween_callback(g.queue_free)
	for side: float in [1.0, -1.0]: Fx.sparks(m.chest(), along * side, c, 16, 13.0, 18.0, 1.2, 0.3, 3.0)
	if lit: Fx.fire_burst(m.chest(), 0.5, 9, 3.0, 0.45)
	Fx.add_shake(0.3)
	Fx.hit_stop(0.05)
