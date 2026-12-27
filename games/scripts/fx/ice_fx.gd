class_name IceFx
## Кирпичики льда: материал, кристаллы, осколки, морозный туман. Из них собраны все ледяные скиллы.

const SH_ICE := preload("res://assets/shaders/ice.gdshader")
const DEEP := Color(0.05, 0.16, 0.34)

## Лёд хозяина: у героя голубой, у врага с сиреневым отливом, как и ветер. Чей лёд, видно сразу.
static func of(m: Mage) -> Color: return Fx.ICE if m == null or m.is_player else Fx.ICE.lerp(Fx.MANA_FOE, 0.45)

## Свой экземпляр материала: ему можно менять cracks и melt.
static func ice(c := Fx.ICE, params := {}) -> ShaderMaterial:
	var all := {color = c, deep = DEEP.lerp(Color(c, 1.0), 0.06)}
	all.merge(params, true)
	return Fx.mat(SH_ICE, all)

## Общий, один на всех такого цвета: для осколков и мелочи.
static func ice_shared(c := Fx.ICE, energy := 1.0) -> ShaderMaterial:
	return Fx.shared("ice%s%.1f" % [c.to_html(), energy], func() -> ShaderMaterial: return ice(c, {energy = energy})) as ShaderMaterial

## Кристалл высотой 1, стоит на земле, остриё вверх, слегка кривой. seed_ от 0 до 5: шесть разных форм.
static func crystal(seed_ := 0) -> ArrayMesh:
	return Fx.shared("crystal%d" % (seed_ % 6), func() -> ArrayMesh:
		var rng := RandomNumberGenerator.new()
		rng.seed = 100 + seed_ % 6
		var n := 6
		var ring := func(y: float, r: float, off: Vector3) -> Array[Vector3]:
			var out: Array[Vector3] = []
			for i in n:
				var a := TAU * i / n + rng.randf_range(-0.16, 0.16)
				out.append(Vector3(cos(a) * r * rng.randf_range(0.8, 1.15), y + rng.randf_range(-0.05, 0.05), sin(a) * r * rng.randf_range(0.8, 1.15)) + off)
			return out
		var lean := Vector3(rng.randf_range(-0.10, 0.10), 0, rng.randf_range(-0.10, 0.10))
		var rows: Array = [ring.call(-0.08, 0.24, Vector3.ZERO), ring.call(rng.randf_range(0.5, 0.68), 0.20, lean * 0.7)]
		var tip := Vector3(0, 1, 0) + lean * 1.6
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in n:
			var j := (i + 1) % n
			for v: Vector3 in [rows[0][i], rows[1][i], rows[1][j], rows[0][i], rows[1][j], rows[0][j], rows[1][i], tip, rows[1][j]]: st.add_vertex(v)
		st.generate_normals()
		return st.commit()) as ArrayMesh

## Осколок: короткое двустороннее остриё вдоль Y, длиной 1.
static func splinter() -> ArrayMesh:
	return Fx.shared("splinter", func() -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var mid: Array[Vector3] = []
		for i in 4: mid.append(Vector3(cos(TAU * i / 4.0) * 0.16, -0.08, sin(TAU * i / 4.0) * 0.11))
		for i in 4:
			var j := (i + 1) % 4
			for v: Vector3 in [mid[i], Vector3(0, 0.5, 0), mid[j], mid[j], Vector3(0, -0.5, 0), mid[i]]: st.add_vertex(v)
		st.generate_normals()
		return st.commit()) as ArrayMesh

