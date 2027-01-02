class_name OrcVisual
extends HeavyVisual
## Орк: тесак несёт в одной руке, остриём вниз и назад, тяжёлые удары бьёт с двух.
## Прыжок: присел, взлетел с тесаком над головой, обрушил его в землю, потом вытаскивает. Под местом удара заполняется круг.
## Воздушные разрезы: после каждого взмаха перед ним висит светящийся след, пока не улетит. Сбили раньше: следы гаснут.

const JUMP := 1.55                    ## высота прыжка, метры
const MARK_AT := 0.18                 ## с этого мига замаха виден круг
const HANGS := Vector3(0.0, 1.12, 1.15) ## где висит след: в пространстве орка, метры

const SPREAD := [Vector3(0.22, 0.10, 0.10), Vector3(-0.22, 0.10, -0.10), Vector3(0, -0.05, 0.30)]   ## и на сколько каждый в стороне

var _mark := MeshInstance3D.new()
var _mark_mat: ShaderMaterial
var _hung: Array[Node3D] = []         ## следы, которые ещё не улетели

func _ready() -> void:
	super()
	long = 1.14
	_mark.mesh = Fx.shared("plane2", func() -> PlaneMesh: var q := PlaneMesh.new(); q.size = Vector2(2, 2); return q)
	_mark_mat = Fx.mat(FoeFx.SH_QUAKE)
	_mark.material_override = _mark_mat
	_mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mark.visible = false
	add_child(_mark)
	var o := knight as Orc
	o.carved.connect(_hang)
	o.loosed.connect(func(p: Arrow) -> void:
		if not _hung.is_empty(): _hung.pop_front().queue_free()
		FoeFx.air_cut(p as AirCut))
	o.slammed_down.connect(func(at: Vector3) -> void: FoeFx.quake(at, o.blow(Knight.Act.LUNGE).reach))
	o.act_started.connect(func(_a: Knight.Act) -> void: _drop_marks())

func _skin_mat() -> ShaderMaterial: return Fx.mat(SH_BODY, {rim_color = Color(0.92, 0.62, 0.46), rim = 0.32, lift = 1.45, dissolve_color = Color(1.0, 0.45, 0.3), energy = 0.8})

func _hang(i: int) -> void:
	var size: float = knight.blow(Knight.Act.CUTS).wides[i] * FoeFx.CUT_WIDE
	var m := FoeFx.cut_mark(AirCut.TILT[i], size)
	add_child(m)
	m.position = HANGS + SPREAD[i]
	m.rotation.y = PI                 # серп смотрит в -Z, а орк в +Z
	m.scale = Vector3.ONE * 0.3
	m.create_tween().tween_property(m, "scale", Vector3.ONE, 0.07)
	_hung.append(m)
	Fx.sparks(m.global_position, knight.facing(), FoeFx.AIR, 8, 4.0, 80.0, 0.8, 0.3)

func _drop_marks() -> void:
	for m in _hung: FoeFx.fade_mark(m)
	_hung.clear()

func _ready_pose() -> Frame_:
	var go := clampf(who.velocity.length() / Balance.SPEED, 0.0, 1.0) if who and who.alive() else 0.0
	return Frame_.new(0.0, Vector3(-0.44, 0.98 + 0.014 * sin(_t * 1.6), 0.16 - 0.10 * go), Vector3(-0.30, 0.10 - 0.25 * go, 0.95 - 0.35 * go), -0.12, 0.14 + 0.08 * go, Vector3(0.46, 1.00 + 0.012 * sin(_t * 1.6 + 1.0), 0.18 - 0.10 * go), 0.06)

