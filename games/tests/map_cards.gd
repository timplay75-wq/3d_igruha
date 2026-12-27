extends Node3D
## Снимает картинки карт для меню: assets/maps/<id>.jpg. Запускать, когда карта заметно поменялась (нужен экран):
## godot --path . --resolution 1212x492 res://tests/map_cards.tscn -- window [ids=forge,crypt] [out=/tmp/cards]

const TILT := 50.0                    ## градусов вниз
const FOV := 26.0

func _ready() -> void:
	var ids := PackedStringArray(Maps.LIST.keys())
	var out := ProjectSettings.globalize_path("res://assets/maps")
	for s in OS.get_cmdline_user_args():
		if s.begins_with("ids="): ids = s.substr(4).split(",")
		elif s.begins_with("out="): out = s.substr(4)
	DirAccess.make_dir_recursive_absolute(out)
	get_viewport().msaa_3d = Viewport.MSAA_DISABLED
	RenderingServer.directional_shadow_atlas_set_size(2048, true)
	var duel := (load("res://scenes/duel.tscn") as PackedScene).instantiate()
	var env := duel.get_node("WorldEnvironment") as WorldEnvironment
	var moon := duel.get_node("Moon") as DirectionalLight3D
	for n: Node in [env, moon]:
		duel.remove_child(n)
		n.owner = null
		add_child(n)
	duel.free()
	var fx := Node3D.new()
	add_child(fx)
	Fx.world = fx
	var cam := Camera3D.new()
	cam.fov = FOV
	cam.far = 200.0
	add_child(cam)
	cam.make_current()
	for id in ids:
		var place := Maps.build(id)
		add_child(place)
		place.light_up(env.environment, moon)
		env.environment.fog_density = 0.0                 # издалека туман съел бы всю карту
		env.environment.tonemap_exposure = 1.7            # картинка маленькая, поэтому светлее, чем в бою
		place.restart()
		place.open_up(true)
		_frame(cam, place.bounds())
		for i in 40: await get_tree().physics_frame       # ловушки успевают выехать
		for i in 3: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var pic := get_viewport().get_texture().get_image()
		pic.resize(606, 246, Image.INTERPOLATE_LANCZOS)
		pic.save_jpg("%s/%s.jpg" % [out, id], 0.86)
		place.queue_free()
		await get_tree().process_frame
	get_tree().quit()

## Отодвигает камеру ровно настолько, чтобы карта заняла картинку целиком. На длинную смотрит сбоку.
func _frame(cam: Camera3D, box: Rect2) -> void:
	var turn := PI / 2 if box.size.y > box.size.x * 1.3 else 0.0
	var back := Vector3(0, sin(deg_to_rad(TILT)), cos(deg_to_rad(TILT))).rotated(Vector3.UP, turn)
	var right := Vector3.RIGHT.rotated(Vector3.UP, turn)
	var above := back.cross(right)
	var c := Vector3(box.get_center().x, 0, box.get_center().y)
	var size := Vector2(get_viewport().get_visible_rect().size)
	var tall := tan(deg_to_rad(FOV * 0.5))
	var far := 0.0
	for x: float in [box.position.x, box.end.x]:
		for z: float in [box.position.y, box.end.y]:
			var p := Vector3(x, 0, z) - c
			far = maxf(far, p.dot(back) + maxf(absf(p.dot(above)) / tall, absf(p.dot(right)) / (tall * size.x / size.y)))
	cam.look_at_from_position(c + back * far * 0.92, c)
