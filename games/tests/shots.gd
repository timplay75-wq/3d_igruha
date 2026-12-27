extends Node
## Снимки для показа: каждый враг крупно, его удары, стрелы против магии, бои группой. Нужен только разработчику.
## godot --fixed-fps 30 --path . res://tests/shots.tscn -- window out=/tmp/shots only=row,meet
class Acts extends Brain:
	var f: Callable
	func think(it: Intent, _dt: float) -> void: f.call(it)

const ALL := ["poster", "row", "row_back", "archer", "archer_aim", "shield", "shield_guard", "heavy", "heavy_up", "aim", "aim_white", "fly", "meet", "burn", "gust", "vortex", "block", "flame", "open", "bash", "chop", "swing", "steady", "brawl_1", "brawl_2", "brawl_3", "bows_1", "bows_2", "wall_1", "wall_2"]
const DRAFT := 0.3                    ## пока миг снимка не настал, рисуем во столько раз мельче
const TICK := 1.0 / 120.0

var out := "/tmp/shots"
var only: Array[String] = []
var duel: Duel
var hero: Mage
var men: Array[Knight] = []
var t := 0.0
var ripe := false                     ## миг настал
var draft := false                    ## всё мельче и быстрее: проверить, что в кадре

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for s in OS.get_cmdline_user_args():
		var kv := s.split("=")
		match kv[0]:
			"out": out = kv[1]
			"only": only.assign(Array(kv[1].split(",")))
			"draft": draft = kv[1] == "1"
	seed(7)
	DirAccess.make_dir_recursive_absolute(out)
	duel = (load("res://scenes/duel.tscn") as PackedScene).instantiate()
	get_viewport().scaling_3d_scale = DRAFT
	_shade(false)
	add_child(duel)
	while not duel.menu.visible: await get_tree().process_frame
	duel.menu.close()
	duel.pack = 0
	duel.start(1)
	duel._go()
	hero = duel.hero
	duel.foe.appear(false)
	duel.level = 0
	# огонь, которым игра при запуске готовила видеокарту, ещё не догорел
	for p: GPUParticles3D in hero.find_children("*", "GPUParticles3D", true, false): p.restart(); p.emitting = false
	print("готов за ", Time.get_ticks_msec() / 1000)
	for n: String in ALL if only.is_empty() else only: await _shoot(n)
	get_tree().quit()

# ------------------------------------------------------------ расстановка
## who: [вид, где стоит, что делает]. Без «что делает» стоит и смотрит на героя.
func _stage(at: Vector3, look: Vector3, does: Callable, who: Array) -> void:
	duel.knights = []
	duel.band = 0
	for k in men:
		for d: Dictionary in [duel.hud._hp_old, duel.hud._hp_wait, duel.hud._shaken]: d.erase(k)
		k.queue_free()
	men.clear()
	for g: String in ["projectiles", "pillars", "vortexes", "rifts"]: for x in get_tree().get_nodes_in_group(g): x.queue_free()
	Fx.clear()
	duel.said.emit("", "", 0.0)
	hero.reset(at, look)
	hero.visual().reset()
	hero.control = true
	hero.visible = true
	var b := Acts.new()
	b.f = does if does.is_valid() else func(it: Intent) -> void: it.aim = look + Vector3.UP * Balance.CHEST
	hero.set_brain(b)
	for w: Array in who:
		var k := Foes.make(w[0])
		duel.add_child(k)
		var kb := Acts.new()
		var act: Callable = w[2] if w.size() > 2 else Callable()
		kb.f = func(it: Intent) -> void: it.aim = hero.chest(); if act.is_valid(): act.call(it, k)
		k.set_brain(kb)
		k.reset(w[1], at)
		k.visual().reset()
		k.control = true
		men.append(k)

func _now() -> void: ripe = true
func _on(s: Signal, args := 0) -> void: s.connect((func() -> void: _now()) if args == 0 else _now.unbind(args), CONNECT_ONE_SHOT)
## Стрела этого лучника: дождаться, что с ней станет.
func _arrow(does: Callable) -> void: (men[0] as Archer).loosed.connect(does, CONNECT_ONE_SHOT)

