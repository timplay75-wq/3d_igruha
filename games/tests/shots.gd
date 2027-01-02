extends Node
## Снимки для показа: каждый враг крупно, его удары, стрелы против магии, бои группой и бой на любой карте. Нужен только разработчику.
## godot --fixed-fps 30 --path . res://tests/shots.tscn -- window out=/tmp/shots only=row,meet
## Бой на карте, снимки через столько секунд: only=forge:mage/heavy/archer/archer at=2,3.5,5
## Сразу в гуще: only=forge@3;-2:mage/heavy, герой стоит в точке (3, -2), враги уже рядом
class Acts extends Brain:
	var f: Callable
	func think(it: Intent, _dt: float) -> void: f.call(it)

const ALL := ["poster", "row", "row_back", "archer", "archer_aim", "shield", "shield_guard", "heavy", "heavy_up", "aim", "aim_white", "fly", "meet", "burn", "gust", "vortex", "block", "flame", "open", "bash", "chop", "swing", "steady", "brawl_1", "brawl_2", "brawl_3", "bows_1", "bows_2", "wall_1", "wall_2"]
const FOES := "mage/shield/heavy/sword/archer/archer"      ## с кем бой на карте, если не сказано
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
var moments: Array[float] = [2.0, 3.5, 5.0]
var luck := 7
var area := ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for s in OS.get_cmdline_user_args():
		var kv := s.split("=")
		match kv[0]:
			"out": out = kv[1]
			"only": only.assign(Array(kv[1].split(",")))
			"draft": draft = kv[1] == "1"
			"at": moments.assign(Array(kv[1].split(",")).map(func(x: String) -> float: return float(x)))
			"seed": luck = int(kv[1])
			"area": area = kv[1]                        # герой бьёт по толпе волной или веером, см. CrowdBot
			_: if Rules.chosen.has(kv[0]): Rules.pick(kv[0], int(kv[1]))
	seed(luck)
	DirAccess.make_dir_recursive_absolute(out)
	duel = (load("res://scenes/duel.tscn") as PackedScene).instantiate()
	get_viewport().scaling_3d_scale = DRAFT
	_shade(false)
	add_child(duel)
	while not duel.menu.visible: await get_tree().process_frame
	duel.menu.close()
	hero = duel.hero
	# огонь, которым игра при запуске готовила видеокарту, ещё не догорел
	for p: GPUParticles3D in hero.find_children("*", "GPUParticles3D", true, false): p.restart(); p.emitting = false
	print("готов за ", Time.get_ticks_msec() / 1000)
	for n: String in ALL if only.is_empty() else only:
		var map := n.get_slice(":", 0).get_slice("@", 0)
		if not Maps.has(map): await _shoot(n, call("_" + n)); continue
		var s := _fight(Array((n.get_slice(":", 1) if n.contains(":") else FOES).split("/")), moments[0], luck, map)
		if n.contains("@"): _close_in(n.get_slice("@", 1).get_slice(":", 0))
		for i in moments.size():
			s.at = moments[i]
			s.draw = maxf(moments[i] - 0.45, 0.0)
			await _shoot("%s_%d" % [map, i + 1], s, i > 0)
	get_tree().quit()

# ------------------------------------------------------------ расстановка
## Новый бой: такие враги вышли на такую карту. Знак тревоги на аванпосте уже подан.
func _call(kinds: Array, map: String) -> void:
	Settings.map = map
	Settings.posts = 0
	Roster.list = Roster.clean(kinds.map(func(k: String) -> Dictionary: return {kind = k.get_slice("+", 0), level = 2, school = 1 if k.ends_with("+ветер") else 0}))
	duel.training = false
	# кто в прошлый раз действовал по указке, снова думает сам
	for kind: String in duel._pool: for f: Fighter in duel._pool[kind]: if f.brain is Acts: _wise(f)
	duel._begin()
	duel._go()
	duel.said.emit("", "", 0.0)
	hero.visible = true
	men = duel.knights

func _wise(f: Fighter) -> void:
	f.set_brain(AIBrain.new() if f is Mage else Foes.brain_for(f as Knight))
	duel._brief(f)

