extends Node3D
## Деревня общей карты отдельно от игры: разрушенная и отстроенная, с точек игровой камеры. Для проверки вида.
## xvfb-run -a godot --fixed-fps 30 --path . --resolution 960x540 res://tests/hamlet_shot.tscn -- whole=0 at=-19:0,-9:0 wide=1 out=/tmp/h
var arg := {whole = "0", at = "", out = "/tmp/h"}
func _ready() -> void:
	for s in OS.get_cmdline_user_args(): if s.contains("="): arg[s.get_slice("=", 0)] = s.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(arg.out)
	Fx.world = self
	var env := WorldEnvironment.new(); env.environment = (load("res://scenes/duel.tscn") as PackedScene).instantiate().get_node("WorldEnvironment").environment; add_child(env)
	var sun := DirectionalLight3D.new(); sun.shadow_enabled = true; add_child(sun)
	RenderingServer.directional_shadow_atlas_set_size(2048, true); get_viewport().positional_shadow_atlas_size = 1024
	var p := Mood.new(); add_child(p); p.light_up(env.environment, sun)
	var g := MeshInstance3D.new(); var q := PlaneMesh.new(); q.size = Vector2(90, 60); g.mesh = q; g.position.y = -0.05
	var m := StandardMaterial3D.new(); m.albedo_color = Color("5f7d38"); m.roughness = 1.0; g.material_override = m; add_child(g)
	var t0 := Time.get_ticks_msec()
	var h := Hamlet.new(); h.whole = arg.whole == "1"; add_child(h)
	print("готов за %d мс" % (Time.get_ticks_msec() - t0))
	var cam := Camera3D.new(); cam.fov = 42.0; add_child(cam); cam.make_current()
	if arg.has("wide"):
		cam.fov = 50.0; cam.look_at_from_position(Vector3(0, 27, 25), Vector3(0, 0, 0.5)); await _snap("wide")
		cam.fov = 42.0
	for s: String in str(arg.at).split(",", false):
		var at := Vector3(float(s.get_slice(":", 0)), 0.9, float(s.get_slice(":", 1)) + 1.0)
		cam.look_at_from_position(at + CameraRig.OFFSET, at); await _snap("at_" + s.replace(":", "_"))
	get_tree().quit()
func _snap(n: String) -> void:
	for i in 5: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [arg.out, "whole" if arg.whole == "1" else "ruin", n]); print("снято ", n)
class Mood extends Place:
	func mood() -> Dictionary: return OpenWorld.OUTSIDE
