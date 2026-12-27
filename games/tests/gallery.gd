extends Node
## Галерея: настоящий бой с настоящим экраном играет бот, а яркие моменты программа выбирает и снимает сама. Нужна только разработчику.
## xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --fixed-fps 60 --resolution 1920x1080 res://tests/gallery.tscn -- window map=forge foes=sword:2,archer,mage2-1 out=/tmp/gallery n=4
## foes: вид, через двоеточие сколько; у мага mage1..mage3, через дефис стихия (0 огонь, 1 ветер, 2 обе)
## n: сколько картинок оставить; len: сколько секунд боя смотреть; kit: набор героя (0 огонь, 1 огонь и ветер, 2 ветер); hud=0 без экрана боя
## above=1: ещё и вся карта сверху, бойцы на местах; worn=staff,cape: во что одет герой (ключи из Wardrobe)
## bar: с какого числа очков кадр годится; меньше число, больше снимков
var o := {map = "arena", foes = "mage2", out = "/tmp/gallery", tag = "", n = "4", len = "45", seed = "1", kit = "1", hud = "1", zoom = "1", hp = "1", above = "0", bar = "5.6"}
var duel: Duel; var bot := ShowBot.new(); var clock := 0.0; var last := -9.0; var shots: Array = []; var sparks: Array = []; var busy := false; var over_at := -1.0

## Тот же бот, но играет на публику: ставит вихрь и взрывает его, жжёт землю, режет.
class ShowBot extends CrowdBot:
	var kit: Array[String] = []; var rest := 1.5; var cast := ""; var till := 0.0; var bomb: Vortex = null
	func think(it: Intent, dt: float) -> void:
		super.think(it, dt)
		rest -= dt; till -= dt
		# у края карты смотреть не на что: бот тянется к середине
		var box := Place.now.bounds(); var mid := Vector3(box.get_center().x, 0, box.get_center().y); var off := _flat(mage.global_position) - mid
		if not it.dash and maxf(absf(off.x) - box.size.x * 0.5, absf(off.z) - box.size.y * 0.5) > -6.5 and off.length() > 3.0:
			var go := _open((mid - _flat(mage.global_position)).normalized()); it.move = (it.move * 0.5 + Vector2(go.x, go.z)).limit_length(1.0)
		if it.dash: cast = ""; return
		if is_instance_valid(bomb) and not bomb.over and bomb.fuse < 0.0:
			# вихрь стоит: заряжаем полный фаербол и кидаем в него
			_only(it); it.aim = bomb.global_position + Vector3.UP; it.ground = bomb.global_position
			it.fireball = mage.charge < 0.999 or bomb.global_position.distance_to(mage.global_position) < 4.5 and bomb.time_left() > 0.7
			if bomb.time_left() < 0.4: bomb = null
			return
		bomb = null
		if cast != "":
			_only(it); it.set(cast, true)
			if mage.act != Mage.Act.NONE and mage.act != Mage.Act.BOLT or till <= 0.0: cast = ""
			return
		if rest > 0.0 or mage.act != Mage.Act.NONE and mage.act != Mage.Act.BOLT or _target == null or not _target.alive() or not _clear(_target): return
		var d := _flat(_target.global_position - mage.global_position).length()
		var can := kit.filter(func(id: String) -> bool: return id in ["vortex", "pillar", "blade", "gust", "wave", "sweep", "rift"] and mage.mana > mage.skill_cost(Kit.SKILLS[id][Kit.SKILL]) + (34.0 if id == "vortex" else 4.0) and d < (3.2 if id in ["gust", "sweep"] else 8.5) and (d > 4.0 or id != "vortex"))
		if can.is_empty(): return
		cast = can[_rng.randi() % can.size()]; till = 0.35; rest = _rng.randf_range(1.4, 3.0)
	func _only(it: Intent) -> void: for k: String in Kit.SKILLS: if k != "shield": it.set(k, false)

func _ready() -> void:
	for s in OS.get_cmdline_user_args():
		var kv := s.split("=", true, 1)
		if kv.size() == 2: o[kv[0]] = kv[1]
	if o.has("worn"):
		Wardrobe.worn = {look = "guy"}
		for id in (o.worn as String).split(",", false): Wardrobe.worn[Wardrobe.THINGS[id].place] = id
	DirAccess.make_dir_recursive_absolute(o.out)
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 200
	get_window().position = Vector2i.ZERO          # иначе половина большого кадра окажется за краем экрана, и курсор туда не попадёт
	seed(int(o.seed))
	_fine(false)
	Kit.slots.assign(Kit.READY[int(o.kit)][1])
	get_tree().node_added.connect(_watch)
	duel = (load("res://scenes/duel.tscn") as PackedScene).instantiate()
	add_child(duel)
	while not duel.menu.visible: await get_tree().process_frame
	_fine(false)
	_choose()
	duel.parade()
	duel.menu.close()
	duel.camera.zoom = float(o.zoom)
	bot.kit = Kit.slots; bot.sips = true
	duel.hero.set_brain(bot)
	duel.hero.vortex_placed.connect(func(v: Vortex) -> void: bot.bomb = v)
	_go()
	if o.above == "1": _above()

