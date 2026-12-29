class_name StoneGoblinVisual
extends GoblinVisual
## Гоблин с камнями: лезет в мешок на правом бедре, достаёт камень, замахивается из-за головы и кидает.

const TAKES := 0.26                   ## к этому мигу рука в мешке, дальше камень виден в кулаке

var _stone: MeshInstance3D

func _ready() -> void:
	super()
	_carry("Pouch")
	_stone = FoeFx.stone_model()
	_stone.visible = false
	tilt.add_child(_stone)
	(knight as StoneGoblin).loosed.connect(func(p: Arrow) -> void: FoeFx.stone(p, (knight as StoneGoblin).aims_at()))

func _flight() -> float: return -1.0

## Руки пустые, правая у мешка: придерживает его на бегу.
func _ready_pose() -> Frame_:
	var go := clampf(who.velocity.length() / Balance.SPEED, 0.0, 1.0) if who and who.alive() else 0.0
	# у костра греет руки
	if who and (who as StoneGoblin).seated > 0.5: return Frame_.new(0.0, Vector3(-0.20, 0.86 + 0.02 * sin(_t * 1.9), 0.46), Vector3(0.1, 0.5, 0.8), 0.0, 0.30, Vector3(0.20, 0.86 + 0.02 * sin(_t * 1.9 + 1.0), 0.46), 0.0)
	return Frame_.new(0.0, Vector3(-0.40, 1.02 + 0.03 * sin(_t * 4.2), 0.22), Vector3(-0.2, 0.3, 0.9), -0.10, 0.34 + 0.08 * go, Vector3(0.40, 1.02 + 0.04 * sin(_t * 4.2 + 1.5), 0.28 - 0.10 * go), 0.16)

func _frames(a: Knight.Act) -> Array[Frame_]:
	if a != Knight.Act.STONE: return super(a)
	var b := knight.blow(a)
	var w: float = b.windup
	return [
		Frame_.new(TAKES * 0.7, Vector3(-0.27, 1.14, 0.17), Vector3(0.1, -0.9, 0.2), -0.05, 0.30, Vector3(0.34, 1.02, 0.30), 0.18),
		Frame_.new(TAKES, Vector3(-0.23, 1.05, 0.12), Vector3(0.1, -0.95, 0.1), 0.05, 0.34, Vector3(0.30, 1.04, 0.32), 0.20),
		Frame_.new(w * 0.52, Vector3(-0.42, 1.34, 0.14), Vector3(-0.3, 0.6, 0.3), -0.45, 0.10, Vector3(0.22, 1.30, 0.42), 0.14),
		Frame_.new(w * 0.80, Vector3(-0.44, 1.66, -0.22), Vector3(-0.2, 0.7, -0.6), -0.95, -0.14, Vector3(0.12, 1.46, 0.50), 0.12),
		Frame_.new(w - 0.05, Vector3(-0.42, 1.68, -0.26), Vector3(-0.2, 0.7, -0.7), -1.05, -0.18, Vector3(0.12, 1.48, 0.50), 0.12),
		Frame_.new(w, Vector3(-0.26, 1.72, 0.34), Vector3(0.0, 0.6, 0.8), 0.05, 0.20, Vector3(0.36, 1.20, 0.20), 0.08),
		Frame_.new(w + 0.08, Vector3(0.02, 1.18, 0.56), Vector3(0.3, -0.5, 0.8), 0.65, 0.52, Vector3(0.44, 1.10, -0.10), 0.20),
		Frame_.new(w + 0.20, Vector3(0.10, 1.02, 0.44), Vector3(0.4, -0.7, 0.5), 0.70, 0.54, Vector3(0.44, 1.10, -0.14), 0.22),
		_home(b.time)]

func _glint_at() -> Vector3: return tilt.global_transform * (pose.right.hand + Vector3(0, 0.12, 0))

func _process(dt: float) -> void:
	super(dt)
	_stone.visible = knight.alive() and knight.act == Knight.Act.STONE and knight.winding() and knight.act_time > TAKES
	if _stone.visible: _stone.position = pose.right.hand + pose.right.dir.normalized() * 0.11 + Vector3(0, 0.02, 0)