## who: [вид, где стоит, что делает]. Без «что делает» стоит и смотрит на героя.
func _stage(at: Vector3, look: Vector3, does: Callable, who: Array) -> void:
	_call(who.map(func(w: Array) -> String: return w[0]), "arena")
	duel.squad.gather([] as Array[Knight], hero, [] as Array[Mage])
	hero.reset(at, look)
	if hero.hurt.is_connected(_spare): hero.hurt.disconnect(_spare)
	var b := Acts.new()
	b.f = does if does.is_valid() else func(it: Intent) -> void: it.aim = look + Vector3.UP * Balance.CHEST
	hero.set_brain(b)
	for i in who.size():
		var k = duel.team[i]                  # шаман не Knight
		var kb := Acts.new()
		var act: Callable = who[i][2] if who[i].size() > 2 else Callable()
		kb.f = func(it: Intent) -> void: it.aim = hero.chest(); if act.is_valid(): act.call(it, k)
		k.set_brain(kb)
		k.reset(who[i][1], at)
		k.visual().reset()

func _now() -> void: ripe = true
func _on(s: Signal, args := 0) -> void: s.connect((func() -> void: _now()) if args == 0 else _now.unbind(args), CONNECT_ONE_SHOT)
## Стрела этого лучника: дождаться, что с ней станет.
func _arrow(does: Callable) -> void: (men[0] as Archer).loosed.connect(does, CONNECT_ONE_SHOT)

## Камера сбоку от того, кого снимаем: turn от его лица, градусы.
func _near(m: Node3D, yaw: float, turn: float, far: float, up: float, to := 1.05, fov := 34.0) -> Dictionary:
	var way := Vector3(sin(yaw + deg_to_rad(turn)), 0, cos(yaw + deg_to_rad(turn)))
	return {eye = m.global_position + way * far + Vector3.UP * up, to = m.global_position + Vector3.UP * to, fov = fov}

# ------------------------------------------------------------ снимок
func _shoot(n: String, s: Dictionary, goes_on := false) -> void:
	var view := get_viewport()
	var ui := duel.get_node("Interface") as CanvasLayer
	if not goes_on: t = 0.0
	ripe = false
	# до самого мига двор не рисуем вовсе, потом мелко, и только сам снимок в полном качестве: видеокарты на сборочной машине нет
	view.scaling_3d_scale = DRAFT
	_shade(false)
	ui.visible = s.get("ui", false)
	duel.camera.set_process(not s.has("eye"))
	duel.camera.zoom = s.get("zoom", 0.8)
	var left: float = s.get("after", 0.0)
	var began := Time.get_ticks_msec()
	var seen := 0
	while left > 0.0 or not ripe:
		var drawn: bool = t >= s.get("draw", 0.0)
		view.disable_3d = not drawn
		if drawn and seen == 0: seen = Time.get_ticks_msec()
		await get_tree().physics_frame
		t += TICK
		if s.has("at") and t >= s.at: ripe = true
		if ripe: left -= TICK
		if s.has("eye"):
			duel.camera.fov = s.fov
			duel.camera.look_at_from_position(s.eye, s.to)
		if t > 60.0: print(n, ": не дождался"); break
	var was := Time.get_ticks_msec()
	view.disable_3d = false
	get_tree().paused = true
	view.scaling_3d_scale = 0.5 if draft else 1.0
	_shade(true)
	for i in 2: await RenderingServer.frame_post_draw
	view.get_texture().get_image().save_png("%s/%s.png" % [out, n])
	print("снято %s на %.2f; секунд: ждал %.1f, рисовал мелко %.1f, снимал %.1f" % [n, t, (seen - began) * 0.001, (was - seen) * 0.001, (Time.get_ticks_msec() - was) * 0.001])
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

# ------------------------------------------------------------ вторая волна врагов
func _new_family(to: Vector3) -> void:
	_stage(to, Vector3.ZERO, Callable(), [["thief", Vector3(-4.3, 0, 0.2)], ["spear", Vector3(-2.6, 0, 0)], ["hammer", Vector3(-0.5, 0, -0.2)], ["spear_strong", Vector3(1.6, 0, 0)], ["marksman", Vector3(3.2, 0, 0.1)], ["thief_strong", Vector3(4.7, 0, 0.2)]])
	hero.visible = false
