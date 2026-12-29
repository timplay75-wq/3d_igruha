class_name HeroStage
extends SubViewportContainer
## Герой на подставке для страниц меню: второй экземпляр, только для картинки. Его крутят мышью.

const TURN := 0.011                   ## радиан на точку экрана
const FRONT := 0.35

var hero: Mage
var _turning := false
var _idle := 0.0                      ## сколько героя не трогали

func _init() -> void:
	stretch = true
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	mouse_default_cursor_shape = Control.CURSOR_DRAG
	gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT: _turning = e.pressed
		elif e is InputEventMouseMotion and _turning: hero.yaw += e.relative.x * TURN; _idle = 0.0)
	var view := SubViewport.new()
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_4X
	view.handle_input_locally = false
	add_child(view)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.045, 0.06, 0.09)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.63, 0.80)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_hdr_threshold = 1.1
	var world := WorldEnvironment.new()
	world.environment = env
	view.add_child(world)
	for q: Array in [[Vector3(-32, 34, 0), Color(1.0, 0.94, 0.86), 1.15, true], [Vector3(-18, -140, 0), Color(0.45, 0.65, 1.0), 1.1, false]]:
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = q[0]
		sun.light_color = q[1]
		sun.light_energy = q[2]
		sun.shadow_enabled = q[3]
		view.add_child(sun)
	var floor_ := MeshInstance3D.new()
	var disk := CylinderMesh.new()
	disk.top_radius = 0.78
	disk.bottom_radius = 0.83
	disk.height = 0.10
	disk.radial_segments = 48
	floor_.mesh = disk
	floor_.position.y = -0.05
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.20, 0.24, 0.31)
	stone.roughness = 0.95
	floor_.material_override = stone
	view.add_child(floor_)
	hero = (load("res://scenes/mage_hero.tscn") as PackedScene).instantiate()
	hero.get_node("Sound").free()
	hero.yaw = FRONT
	hero.ready.connect(func() -> void:                                # на поле боя его нет, и ходить ему незачем
		hero.remove_from_group("fighters")
		hero.set_physics_process(false))
	view.add_child(hero)
	var cam := Camera3D.new()
	cam.fov = 30.0
	view.add_child(cam)
	cam.look_at_from_position(Vector3(0, 1.35, 4.35), Vector3(0, 0.96, 0))

func _process(dt: float) -> void:
	# постоял, и медленно поворачивается обратно лицом
	_idle += dt
	if not _turning and _idle > 4.0: hero.yaw = lerp_angle(hero.yaw, FRONT, 1.0 - exp(-1.5 * dt))
