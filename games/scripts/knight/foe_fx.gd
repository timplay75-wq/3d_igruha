class_name FoeFx
## Эффекты щита, лука и стрелы. Кирпичики те же, что у остальных эффектов: Fx.

const IRON := Color(1.0, 0.88, 0.66)
const WOOD := Color(0.95, 0.62, 0.30)
const ARROW_LONG := 0.86
const SH_AIM := preload("res://assets/shaders/aim.gdshader")

## Показать всё по разу, пока экран чёрный: видеокарта соберёт шейдеры заранее, а не посреди боя.
static func warm(at: Vector3) -> void:
	Fx._add(arrow_model(), at)
	for m: Array in [[aim_mesh(), Fx.mat(SH_AIM)], [_tail_mesh(), _tail_mat()]]:
		var n := MeshInstance3D.new()
		n.mesh = m[0]
		n.material_override = m[1]
		Fx._add(n, at)
	guard(at, Vector3.UP)

## Удар пришёлся в щит и отскочил.
static func guard(at: Vector3, n: Vector3) -> void:
	Fx.glow(at, IRON, 0.9, 0.12, 2.2)
	Fx.sparks(at, n, IRON, 10, 7.0, 55.0, 0.9, 0.3)

## Щит отбросило: дальше он открыт.
static func guard_open(at: Vector3, away: Vector3) -> void:
	Fx.glow(at, IRON, 2.2, 0.2, 3.0)
	Fx.sparks(at, away, IRON, 26, 10.0, 70.0, 1.2, 0.45)
	Fx.add_shake(0.3)
	Fx.hit_stop(0.05)

## Ударили щитом.
static func bash(at: Vector3, way: Vector3) -> void:
	Fx.glow(at, IRON, 1.6, 0.14, 2.2)
	Fx.sparks(at, way, IRON, 12, 7.0, 60.0, 1.0, 0.3)
	Fx.dust(at, way, 6, 3.5, 0.8, 0.4)
	Fx.add_shake(0.34)
	Fx.hit_stop(0.05)

# ------------------------------------------------------------ стрела
static func plain(c: Color, shine := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.8
	if shine > 0.0: m.emission_enabled = true; m.emission = c; m.emission_energy_multiplier = shine
	return m

static func _stick(r0: float, r1: float, long: float, sides: int) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r1; c.bottom_radius = r0; c.height = long; c.radial_segments = sides; c.rings = 0
	return c

## Стрела остриём к -Z, середина в нуле. Толще настоящей, иначе с высоты камеры её не видно. Чуть светится сама по той же причине.
static func arrow_model() -> Node3D:
	var root := Node3D.new()
	var half := ARROW_LONG * 0.5
	var lay := Basis(Vector3.RIGHT, -PI * 0.5)                      # цилиндр стоит вдоль Y, кладём его остриём вперёд
	var parts := [
		["arrow_shaft", func() -> Mesh: return _stick(0.016, 0.016, ARROW_LONG - 0.10, 5), Color(0.72, 0.48, 0.26), 0.35, Transform3D(lay, Vector3(0, 0, 0.05))],
		["arrow_head", func() -> Mesh: return _stick(0.042, 0.0, 0.14, 4), Color(0.86, 0.90, 0.98), 0.7, Transform3D(lay, Vector3(0, 0, -half + 0.07))]]
	for i in 3:
		parts.append(["arrow_feather", func() -> Mesh: var b := BoxMesh.new(); b.size = Vector3(0.008, 0.055, 0.17); return b, Color(0.92, 0.30, 0.22) if i == 0 else Color(0.94, 0.90, 0.82), 0.5,
			Transform3D(Basis(Vector3.BACK, TAU * i / 3.0), Vector3(0, 0, half - 0.11)) * Transform3D(Basis(), Vector3(0, 0.036, 0))])
	for p: Array in parts:
		var m := MeshInstance3D.new()
		m.mesh = Fx.shared(p[0], p[1])
		m.material_override = Fx.shared("%s%s" % [p[0], (p[2] as Color).to_html()], func() -> StandardMaterial3D: return plain(p[2], p[3]))
		m.transform = p[4]
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(m)
	return root

static func _tail_mesh() -> Mesh: return Fx.shared("arrow_tail", func() -> PlaneMesh: var q := PlaneMesh.new(); q.size = Vector2(0.15, 2.4); q.center_offset = Vector3(0, 0, 1.25); return q)
static func _tail_mat() -> Material: return Fx.shared("arrow_tail_mat", func() -> ShaderMaterial: return Fx.mat(Fx.SH_BOLT, {color = Color(1.0, 0.80, 0.55), energy = 1.1}))
## Полоска в метр вперёд от начала: линия прицела.
static func aim_mesh() -> Mesh: return Fx.shared("aim_line", func() -> PlaneMesh: var q := PlaneMesh.new(); q.size = Vector2.ONE; q.center_offset = Vector3(0, 0, 0.5); return q)

static func arrow(p: Arrow) -> void:
	var root := Node3D.new()
	root.basis = Basis.looking_at(p.vel.normalized())
	p.add_child(root)
	root.add_child(arrow_model())
	var tail := MeshInstance3D.new()
	tail.mesh = _tail_mesh()
	tail.material_override = _tail_mat()
	tail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(tail)
	p.turned.connect(func() -> void: Fx._turned(p))
	p.burst.connect(func(at: Vector3, normal: Vector3, target: Fighter) -> void: _arrow_ends(p, at, normal, target))

static func _arrow_ends(p: Arrow, at: Vector3, normal: Vector3, target: Fighter) -> void:
	var way := p.vel.normalized()
	if p.burnt:
		Fx.fire_burst(at, 0.30, 7, 2.2, 0.4)
		Fx.glow(at, Fx.FIRE, 1.4, 0.2, 2.2)
	elif p.snapped or p.eaten:
		Fx.sparks(at, way, WOOD, 12, 6.0, 80.0, 1.0, 0.45, 12.0)
		Fx.glow(at, Fx.WIND if p.eaten else IRON, 0.8, 0.12, 1.6)
	elif target:
		Fx.sparks(at, normal, IRON, 9, 6.0, 60.0, 0.9, 0.3)
		Fx.glow(at, IRON, 1.0, 0.12, 2.0)
	else:
		# воткнулась и торчит
		var m := arrow_model()
		m.basis = Basis.looking_at(way)
		Fx._add(m, at - way * ARROW_LONG * 0.38)
		Fx._die(m, 5.0)
		Fx.dust(at, normal, 5, 2.0, 0.5, 0.4)