func _new_row() -> Dictionary: _new_family(Vector3(0, 0, 16)); return {at = 0.7, draw = 0.7, eye = Vector3(0.2, 1.9, 9.4), to = Vector3(0.2, 1.10, 0), fov = 37.0}
func _new_back() -> Dictionary: _new_family(Vector3(0, 0, -16)); return {at = 0.7, draw = 0.7, eye = Vector3(0.2, 1.9, 9.4), to = Vector3(0.2, 1.10, 0), fov = 37.0}
## Враг один раз делает это, снимок после того, как ударил.
func _does(kind: String, far: float, what: String, after: float, dist := 5.2, does := Callable()) -> Dictionary:
	_duel_with(kind, far, does, func(it: Intent, _k: Knight) -> void: it.set(what, t > 0.05 and t < 0.2))
	if after > 0.0: _on(men[0].blow_fell, 1)
	return {after = after, draw = 0.2}.merged(_side(dist))
func _spear_poke() -> Dictionary: return _does("spear", 2.7, "swing", 0.07, -4.8)
func _spear_charge() -> Dictionary: return _does("spear", 7.0, "lunge", 0.20, 7.4)
func _spear_ready() -> Dictionary: _does("spear", 5.0, "lunge", 0.0); return {at = 0.95, draw = 0.5}.merged(_side(5.6))
func _spear_throw() -> Dictionary: return _does("spear_strong", 7.0, "throw", 0.12, 6.4)
func _hammer_wide() -> Dictionary: return _does("hammer", 2.7, "swing", 0.11, -5.4)
func _hammer_mark() -> Dictionary: _does("hammer", 3.6, "chop", 0.0); return {at = 1.2, draw = 0.5, zoom = 1.0}
func _hammer_quake() -> Dictionary: _does("hammer", 4.0, "chop", 0.0); _on((men[0] as HammerKnight).quaked, 1); return {after = 0.10, draw = 1.0}.merged(_side(6.4, 3.4))
func _hammer_swat() -> Dictionary:
	_duel_with("hammer", 4.6, func(it: Intent) -> void: it.aim = men[0].chest(); it.bolt = t > 0.55, func(it: Intent, _k: Knight) -> void: it.swing = t > 0.05)
	_on((men[0] as HammerKnight).swatted, 1)
	return {after = 0.03, draw = 0.6}.merged(_side(5.6))
func _strong_fan() -> Dictionary: _does("marksman", 7.0, "fan", 0.12); return {after = 0.12, draw = 0.5}.merged(_over())
func _strong_heavy() -> Dictionary: _does("marksman", 7.0, "pierce", 0.0); return {at = 2.25, draw = 0.9}.merged(_over())
## Тяжёлая стрела вблизи: только начал тянуть, половина, вот-вот выстрелит.
func _charge_at(at: float) -> Dictionary: _does("marksman", 7.0, "pierce", 0.0); return {at = at, draw = 0.5}.merged(_near(men[0], men[0].yaw, 50.0, 4.0, 1.8, 1.15))
func _charge_1() -> Dictionary: return _charge_at(0.80)
func _charge_2() -> Dictionary: return _charge_at(1.45)
func _charge_3() -> Dictionary: return _charge_at(2.25)
## Тяжёлая стрела на лету уже прошла сквозь огонь или лёд. Обычная в том же огне сгорает.
func _soaked(what: String, ice: bool, after: float) -> Dictionary:
	_does("marksman", 9.0, what, 0.0)
	var mid := Vector3(0.35, 0, -2.2)
	if ice: IceTrace.leave(hero, mid, 1.3, true, 9.0)
	else: var z := FirePillar.spawn(hero, mid); z.burn = 9.0; hero.pillar_placed.emit(z)
	_on(men[0].blow_fell, 1)
	return {after = after, draw = 0.6, eye = Vector3(-7.4, 3.0, 1.6), to = Vector3(0.3, 0.8, -1.2), fov = 44.0}
