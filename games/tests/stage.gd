extends Node
## Снимает один скилл быстро: несколько моментов на одной картинке. Нужен только разработчику.
## Запуск: tests/shoot.sh do=meteor at=0.3,0.8,1.2 [что ниже]
##   do     id скилла (новый или прежний): герой нажимает его в миг 0. hold сколько держит (0.1)
##   at     моменты съёмки в секундах от нажатия; pre=vortex:0.5 за полсекунды до этого нажать другой
##   draw   с какого мига рисовать (сам: с нажатия). Частицы живут только в нарисованных кадрах, а кадр стоит треть секунды:
##          для позднего момента, например at=6, хватит draw=4.5
##   near   метров до врага (6.5); mode 1 огненный режим, 2 ледяной; foe=1 скилл нажимает враг, а не герой
##   cam    game (как в игре), hero, foe (вблизи), side (сбоку на всю дорожку), mid (угол как в игре, но в середине кадра место между магами: mid=0.5 доля пути до врага;
##          low=0.4 камера ниже и кадр красивее); zoom для game и mid
##   map    карта из maps.gd; stand=x,z где на ней стоит герой, враг от него в сторону away (градусы, 0 вглубь)
##   lv     сила врага 1..3, school его стихия; with=sword,shield,archer,heavy кто ещё рядом с ним; fight=1 они и маг дерутся сами, fight=men только они
##   nice   1 сглаживание и тени как в игре: для картинок, которые смотрит не разработчик
##   hud=1  с экраном боя; kit=hail,ice_wall,... какие скиллы на нём стоят
##   plan   res://tests/plans/<имя>.gd: свой сценарий. Там могут быть start(stage), hero(stage, it), foe(stage, it); время в stage.t
##   out    куда положить картинку; wide ширина одного кадра (800)
const Hands := preload("res://tests/hands.gd")
var duel: Duel; var t := -1.0; var arg := {"do": "", "at": "0.5", "hold": "0.1", "near": "6.5", "mode": "0", "foe": "0", "cam": "game", "zoom": "1.0", "mid": "0.5", "low": "0", "plan": "", "out": "/tmp/shot.png", "wide": "800", "pre": "", "draw": "", "stand": "", "away": "0", "lv": "2", "school": "0", "with": "", "fight": "0", "nice": "0"}
var at: Array[float] = []; var plan: Object; var shots: Array[Image] = []; var busy := false; var live := false; var draw := -0.3; var center := Vector3.INF
func _ready() -> void:
	for s in OS.get_cmdline_user_args(): var kv := s.split("=", true, 1); arg[kv[0]] = kv[1]
	for x in (arg.at as String).split(","): at.append(float(x))
	process_mode = Node.PROCESS_MODE_ALWAYS
	seed(7); Duel.hurry = true
	if arg.plan != "": plan = (load(arg.plan) as GDScript).new()
	if arg.nice != "1":
		get_viewport().msaa_3d = Viewport.MSAA_DISABLED
		RenderingServer.directional_shadow_atlas_set_size(1024, true); get_viewport().positional_shadow_atlas_size = 1024
	# пока снимать нечего, кадры не рисуем: на машине без видеокарты каждый стоит треть секунды. Нужен --fixed-fps
	RenderingServer.render_loop_enabled = false; get_viewport().disable_3d = true
	Settings.map = arg.get("map", "arena")                 # иначе возьмёт карту прошлой съёмки
	duel = (load("res://scenes/duel.tscn") as PackedScene).instantiate(); add_child(duel)
	while not duel.menu.visible: await get_tree().process_frame
	(duel.get_node("Interface") as CanvasLayer).visible = arg.has("hud"); duel.camera.zoom = float(arg.zoom)
	var crew: Array = [{kind = "mage", level = int(arg.lv), school = int(arg.school)}]
	for k in (arg.with as String).split(",", false): crew.append({kind = k})
	Roster.list = Roster.clean(crew)
	if arg.has("kit"): Kit.slots.assign((arg.kit as String).split(","))
	duel.menu.close(); duel.start()
	while duel.state != Duel.State.FIGHT: await get_tree().physics_frame
	if arg.fight == "0": duel.squad.set_physics_process(false); duel.siege.garrison.set_physics_process(false)
	for m: Mage in ([duel.hero, duel.foe] if arg.fight != "1" else [duel.hero]):
		var b := Hands.new(); b.does = _act.bind(m); m.set_brain(b)
	if arg.stand != "": var q := (arg.stand as String).split(","); duel.hero.global_position = Vector3(float(q[0]), 0, float(q[1])); duel.hero.reset_physics_interpolation()
	var way := Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(float(arg.away)))
	duel.foe.global_position = duel.hero.global_position + way * float(arg.near) + way.cross(Vector3.UP) * 0.8; duel.foe.reset_physics_interpolation()
	for i in duel.knights.size():
		var k := duel.knights[i]; if arg.fight == "0": k.set_brain(Brain.new())
		k.global_position = duel.foe.global_position + way.cross(Vector3.UP) * 1.9 * (i / 2 + 1) * (1.0 if i % 2 == 0 else -1.0) - way * 0.6; k.reset_physics_interpolation()
		k.yaw = atan2(-way.x, -way.z)
	duel.hero.set_mode(int(arg.mode) as Mage.Mode); if arg.foe == "1": duel.foe.set_mode(int(arg.mode) as Mage.Mode)
	if plan and plan.has_method("start"): plan.start(self)
	var early := float((arg.pre as String).split(":")[1]) if arg.pre != "" else 0.0
	draw = float(arg.draw) if arg.draw != "" else minf(-0.3, -early - 0.05)
	t = -0.35 - early; live = true
