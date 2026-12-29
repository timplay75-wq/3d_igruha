class_name HammerVisual
extends HeavyVisual
## Молотобоец: молот несёт двумя руками перед собой, широкий размах тоже с двух рук. Перед ударом в землю под ним заполняется круг: отсюда и пойдёт волна.

const MARK_AT := 0.25                 ## с этого мига замаха виден круг

const CARRY := 0.46                   ## на столько выше правой держит левая рука, когда не бьёт

var _mark := MeshInstance3D.new()
var _mark_mat: ShaderMaterial

func _ready() -> void:
	super()
	long = 1.20
	_mark.mesh = Fx.shared("plane2", func() -> PlaneMesh: var q := PlaneMesh.new(); q.size = Vector2(2, 2); return q)
	_mark_mat = Fx.mat(FoeFx.SH_QUAKE)
	_mark.material_override = _mark_mat
	_mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mark.visible = false
	add_child(_mark)
	var k := knight as HammerKnight
	k.quaked.connect(FoeFx.quake)
	k.swatted.connect(FoeFx.swat)

func _skin_mat() -> ShaderMaterial: return Fx.mat(SH_BODY, {rim_color = Color(0.95, 0.66, 0.42), rim = 0.30, lift = 1.5, dissolve_color = Color(1.0, 0.55, 0.25), energy = 0.8})

func _process(dt: float) -> void:
	super(dt)
	_mark.visible = knight.alive() and knight.act == Knight.Act.CHOP and knight.winding() and knight.act_time > MARK_AT
	if not _mark.visible: return
	var w: float = knight.blow(knight.act).windup
	_mark.global_position = (knight as HammerKnight).quake_at() + Vector3.UP * 0.06
	_mark.scale = Vector3(Balance.QUAKE_RADIUS, 1.0, Balance.QUAKE_RADIUS)
	_mark_mat.set_shader_parameter("ready", clampf((knight.act_time - MARK_AT) / (w - MARK_AT), 0.0, 1.0))
	_mark_mat.set_shader_parameter("locked", 1.0 if knight.locked() else 0.0)

func _on_fell(a: Knight.Act) -> void:
	if a == Knight.Act.CHOP: Fx.chop(knight, Balance.QUAKE_AHEAD + 0.35, knight.blow(a).lasts * 0.5)
	else: super(a)

## Идёт или стоит: молот наискось перед грудью, правая у конца рукояти, левая ближе к бойку.
func _ready_pose() -> Frame_:
	var go := clampf(who.velocity.length() / Balance.SPEED, 0.0, 1.0) if who and who.alive() else 0.0
	var hand := Vector3(-0.25, 0.94 + 0.012 * sin(_t * 1.8), 0.27)
	var shaft := Vector3(0.62, 0.70, 0.24 - 0.10 * go).normalized()
	return Frame_.new(0.0, hand, shaft, -0.06, 0.06 + 0.06 * go, hand + shaft * CARRY)

func _arms(dt: float) -> void:
	super(dt)
	if knight.striking() or knight.act == Knight.Act.STAGGER or not knight.alive(): return
	var l := pose.left
	l.pos = _now.hand + _now.blade * CARRY
	_hold(l, _now.blade, l.pos - Vector3(0.153, 1.43, 0.06).rotated(Vector3.UP, pose.twist))
	l.curl = 0.92