func _soak_fire() -> Dictionary: return _soaked("pierce", false, 0.15)
func _soak_ice() -> Dictionary: return _soaked("pierce", true, 0.15)
func _soak_none() -> Dictionary: return _soaked("shot", false, 0.17)
func _break_ball() -> Dictionary:
	_duel_with("marksman", 9.0, func(it: Intent) -> void: it.aim = men[0].chest(); it.fireball = t > 1.75 and t < 2.15, func(it: Intent, _k: Knight) -> void: it.pierce = t > 0.05 and t < 0.2)
	_on(men[0].blow_fell, 1)
	return {after = 0.17, draw = 0.6, eye = Vector3(-7.4, 3.0, 1.6), to = Vector3(0.3, 0.8, -1.2), fov = 44.0}
func _roll_at(at: float) -> Dictionary:
	_duel_with("marksman", 2.4, Callable(), func(it: Intent, _k: Knight) -> void: it.hop = t > 0.30 and t < 0.42; it.shot = t > 0.45 and t < 1.0; it.move = Vector2(0, -1))
	return {at = at, draw = 0.2, eye = Vector3(-7.6, 2.4, 1.5), to = Vector3(0, 0.9, -0.2), fov = 40.0}
func _roll_1() -> Dictionary: return _roll_at(0.40)
func _roll_2() -> Dictionary: return _roll_at(0.52)
func _roll_3() -> Dictionary: return _roll_at(0.62)
func _roll_4() -> Dictionary: return _roll_at(1.24)
func _lance_1() -> Dictionary: return _does("spear_strong", 2.8, "flurry", 0.05, -5.2)
func _lance_2() -> Dictionary: _does("spear_strong", 2.8, "flurry", 0.0); return {at = 0.05 + 0.36 + 0.10, draw = 0.2}.merged(_side(-5.2))
func _lance_run() -> Dictionary: return _does("spear_strong", 8.0, "lunge", 0.20, 7.4)
func _lance_walk() -> Dictionary: _walks("spear_strong"); return {at = 0.45, draw = 0.2}.merged(_near(men[0], 0.0, -50.0, 5.4, 1.8))
func _hammer_walk() -> Dictionary: _walks("hammer"); return {at = 0.45, draw = 0.2}.merged(_near(men[0], 0.0, 40.0, 5.6, 2.0))
func _hammer_game() -> Dictionary: _walks("hammer"); return {at = 1.0, draw = 0.2, zoom = 1.0}
func _walks(kind: String) -> void: _duel_with(kind, 8.0, Callable(), func(it: Intent, _k: Knight) -> void: it.move = Vector2(0, 0.55))
func _strong_flies() -> Dictionary: _does("marksman", 7.0, "pierce", 0.09); return {after = 0.09, draw = 1.2}.merged(_over())
# ------------------------------------------------------------ гоблин
func _gob_near(turn: float, far := 3.0) -> Dictionary: _alone("goblin"); return {at = 0.7, draw = 0.7}.merged(_near(men[0], men[0].yaw, turn, far, 1.1, 0.68))
func _gob_front() -> Dictionary: return _gob_near(24.0)
func _gob_side() -> Dictionary: return _gob_near(-78.0)
func _gob_back() -> Dictionary: return _gob_near(160.0)
func _gob_row() -> Dictionary:
	_stage(Vector3(0, 0, 16), Vector3.ZERO, Callable(), [["goblin", Vector3(-2.2, 0, 0.3)], ["sword", Vector3(-1.0, 0, 0)], ["goblin", Vector3(0.1, 0, 0.4)], ["thief", Vector3(1.2, 0, 0)], ["heavy", Vector3(2.6, 0, 0)]])
	hero.visible = false
	return {at = 0.7, draw = 0.7, eye = Vector3(0.2, 1.8, 7.4), to = Vector3(0.2, 1.0, 0), fov = 36.0}
