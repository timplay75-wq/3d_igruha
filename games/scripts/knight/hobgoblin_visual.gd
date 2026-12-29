class_name HobgoblinVisual
extends HeavyVisual
## Хобгоблин: дубина на плече, бьёт с двух рук. Удар на бегу: несётся с дубиной за спиной и махает поперёк.
## Раскрутка: крутится всем телом с дубиной на вытянутых руках. Перед ней под ногами заполняется круг: докуда достанет.

const MARK_AT := 0.20                 ## с этого мига замаха виден круг

var _mark := MeshInstance3D.new()
var _mark_mat: ShaderMaterial
var _sway := 0.0
var _ran := false

func _ready() -> void:
	super()
	long = 1.12
	_mark.mesh = Fx.shared("plane2", func() -> PlaneMesh: var q := PlaneMesh.new(); q.size = Vector2(2, 2); return q)
	_mark_mat = Fx.mat(FoeFx.SH_QUAKE)
	_mark.material_override = _mark_mat
	_mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mark.visible = false
	add_child(_mark)
	var h := knight as Hobgoblin
	h.whirled.connect(func(n: int) -> void:
		var b := h.blow(Knight.Act.SPIN)
		FoeFx.whirl(h, h.facing().rotated(Vector3.UP, deg_to_rad(120.0 * n - 30.0)), b.reach + 0.2, b.lasts / b.turns / 3.0))

func _skin_mat() -> ShaderMaterial: return Fx.mat(SH_BODY, {rim_color = Color(0.70, 0.80, 0.50), rim = 0.30, lift = 1.45, dissolve_color = Color(0.6, 1.0, 0.45), energy = 0.8})

func _ready_pose() -> Frame_:
	var f := super()
	f.bend += 0.12
	return f

func _frames(a: Knight.Act) -> Array[Frame_]:
	var b := knight.blow(a)
	var w: float = b.windup
	if a == Knight.Act.LUNGE:
		var land: float = w + b.lasts
		return [
			Frame_.new(w * 0.7, Vector3(-0.34, 1.30, -0.02), Vector3(-0.55, 0.40, -0.74), -0.85, 0.24, BOTH, 0.12),
			Frame_.new(w, Vector3(-0.34, 1.32, -0.06), Vector3(-0.50, 0.40, -0.78), -0.95, 0.28, BOTH, 0.14),
			Frame_.new(land - 0.06, Vector3(-0.34, 1.36, -0.04), Vector3(-0.60, 0.34, -0.72), -0.98, 0.30, BOTH, 0.04),
			Frame_.new(land + 0.02, Vector3(-0.12, 1.20, 0.50), Vector3(-0.20, 0.0, 0.98), 0.0, 0.32, BOTH, 0.12),
			Frame_.new(land + 0.10, Vector3(0.14, 1.06, 0.46), Vector3(0.94, -0.14, 0.32), 0.75, 0.34, BOTH, 0.18),
			Frame_.new(land + 0.30, Vector3(0.18, 1.00, 0.38), Vector3(0.96, -0.18, -0.22), 0.92, 0.32, BOTH, 0.18),
			_home(b.time)]
	if a == Knight.Act.SPIN:
		var end: float = w + b.lasts
		return [
			Frame_.new(w * 0.6, Vector3(-0.30, 1.26, 0.06), Vector3(-0.86, 0.10, -0.50), -0.95, 0.12, BOTH, 0.10),
			Frame_.new(w, Vector3(-0.30, 1.24, 0.02), Vector3(-0.84, 0.06, -0.54), -1.05, 0.14, BOTH, 0.14),
			Frame_.new(w + 0.10, Vector3(-0.34, 1.20, 0.34), Vector3(-0.98, 0.0, 0.18), -0.55, 0.10, BOTH, 0.10),
			Frame_.new(end, Vector3(-0.34, 1.18, 0.34), Vector3(-0.98, -0.02, 0.18), -0.55, 0.10, BOTH, 0.10),
			# дубина упёрлась в землю, он на неё опирается
			Frame_.new(end + 0.22, Vector3(-0.16, 1.02, 0.46), Vector3(-0.10, -0.86, 0.50), 0.0, 0.44, BOTH, 0.12),
			Frame_.new(b.time - 0.25, Vector3(-0.16, 1.02, 0.46), Vector3(-0.10, -0.86, 0.50), 0.0, 0.46, BOTH, 0.12),
			_home(b.time)]
	return super(a)

func _on_fell(a: Knight.Act) -> void:
	if a == Knight.Act.LUNGE: Fx.dust(knight.global_position + Vector3.UP * 0.1, -knight.facing(), 12, 4.5, 1.1, 0.55)
	elif a != Knight.Act.SPIN: super(a)

func _on_landed(m: Fighter, a: Knight.Act) -> void:
	super(m, a)
	if a == Knight.Act.LUNGE: Fx.add_shake(0.35)

func _process(dt: float) -> void:
	super(dt)
	var h := knight as Hobgoblin
	var b := h.blow(Knight.Act.SPIN)
	# приседает на согнутых ногах, а не уходит в пол
	tilt.position.y += _low
	pose.sink = _low
	if h.sweeping():
		var smooth := Engine.get_physics_interpolation_fraction() / Engine.physics_ticks_per_second
		tilt.basis = tilt.basis * Basis(Vector3.UP, TAU * b.turns * clampf((h.act_time + smooth - b.windup) / b.lasts, 0.0, 1.0))
	# после раскрутки его водит из стороны в сторону
	_sway = move_toward(_sway, 1.0 if h.dizzy() and h.alive() and h.act_time < b.time - 0.2 else 0.0, dt * 5.0)
	if _sway > 0.0: tilt.basis = tilt.basis * Basis(Vector3.BACK, 0.13 * _sway * sin(_t * 7.0))
	# взмах на бегу рисуется там, где он кончился
	var runs := h.act == Knight.Act.LUNGE and h._fell
	var l := h.blow(Knight.Act.LUNGE)
	if runs and not _ran and h.act_time >= l.windup + l.lasts - 0.04: _ran = true; Fx.slash(h, l.reach + 0.5, 80.0, 1.0)
	elif not runs: _ran = false
	_mark.visible = h.alive() and h.act == Knight.Act.SPIN and h.winding() and h.act_time > MARK_AT
	if not _mark.visible: return
	_mark.global_position = h.global_position + Vector3.UP * 0.06
	_mark.scale = Vector3(b.reach, 1.0, b.reach)
	_mark_mat.set_shader_parameter("ready", clampf((h.act_time - MARK_AT) / (b.windup - MARK_AT), 0.0, 1.0))
	_mark_mat.set_shader_parameter("locked", 1.0 if h.locked() else 0.0)

func reset() -> void:
	super()
	_sway = 0.0
	_ran = false
