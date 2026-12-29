class_name GoblinArcherVisual
extends ArcherVisual
## Гоблин с луком: стреляет теми же движениями, что лучник, но сутулится и стоит на полусогнутых.

const STOOP := 0.20
const BENT := 0.12

var sit: SitPose

func _put_model(scene: PackedScene) -> void:
	super(scene)
	sit = SitPose.new()
	skel.add_child(sit)
	skel.move_child(sit, pose.get_index())

func _ready() -> void:
	super()
	for p in parts: if p.name in GoblinVisual.ITEMS: p.visible = p.name == "Bow"

func _skin_mat() -> ShaderMaterial: return Fx.mat(SH_BODY, {rim_color = Color(0.72, 0.86, 0.46), rim = 0.30, lift = 1.40, dissolve_color = Color(0.6, 1.0, 0.45), energy = 0.8})

func _ready_pose() -> Frame_:
	var f := super()
	if who and (who as GoblinArcher).seated > 0.5: return Frame_.new(0.0, Vector3(-0.20, 0.86 + 0.02 * sin(_t * 1.9), 0.46), Vector3.BACK, 0.0, 0.30, Vector3(0.26, 0.80, 0.40), 0.0)
	f.bend += STOOP
	f.low += BENT
	return f

func _frames(a: Knight.Act) -> Array[Frame_]:
	var out := super(a)
	for i in out.size() - 1: out[i].low += BENT * 0.8; out[i].bend += 0.05
	return out

func _process(dt: float) -> void:
	super(dt)
	sit.sit = (knight as GoblinArcher).seated if knight.alive() else 0.0
	tilt.position.y += _low
	pose.sink = _low