func _gob_at(what: String, far: float, at: float, dist := -3.8) -> Dictionary: _does("goblin", far, what, 0.0); return {at = 0.05 + at, draw = 0.1}.merged(_side(dist))
func _gob_wind() -> Dictionary: return _gob_at("swing", 1.4, 0.30)
func _gob_hit() -> Dictionary: return _gob_at("swing", 1.4, 0.40)
func _gob_leap_1() -> Dictionary: return _gob_at("lunge", 4.4, 0.38, -5.4)
func _gob_leap_2() -> Dictionary: return _gob_at("lunge", 4.4, 0.55, -5.4)
func _gob_leap_3() -> Dictionary: _does("goblin", 4.4, "lunge", 0.0); _on(men[0].blow_landed, 2); return {after = 0.05, draw = 0.4}.merged(_side(-5.4))
## Удар наотмашь без героя перед камерой: замах вбок и сам взмах.
func _gob_swing(at: float) -> Dictionary: _alone("goblin", func(it: Intent, _k: Knight) -> void: it.swing = t > 0.05 and t < 0.2); men[0].backhand = true; return {at = at, draw = 0.1}.merged(_near(men[0], men[0].yaw, 14.0, 3.6, 1.2, 0.62))
func _gob_lean_1() -> Dictionary: return _gob_swing(0.29)
func _gob_lean_2() -> Dictionary: return _gob_swing(0.44)
func _gob_run() -> Dictionary: _walks("goblin"); return {at = 0.55, draw = 0.2}.merged(_near(men[0], 0.0, 40.0, 4.6, 1.3, 0.6))
# ------------------------------------------------------------ хобгоблин и гоблин с камнями
func _hob_near(turn: float, far := 3.9) -> Dictionary: _alone("hobgoblin"); return {at = 0.7, draw = 0.7}.merged(_near(men[0], men[0].yaw, turn, far, 1.6, 0.98))
func _hob_front() -> Dictionary: return _hob_near(24.0)
func _hob_side() -> Dictionary: return _hob_near(-78.0)
func _hob_back() -> Dictionary: return _hob_near(160.0)
func _hob_row() -> Dictionary:
	_stage(Vector3(0, 0, 16), Vector3.ZERO, Callable(), [["goblin", Vector3(-2.4, 0, 0.3)], ["sword", Vector3(-1.2, 0, 0)], ["hobgoblin", Vector3(0.1, 0, 0.2)], ["goblin_stone", Vector3(1.3, 0, 0.3)], ["heavy", Vector3(2.5, 0, 0)]])
	hero.visible = false
	return {at = 0.7, draw = 0.7, eye = Vector3(0.1, 1.8, 7.4), to = Vector3(0.1, 1.0, 0), fov = 36.0}