## Кого выставить. Ключи те же, что в Roster.
func _choose() -> void:
	Settings.map = o.map
	Roster.list = []
	for q in (o.foes as String).split(",", false):
		var kv := q.split(":"); var who := kv[0].split("-")
		for i in (int(kv[1]) if kv.size() > 1 else 1):
			var mage := who[0].begins_with("mage")
			Roster.add("mage" if mage else who[0], int(who[0].right(1)) if mage else 0, int(who[1]) if who.size() > 1 else 0)

func _go() -> void:
	duel.start()
	duel.time = 9.0
	bot.covers = duel.arena.covers
	bot.foes = duel.enemies()
	bot.bomb = null; bot.cast = ""; bot.rest = 1.0
	_split()
	_fine(false)

## Между снимками рисуются одни частицы: им нужно жить каждый кадр. Камни, бойцы и тени появляются только на самом снимке,
## без видеокарты на них уходит почти всё время.
var _lamps: Array[Light3D] = []
var _fresh: Array[Light3D] = []      ## лампы, которые только что зажёг взрыв или снаряд
func _split() -> void:
	_lamps.assign(_lamps.filter(is_instance_valid))
	for n in duel.find_children("*", "VisualInstance3D", true, false): _sort(n)

func _sort(n: Node) -> void:
	if n is Light3D:
		if (n as Light3D).shadow_enabled and not _lamps.has(n): _lamps.append(n as Light3D)
	elif n is GeometryInstance3D and not n is GPUParticles3D: (n as GeometryInstance3D).layers = 2

func _fine(on: bool) -> void:
	get_window().size = Vector2i(1920, 1080) if on else Vector2i(480, 270)
	get_viewport().msaa_3d = Viewport.MSAA_4X if on else Viewport.MSAA_DISABLED
	if duel == null or duel.camera == null: return
	duel.camera.cull_mask = 3 if on else 1
	duel.hud.visible = on and o.hud == "1"
	var env := (duel.get_node("WorldEnvironment") as WorldEnvironment).environment
	env.ssao_enabled = on
	env.glow_enabled = on
	for l in _lamps: if is_instance_valid(l): l.shadow_enabled = on

## Вся карта сверху. Длинную снимаем сбоку, чтобы она заняла кадр.
func _above() -> void:
	busy = true
	for i in 60: await get_tree().process_frame       # чёрный занавес успевает подняться
	get_tree().paused = true
	Place.now.open_up(true)
	var env := (duel.get_node("WorldEnvironment") as WorldEnvironment).environment
	var fog := env.fog_density
	env.fog_density = 0.0                             # издалека туман съел бы всю карту
	var box := Place.now.bounds()
	var cam := Camera3D.new()
	cam.fov = 30.0
	cam.far = 250.0
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF      # иначе новое место камеры видно только со следующего кадра
	cam.basis = Basis.from_euler(Vector3(deg_to_rad(-55.0), PI / 2 if box.size.y > box.size.x * 1.3 else 0.0, 0))
	add_child(cam)
	cam.make_current()
	_fine(true)
	await get_tree().process_frame
	var all := Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size).grow(-60.0)
	for d in range(20, 140):
		cam.position = Vector3(box.get_center().x, 0, box.get_center().y) + cam.basis.z * d
		if [box.position, box.end, Vector2(box.position.x, box.end.y), Vector2(box.end.x, box.position.y)].all(func(q: Vector2) -> bool: return all.has_point(cam.unproject_position(Vector3(q.x, 0, q.y)))): break
	duel.hud.visible = false
	for i in 2: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s%s_0.png" % [o.out, o.map, o.tag])
	env.fog_density = fog
	duel.camera.current = true
	cam.queue_free()
	_fine(false)
	get_tree().paused = false
	busy = false

# ================================================================ что сейчас красивого в кадре
func _watch(n: Node) -> void:
	if n is Light3D: _fresh.append(n as Light3D)
	if n is Projectile: (n as Projectile).burst.connect(func(at: Vector3, _n: Vector3, _t: Fighter) -> void: _spark(at, 0.8 + 2.2 * (n as Projectile).charge if (n as Projectile).kind == Projectile.Kind.FIREBALL else 0.25, 0.24 if (n as Projectile).kind == Projectile.Kind.FIREBALL else 0.06))
	elif n is FirePillar: (n as FirePillar).erupted.connect(func() -> void: _spark((n as FirePillar).global_position, 2.2, 0.26))
	elif n is Vortex: (n as Vortex).boomed.connect(func(at: Vector3, _r: float) -> void: _spark(at, 4.5, 0.30))
	elif n is Rift: (n as Rift).struck.connect(func(_got: Array) -> void: _spark((n as Rift).global_position, 1.2, 0.06))