## Камера сбоку от того, кого снимаем: turn от его лица, градусы.
func _near(m: Node3D, yaw: float, turn: float, far: float, up: float, to := 1.05, fov := 34.0) -> Dictionary:
	var way := Vector3(sin(yaw + deg_to_rad(turn)), 0, cos(yaw + deg_to_rad(turn)))
	return {eye = m.global_position + way * far + Vector3.UP * up, to = m.global_position + Vector3.UP * to, fov = fov}

# ------------------------------------------------------------ снимок
func _shoot(n: String) -> void:
	var view := get_viewport()
	var ui := duel.get_node("Interface") as CanvasLayer
	t = 0.0
	ripe = false
	# до самого мига двор не рисуем вовсе, потом мелко, и только сам снимок в полном качестве: видеокарты на сборочной машине нет
	view.scaling_3d_scale = DRAFT
	_shade(false)
	var s: Dictionary = call("_" + n)
	ui.visible = s.get("ui", false)
	duel.camera.set_process(not s.has("eye"))
	duel.camera.zoom = s.get("zoom", 0.8)
	var left: float = s.get("after", 0.0)
	while left > 0.0 or not ripe:
		var drawn: bool = t >= s.get("draw", 0.0)
		view.disable_3d = not drawn
		await get_tree().physics_frame
		t += TICK
		if s.has("at") and t >= s.at: ripe = true
		if ripe: left -= TICK
		if s.has("eye"):
			duel.camera.fov = s.fov
			duel.camera.look_at_from_position(s.eye, s.to)
		if t > 25.0: print(n, ": не дождался"); break
	var was := Time.get_ticks_msec()
	view.disable_3d = false
	get_tree().paused = true
	view.scaling_3d_scale = 0.5 if draft else 1.0
	_shade(true)
	for i in 2: await RenderingServer.frame_post_draw
	view.get_texture().get_image().save_png("%s/%s.png" % [out, n])
	print("снято ", n, " на ", snappedf(t, 0.01), ", часы ", was / 1000, " и ", Time.get_ticks_msec() / 1000)
	get_tree().paused = false

## Тени рисуем только на самом снимке: без видеокарты они дороже всего остального.
func _shade(on: bool) -> void: (duel.get_node("Moon") as DirectionalLight3D).shadow_enabled = on

# ------------------------------------------------------------ что снимаем
func _family(yaw_to: Vector3) -> void:
	_stage(yaw_to, Vector3.ZERO, Callable(), [["archer", Vector3(-2.55, 0, 0.1)], ["sword", Vector3(-0.95, 0, -0.1)], ["shield", Vector3(0.75, 0, 0.1)], ["heavy", Vector3(2.65, 0, -0.1)]])
	hero.visible = false
func _row() -> Dictionary:
	_family(Vector3(0, 0, 14))
	return {at = 0.7, draw = 0.7, eye = Vector3(0, 1.75, 7.4), to = Vector3(0, 1.02, 0), fov = 36.0}
func _row_back() -> Dictionary:
	_family(Vector3(0, 0, -14))
	return {at = 0.7, draw = 0.7, eye = Vector3(0, 1.75, 7.4), to = Vector3(0, 1.02, 0), fov = 36.0}
func _alone(kind: String, does := Callable()) -> void:
	_stage(Vector3(0.6, 0, 12), Vector3.ZERO, Callable(), [[kind, Vector3.ZERO, does]])
	hero.visible = false
func _archer() -> Dictionary: _alone("archer"); return {at = 0.7, draw = 0.7}.merged(_near(men[0], men[0].yaw, 22.0, 3.9, 1.45))
func _shield() -> Dictionary: _alone("shield"); return {at = 0.7, draw = 0.7}.merged(_near(men[0], men[0].yaw, -38.0, 3.9, 1.45))
func _heavy() -> Dictionary: _alone("heavy"); return {at = 0.7, draw = 0.7}.merged(_near(men[0], men[0].yaw, 20.0, 4.5, 1.45, 1.2))
func _archer_aim() -> Dictionary: _alone("archer", func(it: Intent, _k: Knight) -> void: it.shot = t > 0.1); return {at = 0.95, draw = 0.6}.merged(_near(men[0], men[0].yaw, -48.0, 4.1, 1.5, 1.22, 36.0))
func _shield_guard() -> Dictionary: _alone("shield"); return {at = 0.7, draw = 0.7}.merged(_near(men[0], men[0].yaw, 16.0, 3.4, 0.7, 1.2))
func _heavy_up() -> Dictionary: _alone("heavy", func(it: Intent, _k: Knight) -> void: it.chop = t > 0.05); return {at = 0.93, draw = 0.7}.merged(_near(men[0], men[0].yaw, -62.0, 5.2, 0.8, 1.5, 38.0))