func _hob_at(what: String, far: float, at: float, dist := -5.4) -> Dictionary: _does("hobgoblin", far, what, 0.0); return {at = 0.05 + at, draw = 0.1}.merged(_side(dist))
func _hob_wind() -> Dictionary: return _hob_at("swing", 1.9, 0.48)
func _hob_hit() -> Dictionary: return _hob_at("swing", 1.9, 0.62)
func _hob_chop() -> Dictionary: return _hob_at("chop", 1.9, 0.94)
func _hob_run_1() -> Dictionary: return _hob_at("lunge", 6.4, 0.85, -7.4)
func _hob_run_2() -> Dictionary: _does("hobgoblin", 5.0, "lunge", 0.0); _on(men[0].blow_landed, 2); return {after = 0.05, draw = 0.4}.merged(_side(-6.0))
func _hob_spin_1() -> Dictionary: return _hob_at("spin", 2.6, 0.68, -6.6)
func _hob_spin_2() -> Dictionary: return _hob_at("spin", 2.6, 1.00, -6.6)
func _hob_spin_3() -> Dictionary: return _hob_at("spin", 2.6, 1.14, -6.6)
func _hob_spin_4() -> Dictionary: return _hob_at("spin", 3.4, 2.75, -6.6)
func _hob_spin_top() -> Dictionary: _does("hobgoblin", 2.6, "spin", 0.0); return {at = 1.15, draw = 0.2, zoom = 0.8}
func _hob_walk() -> Dictionary: _walks("hobgoblin"); return {at = 0.55, draw = 0.2}.merged(_near(men[0], 0.0, 40.0, 5.0, 1.8))
func _stn_near(turn: float, far := 3.0) -> Dictionary: _alone("goblin_stone"); return {at = 0.7, draw = 0.7}.merged(_near(men[0], men[0].yaw, turn, far, 1.1, 0.68))
func _stn_front() -> Dictionary: return _stn_near(-30.0)
func _stn_side() -> Dictionary: return _stn_near(-85.0)
func _stn_throw(at: float) -> Dictionary: _alone("goblin_stone", func(it: Intent, _k: Knight) -> void: it.stone = t > 0.05 and t < 0.2); return {at = 0.05 + at, draw = 0.1}.merged(_near(men[0], men[0].yaw, -50.0, 3.6, 1.2, 0.72))
func _stn_1() -> Dictionary: return _stn_throw(0.25)
func _stn_2() -> Dictionary: return _stn_throw(0.44)
func _stn_3() -> Dictionary: return _stn_throw(0.72)
func _stn_4() -> Dictionary: return _stn_throw(0.84)
func _stn_flies() -> Dictionary: _does("goblin_stone", 6.5, "stone", 0.0); _on((men[0] as Archer).loosed, 1); return {after = 0.20, draw = 0.6}.merged(_side(-7.0))
func _big_near(kind: String, turn: float, far := 3.4) -> Dictionary: _alone(kind); return {at = 0.7, draw = 0.7}.merged(_near(men[0], men[0].yaw, turn, far, 1.35, 0.85))
func _bow_front() -> Dictionary: return _big_near("goblin_archer", 24.0)
func _bow_back() -> Dictionary: return _big_near("goblin_archer", 160.0)
func _bow_aim() -> Dictionary: _alone("goblin_archer", func(it: Intent, _k: Knight) -> void: it.shot = t > 0.05 and t < 0.2); return {at = 0.92, draw = 0.1}.merged(_near(men[0], men[0].yaw, -50.0, 3.8, 1.5, 0.9))
func _knife_front() -> Dictionary: return _big_near("goblin_dagger", 24.0)
func _knife_side() -> Dictionary: return _big_near("goblin_dagger", -60.0)
func _knife_at(what: String, far: float, at: float, dist := -4.0, back := false) -> Dictionary: _does("goblin_dagger", far, what, 0.0); men[0].backhand = not back; return {at = 0.05 + at, draw = 0.1}.merged(_side(dist))
func _knife_1() -> Dictionary: return _knife_at("swing", 1.4, 0.27)
func _knife_2() -> Dictionary: return _knife_at("swing", 1.4, 0.36)
func _knife_3() -> Dictionary: return _knife_at("swing", 1.4, 0.35, -4.0, true)
func _knife_leap_1() -> Dictionary: return _knife_at("lunge", 4.8, 0.44, -5.6)
func _knife_leap_2() -> Dictionary: return _knife_at("lunge", 4.8, 0.66, -5.6)
func _knife_leap_3() -> Dictionary: _does("goblin_dagger", 4.4, "lunge", 0.0); _on(men[0].blow_landed, 2); return {after = 0.08, draw = 0.4}.merged(_side(-5.4))
func _gob_all() -> Dictionary:
	_stage(Vector3(0, 0, 16), Vector3.ZERO, Callable(), [["goblin", Vector3(-2.5, 0, 0.3)], ["goblin_stone", Vector3(-1.5, 0, 0.2)], ["goblin_archer", Vector3(-0.4, 0, 0)], ["goblin_dagger", Vector3(0.5, 0, 0.1)], ["goblin_shaman", Vector3(1.5, 0, 0)], ["hobgoblin", Vector3(2.8, 0, 0)]])
	hero.visible = false
	return {at = 0.7, draw = 0.7, eye = Vector3(-0.2, 1.8, 7.2), to = Vector3(-0.2, 0.95, 0), fov = 36.0}
func _sham_near(turn: float, dist := 3.6) -> Dictionary:
	_stage(Vector3(0, 0, 9), Vector3.ZERO, Callable(), [["goblin_shaman", Vector3(0, 0, 0)]]); hero.visible = false
	return {at = 0.8, draw = 0.7}.merged(_near(duel.team[0], duel.team[0].yaw, turn, dist, 1.25, 0.85))