func _act(it: Intent, m: Mage) -> void:
	var to: Mage = duel.foe if m == duel.hero else duel.hero
	it.aim = to.chest(); it.ground = to.global_position
	if not live: return
	if (m == duel.foe) == (arg.foe == "1"):
		if arg.pre != "": var q := (arg.pre as String).split(":"); if t >= -float(q[1]) and t < -float(q[1]) + 0.1: it.set(q[0], true)
		if arg.do != "": it.set(arg.do, t >= 0.0 and t < float(arg.hold))
	var f := "hero" if m == duel.hero else "foe"
	if plan and plan.has_method(f): plan.call(f, self, it)
func _physics_process(dt: float) -> void: if live and not busy: t += dt
## Между снимками рисуем мелко и без теней, только чтобы жили частицы; сам снимок в полном качестве, и мир на это время стоит.
func _fine(on: bool) -> void:
	get_viewport().scaling_3d_scale = 1.0 if on else 0.3
	(duel.get_node("Moon") as DirectionalLight3D).shadow_enabled = on
func _process(_dt: float) -> void:
	Engine.time_scale = 1.0
	if live and t > draw and not RenderingServer.render_loop_enabled: RenderingServer.render_loop_enabled = true; get_viewport().disable_3d = false; _fine(false)
	if arg.cam != "game": _look()
	if not live or busy or shots.size() >= at.size() or t < at[shots.size()]: return
	busy = true; get_tree().paused = true; _fine(true)
	for k in 2: await RenderingServer.frame_post_draw
	var i := get_viewport().get_texture().get_image(); i.convert(Image.FORMAT_RGB8); i.resize(int(arg.wide), int(arg.wide) * i.get_height() / i.get_width(), Image.INTERPOLATE_BILINEAR); shots.append(i)
	_fine(false); get_tree().paused = false; busy = false
	if shots.size() < at.size(): return
	var cols := mini(shots.size(), 2 if shots.size() <= 4 else 3); var rows := ceili(float(shots.size()) / cols); var w := i.get_width(); var h := i.get_height()
	var sheet := Image.create(w * cols + 4 * (cols - 1), h * rows + 4 * (rows - 1), false, Image.FORMAT_RGB8); sheet.fill(Color.WHITE)
	for k in shots.size(): sheet.blit_rect(shots[k], Rect2i(0, 0, w, h), Vector2i((k % cols) * (w + 4), (k / cols) * (h + 4)))
	sheet.save_png(arg.out); print("снято: ", arg.out, ", урона врагу ", snappedf(100.0 - duel.foe.hp, 0.1), ", мне ", snappedf(100.0 - duel.hero.hp, 0.1)); get_tree().quit()
func _look() -> void:
	duel.camera.set_process(false)
	if arg.cam == "mid":
		if not live: return
		if center == Vector3.INF: center = duel.hero.global_position.lerp(duel.foe.global_position, float(arg.mid)); center.y = 0.9
		duel.camera.look_at_from_position(center + CameraRig.OFFSET.slerp(Vector3(0, 0, CameraRig.OFFSET.length()), float(arg.low)) * float(arg.zoom), center); return
	var m: Mage = duel.foe if arg.cam == "foe" else duel.hero
	var p := m.global_position + Vector3.UP * 1.1; var f := m.facing(); var side := f.cross(Vector3.UP)
	if arg.cam == "side":
		var mid := (duel.hero.global_position + duel.foe.global_position) * 0.5 + Vector3.UP
		duel.camera.look_at_from_position(mid + side * 9.5 + Vector3.UP * 3.2, mid); return
	duel.camera.look_at_from_position(p + f * 2.8 + side * 2.2 + Vector3.UP * 0.9, p)