const BOW_AT := Vector3(-2.6, 0, -2.6)
func _shot_at(from: Vector3, does: Callable, delay := 0.05) -> void:
	_stage(Vector3(0.6, 0, 3.2), from, does, [["archer", from, func(it: Intent, _k: Knight) -> void: it.shot = t > delay and t < delay + 0.1]])
## Сверху из-за спины героя: видно и его, и лучника, и стрелу между ними.
func _over() -> Dictionary:
	var mid := (hero.global_position + men[0].global_position) * 0.5
	return {eye = mid + Vector3(1.8, 4.3, 6.9), to = mid + Vector3(0, 0.7, 0.3), fov = 40.0}
func _aim() -> Dictionary: _shot_at(BOW_AT, Callable()); return {at = 0.60, draw = 0.3, zoom = 1.0}
func _aim_white() -> Dictionary: _shot_at(BOW_AT, Callable()); return {at = 1.07, draw = 0.8, zoom = 1.0}
func _fly() -> Dictionary: _shot_at(BOW_AT, Callable()); _on(men[0].blow_fell, 1); return {after = 0.10, draw = 0.9}.merged(_over())
func _meet() -> Dictionary:
	_shot_at(BOW_AT, func(it: Intent) -> void: it.aim = men[0].chest(); it.bolt = t > 1.0 and t < 1.12)
	_arrow(func(p: Arrow) -> void: _on(p.burst, 3))
	return {after = 0.035, draw = 0.9}.merged(_over())
func _burn() -> Dictionary:
	_shot_at(BOW_AT, func(it: Intent) -> void: it.aim = men[0].chest(); it.flame = t > 0.6)
	_arrow(func(p: Arrow) -> void: _on(p.burst, 3))
	return {after = 0.05, draw = 0.6}.merged(_over())
func _gust() -> Dictionary:
	_shot_at(BOW_AT, func(it: Intent) -> void: it.aim = men[0].chest(); it.gust = t > 1.14 and t < 1.2)
	_arrow(func(p: Arrow) -> void: _on(p.turned))
	return {after = 0.10, draw = 0.8}.merged(_over())
func _vortex() -> Dictionary:
	_shot_at(BOW_AT, Callable())
	var v := Vortex.spawn(hero, Vector3.FORWARD)
	v.vel = Vector3.ZERO
	v.global_position = Vector3(-1.1, 0, -0.1)
	v.reset_physics_interpolation()
	Fx.vortex(v)
	_arrow(func(p: Arrow) -> void: _on(p.burst, 3))
	return {after = 0.05, draw = 0.6}.merged(_over())

func _duel_with(kind: String, far: float, hero_does: Callable, does := Callable()) -> void:
	_stage(Vector3(0.8, 0, 3.2), Vector3(0, 0, 3.2 - far), hero_does, [[kind, Vector3(0, 0, 3.2 - far), does]])
func _side(far: float, up := 1.7) -> Dictionary:
	var mid := (hero.global_position + men[0].global_position) * 0.5
	return {eye = mid + Vector3(far, up, far * 0.45), to = mid + Vector3.UP * 1.05, fov = 36.0}
func _block() -> Dictionary:
	_duel_with("shield", 4.2, func(it: Intent) -> void: it.aim = men[0].chest(); it.bolt = t > 0.1)
	_on((men[0] as ShieldKnight).blocked, 1)
	return {after = 0.03}.merged(_side(4.6))
func _flame() -> Dictionary:
	_duel_with("shield", 3.4, func(it: Intent) -> void: it.aim = men[0].chest(); it.flame = t > 0.1)
	return {at = 0.95, draw = 0.1}.merged(_side(4.6))
func _open() -> Dictionary:
	_duel_with("shield", 4.4, func(it: Intent) -> void: it.aim = men[0].chest(); it.fireball = t > 0.2 and t < 1.9)
	_on((men[0] as ShieldKnight).opened, 1)
	return {after = 0.50, draw = 1.6}.merged(_side(5.4))