func _sham_front() -> Dictionary: return _sham_near(22.0)
func _sham_back() -> Dictionary: return _sham_near(155.0)
func _sham_does(what: String, at: float) -> Dictionary:
	var m := [null]
	_stage(Vector3(0, 0, 6.5), Vector3.ZERO, Callable(), [["goblin_shaman", Vector3(0, 0, 0), func(it: Intent, _k: Fighter) -> void: it.set(what, true); it.ground = hero.global_position; it.shield = not (duel.team[0] as Mage).shield and what == "meteor"]])
	return {at = at, draw = 0.5}.merged(_near(duel.team[0], duel.team[0].yaw, 50.0, 4.6, 1.4, 1.0, 40.0))
func _sham_ball() -> Dictionary: return _sham_does("fireball", 1.9)
func _sham_meteor() -> Dictionary: return _sham_does("meteor", 1.2)
func _sham_flame() -> Dictionary: return _sham_does("flame", 0.9)
## Шаман и гоблины вокруг: посреди каста, на вспышке и после.
func _aid(what: String, at: float) -> Dictionary:
	_stage(Vector3(0, 0, 8.5), Vector3.ZERO, Callable(), [["goblin_shaman", Vector3(0, 0, 2.2), func(it: Intent, k: Fighter) -> void: it.set(what, (k as Mage).act == Mage.Act.NONE and t < 0.6)], ["goblin", Vector3(-3.0, 0, 3.2)], ["goblin_dagger", Vector3(-1.2, 0, 4.0)], ["goblin_archer", Vector3(1.5, 0, 3.4)], ["hobgoblin", Vector3(3.3, 0, 2.4)]])
	for f: Fighter in duel.team: f.hp = f.hp_max * 0.4
	return {at = at, draw = 0.6, ui = true, zoom = 0.75}
func _aid_cast() -> Dictionary: return _aid("goblin_heal", 1.3)
func _aid_heal() -> Dictionary: return _aid("goblin_heal", 1.85)
func _aid_mad() -> Dictionary: return _aid("goblin_rage", 1.75)
func _aid_rage() -> Dictionary: return _aid("goblin_rage", 2.9)
func _sham_pack() -> Dictionary: return _fight(["goblin_shaman", "goblin", "goblin", "goblin_dagger", "goblin_dagger", "goblin_archer"], 4.2)
func _hob_pack() -> Dictionary: return _fight(["hobgoblin", "goblin", "goblin", "goblin_stone", "goblin_stone"], 3.4)
func _gob_pack() -> Dictionary: return _fight(["goblin", "goblin", "goblin", "goblin", "goblin"], 3.2)

func _thief_stab() -> Dictionary: return _does("thief", 1.3, "swing", 0.05, -3.6)
func _thief_smoke() -> Dictionary:
	_does("thief_strong", 3.4, "smoke", 0.0)
	(men[0] as Thief).smoke_in = 0.0
	_on((men[0] as Thief).vanished)
	return {after = 0.9, draw = 0.1}.merged(_side(-6.0, 2.2))
func _thief_ghost() -> Dictionary:
	_duel_with("thief_strong", 5.0, Callable(), func(it: Intent, k: Knight) -> void: it.smoke = t > 0.05 and t < 0.2; it.move = Vector2(1, 0.4) if (k as Thief).unseen() else Vector2.ZERO)
	(men[0] as Thief).smoke_in = 0.0
	_on((men[0] as Thief).vanished)
	return {after = 1.1, draw = 0.6, zoom = 0.9}

# ------------------------------------------------------------ бои: враги и герой дерутся сами
func _fight(who: Array, at: float, seed_ := 7, map := "arena") -> Dictionary:
	seed(seed_)
	_call(who, map)
	var g := CrowdBot.new()
	hero.set_brain(g)
	g.covers = duel.arena.covers
	g.area = area
	g.foes = duel.enemies()
	if not hero.hurt.is_connected(_spare): hero.hurt.connect(_spare)
	if duel.siege.on: duel.siege.garrison.wake()
	return {at = at, draw = at - 0.45, ui = true, zoom = 0.85}
