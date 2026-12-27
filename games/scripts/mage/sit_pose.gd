class_name SitPose
extends SkeletonModifier3D
## Сидит на стуле: таз опущен и чуть назад, бёдра вперёд, голени отвесно, ступни под коленями.
## Ставится перед CastPose: руки потом сами лягут на стол от опущенных плеч.

const DROP := 0.36                    ## на сколько ниже таз
const BACK := 0.13
const THIGH := 82.0                   ## на сколько градусов бёдра подняты вперёд

var sit := 0.0                        ## 0 стоит, 1 сидит

func _process_modification_with_delta(_delta: float) -> void:
	if sit < 0.002: return
	var s := get_skeleton()
	var k := smoothstep(0.0, 1.0, sit)
	var body := CastPose._bone(s, "Body")
	var g := s.get_bone_global_pose(body)
	g.origin += Vector3(0, -DROP, -BACK) * k
	s.set_bone_global_pose(body, g)
	for side: String in [".L", ".R"]:
		var thigh := CastPose._bone(s, "UpperLeg" + side)
		var shin := CastPose._bone(s, "LowerLeg" + side)
		var foot := CastPose._bone(s, "Foot" + side)
		var out := 1.0 if side == ".L" else -1.0
		CastPose.put(s, thigh, Basis(Vector3.UP, out * 0.16 * k) * Basis(Vector3.RIGHT, -deg_to_rad(THIGH) * k))
		# голень отвесно, как стояла, а ступня ровно под ней
		var up := s.get_bone_global_rest(shin)
		var at := s.get_bone_global_pose(shin)
		at.basis = Basis(at.basis.orthonormalized().get_rotation_quaternion().slerp(up.basis.orthonormalized().get_rotation_quaternion(), k))
		s.set_bone_global_pose(shin, at)
		var was := s.get_bone_global_pose(foot)
		var under := Transform3D(at.basis, at.origin) * (Transform3D(up.basis.orthonormalized(), up.origin).affine_inverse() * s.get_bone_global_rest(foot))
		s.set_bone_global_pose(foot, was.interpolate_with(Transform3D(s.get_bone_global_rest(foot).basis, under.origin), k))
