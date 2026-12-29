class_name GoblinShamanVisual
extends MageVisual
## Шаман: сутулый гоблин в чужой мантии, в правой руке палка с камнем. Камень и кайма светят, пока есть мана.

const STOOP := 0.20                   ## наклон спины, радианы
const LOW := 0.10                     ## на сколько присел, метры

var _bowed := 0.0

func _put_model(scene: PackedScene) -> void:
	super(scene)
	_right = "staff"
	_hand = -1.0

func _skin_mat() -> ShaderMaterial: return Fx.mat(SH_BODY, {mana_color = Color(1.0, 0.42, 0.10), rim_color = Color(0.72, 0.86, 0.46), rim = 0.32, lift = 1.40, dissolve_color = Color(0.6, 1.0, 0.45)})

## Он всегда в одном и том же.
func dress(_l: AILevel) -> void: pass

func _arms(dt: float) -> void:
	pose.bend -= STOOP * _bowed
	pose.nod += STOOP * 0.5 * _bowed
	pose.sink -= LOW * _bowed
	super(dt)
	_bowed = move_toward(_bowed, 0.0 if mage.act in [Mage.Act.DEAD, Mage.Act.STAGGER] or mage.seated > 0.0 or acted.is_valid() else 1.0, dt * 6.0)
	pose.bend += STOOP * _bowed
	pose.nod -= STOOP * 0.5 * _bowed
	pose.sink += LOW * _bowed