## Герой в этой точке, враги полукругом выше по экрану, мечники ближе всех.
func _close_in(at: String) -> void:
	var c := Vector3(at.get_slice(";", 0).to_float(), 0, at.get_slice(";", 1).to_float())
	var taken: Array[Vector3] = [duel.arena.beside(c)]
	hero.reset(taken[0], taken[0] + Vector3.FORWARD * 4.0)
	hero.visual().reset()
	var all := duel.enemies()
	for i in all.size():
		var way := Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(lerpf(80.0, -80.0, (i + 0.5) / all.size())))
		var p := duel.arena.beside(c + way * (6.4 if all[i] is Mage or all[i] is Archer else 3.3), taken)
		taken.append(p)
		all[i].reset(p, c)
		all[i].visual().reset()
## До снимка герой не погибает.
func _spare(_h: Hit, _d: float) -> void: hero.hp = maxf(hero.hp, 48.0)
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
# ------------------------------------------------------------ орк
func _orc_near(turn: float, far := 5.0) -> Dictionary: _alone("orc"); return {at = 0.7, draw = 0.7}.merged(_near(men[0], men[0].yaw, turn, far, 1.9, 1.2))
func _orc_front() -> Dictionary: return _orc_near(24.0)
func _orc_side() -> Dictionary: return _orc_near(-78.0)
func _orc_back() -> Dictionary: return _orc_near(160.0)
func _orc_row() -> Dictionary:
	_stage(Vector3(0, 0, 16), Vector3.ZERO, Callable(), [["goblin", Vector3(-2.9, 0, 0.3)], ["goblin_dagger", Vector3(-1.9, 0, 0.2)], ["hobgoblin", Vector3(-0.7, 0, 0.1)], ["orc", Vector3(0.9, 0, 0)], ["heavy", Vector3(2.7, 0, 0)]])
	hero.visible = false
	return {at = 0.7, draw = 0.7, eye = Vector3(0.0, 2.0, 8.2), to = Vector3(0.0, 1.15, 0), fov = 36.0}
func _orc_at(what: String, far: float, at: float, dist := -6.2) -> Dictionary: _does("orc", far, what, 0.0); return {at = 0.05 + at, draw = 0.1}.merged(_side(dist, 2.0))
func _orc_swing_1() -> Dictionary: return _orc_at("swing", 2.4, 0.58)
func _orc_swing_2() -> Dictionary: return _orc_at("swing", 2.4, 0.74)
func _orc_chop() -> Dictionary: return _orc_at("chop", 2.4, 1.05)
func _orc_rub_1() -> Dictionary: return _orc_at("flurry", 2.8, 0.66)
func _orc_rub_2() -> Dictionary: return _orc_at("flurry", 2.8, 1.23)
func _orc_rub_3() -> Dictionary: return _orc_at("flurry", 2.8, 1.73)
func _orc_shove() -> Dictionary: return _orc_at("bash", 1.5, 0.41)
func _orc_cut_1() -> Dictionary: return _orc_at("cuts", 6.0, 0.44, -8.0)
func _orc_cut_2() -> Dictionary: return _orc_at("cuts", 6.0, 1.05, -8.0)
func _orc_cut_3() -> Dictionary: return _orc_at("cuts", 6.0, 1.36, -8.0)
func _orc_cut_top() -> Dictionary: _does("orc", 7.0, "cuts", 0.0); return {at = 1.50, draw = 0.2, zoom = 0.9}
func _orc_leap_1() -> Dictionary: return _orc_at("lunge", 6.5, 0.66, -8.5)
func _orc_leap_2() -> Dictionary: return _orc_at("lunge", 6.5, 0.98, -8.5)
func _orc_leap_3() -> Dictionary: return _orc_at("lunge", 6.5, 1.38, -8.5)
func _orc_leap_top() -> Dictionary: _does("orc", 6.5, "lunge", 0.0); return {at = 0.95, draw = 0.2, zoom = 0.9}
func _orc_walk() -> Dictionary: _walks("orc"); return {at = 0.55, draw = 0.2}.merged(_near(men[0], 0.0, 40.0, 5.6, 2.0))
func _orc_pack() -> Dictionary: return _fight(["orc", "hobgoblin", "goblin", "goblin", "goblin_stone", "goblin_dagger"], 3.6)