func _frames(a: Knight.Act) -> Array[Frame_]:
	var b := knight.blow(a)
	var w: float = b.windup
	match a:
		Knight.Act.BASH: return [
			Frame_.new(w * 0.7, Vector3(-0.40, 1.00, 0.20), Vector3(-0.40, 0.20, 0.85), 0.55, 0.06, Vector3(0.42, 1.24, -0.16), 0.08),
			Frame_.new(w, Vector3(-0.40, 1.00, 0.18), Vector3(-0.40, 0.20, 0.85), 0.68, 0.06, Vector3(0.42, 1.26, -0.20), 0.10),
			Frame_.new(w + 0.06, Vector3(-0.46, 1.00, -0.02), Vector3(-0.60, 0.10, 0.70), -0.60, 0.26, Vector3(0.10, 1.30, 0.62), 0.10),
			Frame_.new(w + 0.22, Vector3(-0.46, 1.00, -0.02), Vector3(-0.60, 0.10, 0.70), -0.66, 0.26, Vector3(0.06, 1.28, 0.62), 0.10),
			_home(b.time)]
		Knight.Act.LUNGE:
			var land: float = w + b.lasts
			return [
				Frame_.new(w * 0.6, Vector3(-0.42, 0.96, -0.16), Vector3(-0.35, -0.10, -0.90), -0.50, 0.50, Vector3(0.30, 0.95, 0.40), 0.30),
				Frame_.new(w, Vector3(-0.42, 0.98, -0.20), Vector3(-0.35, -0.05, -0.92), -0.58, 0.56, Vector3(0.30, 0.92, 0.42), 0.36),
				Frame_.new(w + b.lasts * 0.35, Vector3(-0.10, 1.78, 0.06), Vector3(-0.10, 0.70, -0.70), -0.10, -0.22, BOTH),
				Frame_.new(land - 0.10, Vector3(-0.06, 1.88, -0.02), Vector3(0.0, 0.35, -0.94), 0.0, -0.34, BOTH),
				Frame_.new(land, Vector3(-0.04, 0.98, 0.54), Vector3(0.0, -0.40, 0.92), 0.0, 0.62, BOTH, 0.30),
				Frame_.new(land + 0.10, Vector3(-0.04, 0.86, 0.50), Vector3(0.0, -0.52, 0.85), 0.0, 0.70, BOTH, 0.36),
				# застрял: дёргает раз, другой и вырывает
				Frame_.new(land + 0.45, Vector3(-0.04, 0.88, 0.48), Vector3(0.0, -0.50, 0.86), 0.06, 0.62, BOTH, 0.32),
				Frame_.new(land + 0.60, Vector3(-0.06, 0.93, 0.42), Vector3(0.0, -0.50, 0.86), -0.10, 0.50, BOTH, 0.26),
				Frame_.new(land + 0.70, Vector3(-0.04, 0.88, 0.48), Vector3(0.0, -0.50, 0.86), 0.04, 0.60, BOTH, 0.32),
				Frame_.new(b.time - 0.22, Vector3(-0.20, 1.10, 0.36), Vector3(-0.10, 0.30, 0.95), -0.20, 0.20, BOTH, 0.14),
				_home(b.time)]
		Knight.Act.FLURRY: return _rub(w, b)
		Knight.Act.CUTS:
			var c: Array = b.carve
			return [
				Frame_.new(c[0] - 0.10, Vector3(-0.44, 1.62, -0.02), Vector3(-0.50, 0.70, -0.50), -0.70, -0.10, Vector3(0.40, 1.10, 0.25), 0.04),
				Frame_.new(c[0], Vector3(-0.10, 1.25, 0.54), Vector3(0.10, 0.05, 1.0), 0.0, 0.10, Vector3(0.46, 1.05, 0.05), 0.06),
				Frame_.new(c[0] + 0.07, Vector3(0.24, 0.96, 0.38), Vector3(0.78, -0.55, 0.30), 0.70, 0.22, Vector3(0.48, 1.02, -0.10), 0.12),
				Frame_.new(c[1] - 0.09, Vector3(0.20, 1.60, 0.20), Vector3(0.60, 0.70, -0.38), 0.72, -0.08, Vector3(0.48, 1.02, -0.05), 0.04),
				Frame_.new(c[1], Vector3(-0.12, 1.25, 0.54), Vector3(-0.10, 0.05, 1.0), 0.0, 0.10, Vector3(0.46, 1.05, 0.05), 0.06),
				Frame_.new(c[1] + 0.07, Vector3(-0.52, 0.98, 0.24), Vector3(-0.80, -0.55, 0.22), -0.66, 0.22, Vector3(0.30, 1.10, 0.30), 0.12),
				Frame_.new(c[2] - 0.08, Vector3(-0.54, 1.22, -0.06), Vector3(-0.85, 0.10, -0.50), -0.95, 0.04, Vector3(0.20, 1.14, 0.40), 0.08),
				Frame_.new(c[2], Vector3(-0.14, 1.18, 0.54), Vector3(0.0, 0.0, 1.0), 0.0, 0.16, Vector3(0.40, 1.05, 0.10), 0.10),
				Frame_.new(c[2] + 0.08, Vector3(0.26, 1.12, 0.38), Vector3(0.96, -0.02, 0.24), 0.85, 0.20, Vector3(0.48, 1.00, -0.10), 0.12),
				Frame_.new(w - 0.04, Vector3(0.20, 1.16, 0.34), Vector3(0.90, 0.10, 0.20), 0.80, 0.14, Vector3(0.48, 1.00, -0.10), 0.10),
				# посылает их вперёд
				Frame_.new(w + 0.06, Vector3(-0.22, 1.28, 0.58), Vector3(-0.05, 0.05, 1.0), -0.20, 0.24, Vector3(0.46, 1.00, -0.12), 0.10),
				Frame_.new(w + b.lasts + 0.12, Vector3(-0.22, 1.26, 0.58), Vector3(-0.05, 0.02, 1.0), -0.20, 0.24, Vector3(0.46, 1.00, -0.12), 0.10),
				_home(b.time)]
	return super(a)