func _bash() -> Dictionary:
	_duel_with("shield", 1.9, Callable(), func(it: Intent, _k: Knight) -> void: it.bash = t > 0.05 and t < 0.2)
	_on(men[0].blow_landed, 2)
	return {after = 0.09, draw = 0.2}.merged(_side(4.2))
func _chop() -> Dictionary:
	_duel_with("heavy", 2.5, Callable(), func(it: Intent, _k: Knight) -> void: it.chop = t > 0.05 and t < 0.2)
	_on(men[0].blow_landed, 2)
	return {after = 0.09, draw = 0.9}.merged(_side(5.0))
func _swing() -> Dictionary:
	_duel_with("heavy", 2.4, Callable(), func(it: Intent, _k: Knight) -> void: it.swing = t > 0.05 and t < 0.2)
	_on(men[0].blow_landed, 2)
	return {after = 0.08, draw = 0.35}.merged(_side(5.0))
func _steady() -> Dictionary:
	_duel_with("heavy", 3.4, func(it: Intent) -> void: it.aim = men[0].chest(); it.bolt = t > 0.1, func(it: Intent, k: Knight) -> void: it.move = Vector2(0, 1); it.swing = k.global_position.distance_to(hero.global_position) < 2.9)
	men[0].hurt.connect(func(_h: Hit, _d: float) -> void: if men[0].winding() and men[0].act_time > 0.3: _now())
	return {after = 0.03}.merged(_side(5.0))

# ------------------------------------------------------------ бои: враги и герой дерутся сами
func _fight(who: Array, at: float, seed_ := 7) -> Dictionary:
	seed(seed_)
	var list := []
	for i in who.size(): list.append([who[i], Squad.start_at(i, who.size(), Vector3(0, 0, 4.0), 9.6 if who[i] == "archer" else 7.6)])
	_stage(Vector3(0, 0, 4.0), Vector3.ZERO, Callable(), list)
	var g := CrowdBot.new()
	hero.set_brain(g)
	g.covers = duel.arena.covers
	var all: Array[Fighter] = []
	for i in men.size():
		var b: KnightBrain = ArcherBrain.new() if who[i] == "archer" else KnightBrain.new()
		men[i].set_brain(b)
		b.covers = duel.arena.covers
		b.view = duel.camera.outside
		all.append(men[i])
		for d: Dictionary in [duel.hud._hp_old, duel.hud._hp_wait, duel.hud._shaken]: d[men[i]] = men[i].hp if d == duel.hud._hp_old else 0.0
	g.foes = all
	duel.knights = men.duplicate()
	duel.band = men.size()
	duel.squad.gather(men, hero, null)
	return {at = at, draw = at - 0.45, ui = true, zoom = 0.85}
func _brawl_1() -> Dictionary: return _fight(["archer", "shield", "heavy", "sword"], 2.6)
func _brawl_2() -> Dictionary: return _fight(["archer", "shield", "heavy", "sword"], 5.2)
func _brawl_3() -> Dictionary: return _fight(["sword", "heavy", "shield", "archer"], 3.8, 21)
func _bows_1() -> Dictionary: return _fight(["archer", "sword", "sword", "archer"], 2.9)
func _bows_2() -> Dictionary: return _fight(["archer", "archer", "shield", "shield"], 4.4, 11)
func _wall_1() -> Dictionary: return _fight(["shield", "shield", "heavy", "archer"], 3.2, 5)
func _wall_2() -> Dictionary: return _fight(["heavy", "heavy", "shield", "archer"], 4.0, 9)

## Все против героя, камера у него за плечом.
func _poster() -> Dictionary:
	_stage(Vector3(-0.6, 0, 4.6), Vector3(0.4, 0, -1), func(it: Intent) -> void: it.aim = Vector3(0.6, 1.15, 0.0); it.fireball = t > 0.15, [
		["heavy", Vector3(1.0, 0, 0.4), func(it: Intent, _k: Knight) -> void: it.chop = t > 0.25],
		["shield", Vector3(-0.55, 0, 1.0)],
		["sword", Vector3(3.0, 0, 1.0), func(it: Intent, _k: Knight) -> void: it.swing = t > 0.78],
		["archer", Vector3(2.05, 0, -3.0), func(it: Intent, _k: Knight) -> void: it.shot = t > 0.45]])
	return {at = 1.08, draw = 0.5, eye = Vector3(2.2, 2.3, 8.2), to = Vector3(0.2, 1.0, 0.0), fov = 44.0}
