class_name AimLine
extends MeshInstance3D
## Линия выстрела на земле перед стрелком: туда и полетит. Вешается на картинку бойца и поворачивается вместе с ним.

var _mat: ShaderMaterial

func _init() -> void:
	mesh = FoeFx.aim_mesh()
	_mat = Fx.mat(FoeFx.SH_AIM)
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 30.0
	visible = false

## since: с какого мига замаха видна. aside: на сколько градусов в сторону. thick: во сколько раз толще обычной.
func aim(k: Knight, since: float, aside := 0.0, thick := 1.0) -> void:
	visible = k.alive() and k.aiming() and k.winding() and k.act_time > since
	if not visible: return
	var turn := deg_to_rad(aside)
	var far := Combat.free_distance(k, k.chest(), k.facing().rotated(Vector3.UP, turn), Balance.ARROW_RANGE) - 0.7
	var lock := 1.0 if k.locked() else 0.0
	basis = Basis(Vector3.UP, turn) * Basis.from_scale(Vector3(lerpf(0.055, 0.10, lock) * thick, 1.0, maxf(far, 0.1)))
	position = Vector3(0, Balance.CHEST, 0) + Basis(Vector3.UP, turn) * Vector3(0, 0, 0.7)
	_mat.set_shader_parameter("ready", clampf((k.act_time - since) / (k.blow(k.act).windup - since), 0.0, 1.0))
	_mat.set_shader_parameter("locked", lock)
	_mat.set_shader_parameter("long", far)