func _spark(at: Vector3, w: float, peak: float) -> void: sparks.append([clock, at, w, peak])

func _seen(p: Vector3) -> bool: return duel.camera.outside(p) <= 0.0

func _score(t: float) -> float:
	var s := 0.0
	for q: Array in sparks:
		var a: float = t - q[0]
		if a >= 0.0 and a < q[3] + 0.5 and _seen(q[1]): s += q[2] * (a / q[3] if a < q[3] else 1.0 - (a - q[3]) / 0.5)
	for m in duel.enemies() + [duel.hero as Fighter]:
		if not m.alive() or not _seen(m.global_position): continue
		s += 0.5
		if m is Mage and (m as Mage).flaming: s += 1.3
		if m is Mage and (m as Mage).act == Mage.Act.CHARGE: s += 0.5 * (m as Mage).charge
		if m is Knight and (m as Knight).winding(): s += 0.35
	for v in Combat.vortexes(duel): if _seen(v.global_position): s += 1.0 + v.heat
	for z in get_tree().get_nodes_in_group("pillars"): if (z as FirePillar).burning() and _seen((z as FirePillar).global_position): s += 0.5
	# шипы вышли, пила рядом с кем-то
	for trap: Trap in ((Place.now as BuiltArena).traps if Place.now is BuiltArena else [] as Array[Trap]):
		if trap is Spikes and (trap as Spikes).left() <= 0.0 and _seen(trap.global_position): s += 0.8
		elif trap is Saw:
			var blade := (trap as Saw).at((trap as Saw)._t)
			if _seen(blade) and duel.enemies().any(func(m: Fighter) -> bool: return m.alive() and m.global_position.distance_to(blade) < 2.5): s += 0.8
	# герой у края: полкадра занимает то, что за стеной. Только что ранили: экран красный
	return s - _outside() * 5.0 - duel.hud._hurt * 1.5

## Какая доля кадра пришлась на место за картой.
func _outside() -> float:
	var h := duel.hero.global_position
	var box := Place.now.bounds()
	var out := 0
	for x: float in [-10.0, -5.0, 0.0, 5.0, 10.0]:
		for z: float in [-8.0, -4.0, 0.0, 4.0]:
			if not box.has_point(Vector2(h.x + x, h.z + z)): out += 1
	return out / 20.0

func _process(_dt: float) -> void:
	for l in _fresh:
		if is_instance_valid(l) and l.shadow_enabled: _lamps.append(l); l.shadow_enabled = busy
	_fresh.clear()

func _physics_process(dt: float) -> void:
	if duel == null or not duel.menu or busy or duel.state == Duel.State.TITLE: return
	clock += dt
	sparks = sparks.filter(func(q: Array) -> bool: return clock - q[0] < 1.0)
	if o.hp == "1" and duel.hero.hp < 40.0 and duel.state == Duel.State.FIGHT: duel.hero.hp += dt * 9.0      # бот слабее человека, а снимкам нужен бой, а не конец
	if duel.state != Duel.State.FIGHT and duel.state != Duel.State.INTRO:
		if over_at < 0.0: over_at = clock
		elif clock - over_at > 2.0: over_at = -1.0; _go()
		return
	if clock > float(o.len): _finish(); return
	# в первые секунды все ещё сходятся; надпись и красная вспышка от удара закрывают картинку
	if duel.state != Duel.State.FIGHT or duel.fight_time < 2.5 or duel.hud._say_t < duel.hud._say_len or duel.hud._hurt > 0.3 or clock - last < 2.2: return
	var s := _score(clock)
	if s > float(o.bar) - 0.3 * (clock - last) and s >= _score(clock + 0.04): _snap(s)

func _snap(s: float) -> void:
	busy = true
	_split()
	last = clock
	_fine(true)
	Input.warp_mouse(duel.camera.unproject_position(duel.hero.intent.aim))
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	# сразу на диск: прервали программу, а картинки уже есть. Лишней становится самая слабая
	var file := "%s/%s%s_%04d.png" % [o.out, o.map, o.tag, roundi(clock * 60.0)]
	get_viewport().get_texture().get_image().save_png(file)
	shots.append([s, file])
	shots.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	if shots.size() > int(o.n): DirAccess.remove_absolute(shots.pop_back()[1])
	_fine(false)
	busy = false

func _finish() -> void:
	busy = true
	for q: Array in shots: print("%s: очков %.1f" % [(q[1] as String).get_file(), q[0]])
	get_tree().quit()