## Лёд разлетелся: осколки, крошка и холодный пар. size: длина осколка в метрах.
static func shards(at: Vector3, dir: Vector3, c := Fx.ICE, n := 14, speed := 7.0, spread := 70.0, size := 0.35, life := 0.7) -> void:
	var pm := ParticleProcessMaterial.new()
	pm.direction = dir if dir.length() > 0.01 else Vector3.UP
	pm.spread = spread
	pm.initial_velocity_min = speed * 0.35
	pm.initial_velocity_max = speed
	pm.gravity = Vector3(0, -14.0, 0)
	pm.damping_min = speed * 0.2
	pm.damping_max = speed * 0.6
	pm.scale_min = size * 0.4
	pm.scale_max = size * 1.2
	pm.particle_flag_align_y = true
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.15
	pm.scale_curve = Fx.shared("cv_shard", func() -> CurveTexture: return Fx.curve([Vector2(0, 1), Vector2(0.75, 0.9), Vector2(1, 0)])) as CurveTexture
	var p := Fx.particles(n, life, splinter(), ice_shared(c, 1.6), pm)
	p.one_shot = true
	p.explosiveness = 1.0
	p.randomness = 0.5
	Fx._add(p, at)
	p.emitting = true
	Fx._die(p, life + 0.3)
	Fx.sparks(at, dir, c.lerp(Color.WHITE, 0.4), int(n * 0.8), speed * 1.1, spread, 0.7, life * 0.7)

## Холодный пар: клубы стелются по земле и тают.
static func mist(at: Vector3, radius := 0.6, n := 8, life := 0.9, c := Fx.ICE, opacity := 0.22) -> void:
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 90.0
	pm.initial_velocity_min = radius * 0.4
	pm.initial_velocity_max = radius * 1.4
	pm.gravity = Vector3(0, -0.35, 0)
	pm.damping_min = radius
	pm.damping_max = radius * 1.8
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	pm.scale_min = radius * 0.7
	pm.scale_max = radius * 1.5
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = radius * 0.5
	pm.scale_curve = Fx.shared("cv_dust", func() -> CurveTexture: return Fx.curve([Vector2(0, 0.35), Vector2(1, 1)])) as CurveTexture
	var p := Fx.particles(n, life, Fx.quad(Vector2.ONE), mist_mat(c, opacity), pm)
	p.one_shot = true
	p.explosiveness = 0.9
	Fx._add(p, at)
	p.emitting = true
	Fx._die(p, life + 0.3)

static func mist_mat(c := Fx.ICE, opacity := 0.22) -> ShaderMaterial:
	return Fx.shared("mist%s%.2f" % [c.to_html(), opacity], func() -> ShaderMaterial: return Fx.mat(Fx.SH_DUST, {color = Color(c.r * 0.75, c.g * 0.8, c.b * 0.9), opacity = opacity})) as ShaderMaterial

## Кристаллы, торчащие из земли венком: растут за grow секунд, стоят stay и осыпаются.
static func thicket(at: Vector3, radius: float, n: int, high := 0.9, c := Fx.ICE, grow := 0.12, stay := 0.5) -> void:
	var m := ice(c)
	for i in n:
		var a := TAU * i / n + randf() * 0.5
		var d := radius * sqrt(randf_range(0.15, 1.0))
		var k := MeshInstance3D.new()
		k.mesh = crystal(randi() % 6)
		k.material_override = m
		var out := Vector3(cos(a), 0, sin(a))
		var h := high * randf_range(0.55, 1.15) * lerpf(1.1, 0.7, d / maxf(radius, 0.01))
		var up := Basis(out.cross(Vector3.UP).normalized(), -0.35 * d / maxf(radius, 0.01)) * Basis(Vector3.UP, randf() * TAU)
		k.basis = up * Basis.from_scale(Vector3(h * 0.8, 0.02, h * 0.8))
		Fx._add(k, at + out * d)
		var tw := k.create_tween()
		tw.tween_property(k, "basis", up * Basis.from_scale(Vector3(h * 0.8, h, h * 0.8)), grow * randf_range(0.7, 1.4)).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		tw.tween_interval(stay)
		if i == 0: tw.parallel().tween_method(func(x: float) -> void: m.set_shader_parameter("melt", x), 0.0, 1.0, 0.45).set_delay(stay)
		tw.tween_interval(0.5)
		tw.tween_callback(k.queue_free)