## Рубка с шагом: справа, слева и последний наискось сверху с двух рук. Второй и третий замахи начинаются от windup - gap.
func _rub(w: float, b: Dictionary) -> Array[Frame_]:
	var back: float = w - b.gap
	match (knight as Orc).cut:
		0: return [
			Frame_.new(w * 0.65, Vector3(-0.50, 1.40, -0.06), Vector3(-0.66, 0.42, -0.62), -0.85, 0.02, Vector3(0.20, 1.14, 0.40), 0.08),
			Frame_.new(w, Vector3(-0.50, 1.38, -0.12), Vector3(-0.56, 0.38, -0.74), -0.98, 0.02, Vector3(0.18, 1.14, 0.40), 0.08),
			Frame_.new(w + 0.06, Vector3(-0.16, 1.18, 0.54), Vector3(-0.20, 0.0, 0.98), 0.0, 0.20, Vector3(0.38, 1.04, 0.08), 0.10),
			Frame_.new(w + b.lasts, Vector3(0.24, 1.08, 0.42), Vector3(0.95, -0.10, 0.28), 0.75, 0.24, Vector3(0.48, 1.00, -0.10), 0.10)]
		1: return [
			Frame_.new(back, Vector3(0.24, 1.08, 0.42), Vector3(0.95, -0.10, 0.28), 0.75, 0.24, Vector3(0.48, 1.00, -0.10), 0.10),
			Frame_.new(w - 0.08, Vector3(0.26, 1.34, 0.18), Vector3(0.70, 0.36, -0.60), 0.98, 0.06, Vector3(0.48, 1.00, -0.10), 0.08),
			Frame_.new(w, Vector3(0.26, 1.34, 0.15), Vector3(0.64, 0.36, -0.66), 1.02, 0.06, Vector3(0.48, 1.00, -0.10), 0.08),
			Frame_.new(w + 0.06, Vector3(-0.12, 1.18, 0.54), Vector3(0.20, 0.0, 0.98), 0.05, 0.20, Vector3(0.42, 1.04, 0.0), 0.10),
			Frame_.new(w + b.lasts, Vector3(-0.50, 1.10, 0.26), Vector3(-0.94, -0.08, 0.32), -0.66, 0.24, Vector3(0.26, 1.12, 0.32), 0.10)]
	return [
		Frame_.new(back, Vector3(-0.50, 1.10, 0.26), Vector3(-0.94, -0.08, 0.32), -0.66, 0.24, Vector3(0.26, 1.12, 0.32), 0.10),
		Frame_.new(w - 0.08, Vector3(-0.18, 1.80, 0.02), Vector3(-0.28, 0.50, -0.82), -0.40, -0.22, BOTH),
		Frame_.new(w, Vector3(-0.17, 1.82, -0.02), Vector3(-0.26, 0.40, -0.88), -0.44, -0.26, BOTH),
		Frame_.new(w + 0.06, Vector3(-0.04, 1.40, 0.50), Vector3(0.05, 0.30, 0.95), 0.10, 0.22, BOTH, 0.08),
		Frame_.new(w + b.lasts, Vector3(0.08, 0.94, 0.48), Vector3(0.45, -0.45, 0.78), 0.45, 0.50, BOTH, 0.18),
		Frame_.new(w + b.lasts + 0.35, Vector3(0.08, 0.92, 0.46), Vector3(0.48, -0.48, 0.74), 0.48, 0.50, BOTH, 0.18),
		_home(b.time)]

func _on_fell(a: Knight.Act) -> void:
	var b := knight.blow(a)
	match a:
		Knight.Act.LUNGE: Fx.dust(knight.global_position + Vector3.UP * 0.1, -knight.facing(), 16, 4.5, 1.3, 0.6)
		Knight.Act.FLURRY:
			var n := (knight as Orc).cut
			if n + 1 < b.cuts: Fx.slash(knight, b.reach + 0.25, b.angle, 1.0 if n % 2 == 0 else -1.0)
			else: Fx.chop(knight, b.reach + 0.25, b.lasts)
		Knight.Act.BASH, Knight.Act.CUTS: pass
		_: super(a)

func _on_landed(m: Fighter, a: Knight.Act) -> void:
	if a == Knight.Act.BASH:
		var d := Place.flat(m.global_position - knight.global_position).normalized()
		FoeFx.bash(m.chest() - d * m.hit_radius(), d)
	else: super(m, a)

func _leaning(v: Vector3) -> Vector3: return v.normalized() * 0.10 if _darting() else super(v)

func _process(dt: float) -> void:
	super(dt)
	var o := knight as Orc
	tilt.position.y += _low
	pose.sink = _low
	var k := o.flight()
	if k >= 0.0: tilt.position.y += JUMP * 4.0 * k * (1.0 - k)
	for i in _hung.size(): _hung[i].position = HANGS + SPREAD[i + (knight as Orc).sent] + Vector3(sin(_t * 47.0 + i * 2.0), cos(_t * 53.0 + i), 0.0) * 0.012
	var l := o.blow(Knight.Act.LUNGE)
	_mark.visible = o.alive() and o.act == Knight.Act.LUNGE and not o._slammed and o.act_time > MARK_AT
	if not _mark.visible: return
	_mark.global_position = o.lands_at() + Vector3.UP * 0.06
	_mark.scale = Vector3(l.reach, 1.0, l.reach)
	_mark_mat.set_shader_parameter("ready", clampf((o.act_time - MARK_AT) / (l.windup + l.lasts - MARK_AT), 0.0, 1.0))
	_mark_mat.set_shader_parameter("locked", 1.0 if o.locked() else 0.0)

func reset() -> void:
	super()
	_drop_marks()
